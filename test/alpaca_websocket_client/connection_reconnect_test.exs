defmodule AlpacaWebsocketClient.ConnectionReconnectTest do
  use ExUnit.Case, async: false

  alias AlpacaWebsocketClient.Connection
  alias AlpacaWebsocketClient.Reconnect
  alias AlpacaWebsocketClient.Subscriptions

  @moduletag :phase4

  setup do
    Process.put(:test_handler_pid, self())
    :ok
  end

  describe "handle_disconnect/2 - reconnect enabled" do
    test "triggers reconnect when enabled" do
      state = build_state(reconnect_enabled: true)
      disconnect = %{reason: {:remote, :closed}}

      assert {:reconnect, new_state} = Connection.handle_disconnect(disconnect, state)
      assert new_state.connection_state == :disconnected
      assert new_state.reconnect_state.attempt == 1
    end

    test "calls handler.handle_disconnect with reconnect metadata" do
      state = build_state(reconnect_enabled: true)
      disconnect = %{reason: {:remote, :closed}}

      Connection.handle_disconnect(disconnect, state)

      assert_receive {:handle_disconnect, {:remote, :closed}, meta}
      assert meta.will_reconnect == true
      assert meta.attempt_number == 1
      assert is_integer(meta.next_delay)
    end

    test "increments attempt number on each disconnect" do
      state = build_state(reconnect_enabled: true)
      disconnect = %{reason: {:remote, :closed}}

      {:reconnect, state2} = Connection.handle_disconnect(disconnect, state)
      assert state2.reconnect_state.attempt == 1

      {:reconnect, state3} = Connection.handle_disconnect(disconnect, state2)
      assert state3.reconnect_state.attempt == 2

      {:reconnect, state4} = Connection.handle_disconnect(disconnect, state3)
      assert state4.reconnect_state.attempt == 3
    end
  end

  describe "handle_disconnect/2 - reconnect disabled" do
    test "stops when reconnect disabled" do
      state = build_state(reconnect_enabled: false)
      disconnect = %{reason: {:remote, :closed}}

      assert {:ok, new_state} = Connection.handle_disconnect(disconnect, state)
      assert new_state.connection_state == :disconnected
    end

    test "calls handler with will_reconnect: false when disabled" do
      state = build_state(reconnect_enabled: false)
      disconnect = %{reason: {:remote, :closed}}

      Connection.handle_disconnect(disconnect, state)

      assert_receive {:handle_disconnect, {:remote, :closed}, meta}
      assert meta.will_reconnect == false
      assert meta.next_delay == nil
    end
  end

  describe "handle_disconnect/2 - max attempts exhausted" do
    test "stops when max attempts reached" do
      reconnect_state = %{Reconnect.new(max_attempts: 2, jitter: false) | attempt: 2}
      state = build_state(reconnect_enabled: true, reconnect_state: reconnect_state)
      disconnect = %{reason: {:remote, :closed}}

      assert {:ok, new_state} = Connection.handle_disconnect(disconnect, state)
      assert new_state.connection_state == :disconnected
    end

    test "calls handler with will_reconnect: false when exhausted" do
      reconnect_state = %{Reconnect.new(max_attempts: 1, jitter: false) | attempt: 1}
      state = build_state(reconnect_enabled: true, reconnect_state: reconnect_state)
      disconnect = %{reason: {:remote, :closed}}

      Connection.handle_disconnect(disconnect, state)

      assert_receive {:handle_disconnect, _reason, meta}
      assert meta.will_reconnect == false
      assert meta.next_delay == nil
    end
  end

  describe "handle_frame - re-authentication on reconnect" do
    test "resets backoff on successful authentication" do
      reconnect_state = %{Reconnect.new(jitter: false) | attempt: 3}

      state =
        build_state(
          connection_state: :authenticating,
          reconnect_state: reconnect_state
        )

      frame = {:text, ~s([{"T":"success","msg":"authenticated"}])}

      result = Connection.handle_frame(frame, state)

      new_state =
        case result do
          {:ok, s} -> s
          {:reply, _, s} -> s
        end

      assert new_state.connection_state == :authenticated
      assert new_state.reconnect_state.attempt == 0
    end

    test "calls handler.handle_connect on re-authentication" do
      reconnect_state = %{Reconnect.new(jitter: false) | attempt: 2}

      state =
        build_state(
          connection_state: :authenticating,
          reconnect_state: reconnect_state
        )

      frame = {:text, ~s([{"T":"success","msg":"authenticated"}])}

      Connection.handle_frame(frame, state)

      assert_receive {:handle_connect, %{feed: :iex}}
    end
  end

  describe "handle_frame - re-subscribe on reconnect" do
    test "re-subscribes to full subscription state on reconnect" do
      reconnect_state = %{Reconnect.new(jitter: false) | attempt: 1}

      state =
        build_state(
          connection_state: :authenticating,
          reconnect_state: reconnect_state,
          subscriptions: Subscriptions.new(bars: ["AAPL", "TSLA"], trades: ["*"])
        )

      frame = {:text, ~s([{"T":"success","msg":"authenticated"}])}

      assert {:reply, {:text, json}, new_state} = Connection.handle_frame(frame, state)
      assert new_state.connection_state == :authenticated

      decoded = Jason.decode!(json)
      assert decoded["action"] == "subscribe"
      assert "AAPL" in decoded["bars"]
      assert "TSLA" in decoded["bars"]
      assert decoded["trades"] == ["*"]
    end

    test "sends full state not delta on reconnect" do
      reconnect_state = %{Reconnect.new(jitter: false) | attempt: 1}

      # State has existing subscriptions that would produce empty delta if using add/2
      state =
        build_state(
          connection_state: :authenticating,
          reconnect_state: reconnect_state,
          subscriptions: Subscriptions.new(bars: ["AAPL"])
        )

      frame = {:text, ~s([{"T":"success","msg":"authenticated"}])}

      assert {:reply, {:text, json}, _new_state} = Connection.handle_frame(frame, state)

      decoded = Jason.decode!(json)
      assert decoded["action"] == "subscribe"
      # Full state should include AAPL, not just new symbols
      assert decoded["bars"] == ["AAPL"]
    end

    test "uses initial_subscriptions on first connect when no tracked subs" do
      state =
        build_state(
          connection_state: :authenticating,
          initial_subscriptions: [bars: ["SPY"]]
        )

      frame = {:text, ~s([{"T":"success","msg":"authenticated"}])}

      assert {:reply, {:text, json}, _new_state} = Connection.handle_frame(frame, state)

      decoded = Jason.decode!(json)
      assert decoded["action"] == "subscribe"
      assert decoded["bars"] == ["SPY"]
    end
  end

  describe "handle_frame - connection limit exceeded" do
    test "closes connection on connection limit exceeded error" do
      state = build_state(connection_state: :authenticated)

      frame =
        {:text, ~s([{"T":"error","code":406,"msg":"connection limit exceeded"}])}

      assert {:close, {406, "connection limit exceeded"}, new_state} =
               Connection.handle_frame(frame, state)

      assert new_state.connection_state == :disconnected
    end

    test "bumps reconnect attempt for longer backoff on connection limit" do
      reconnect_state = Reconnect.new(jitter: false)
      state = build_state(connection_state: :authenticated, reconnect_state: reconnect_state)

      frame =
        {:text, ~s([{"T":"error","code":406,"msg":"connection limit exceeded"}])}

      {:close, _, new_state} = Connection.handle_frame(frame, state)

      # Attempt should be bumped by 3 for longer backoff
      assert new_state.reconnect_state.attempt == 3
    end

    test "calls handler.handle_error on connection limit exceeded" do
      state = build_state(connection_state: :authenticated)

      frame =
        {:text, ~s([{"T":"error","code":406,"msg":"connection limit exceeded"}])}

      Connection.handle_frame(frame, state)

      assert_receive {:handle_error, 406, "connection limit exceeded"}
    end
  end

  describe "Connection struct includes reconnect fields" do
    test "reconnect_enabled defaults to true" do
      state = build_state()
      assert state.reconnect_enabled == true
    end

    test "reconnect_state is initialized" do
      state = build_state()
      assert %Reconnect{} = state.reconnect_state
    end
  end

  # -- Helpers --

  defp build_state(overrides \\ []) do
    defaults = [
      handler: AlpacaWebsocketClient.TestHandler,
      api_key: "test-key",
      api_secret: "test-secret",
      feed: :iex,
      sandbox: false,
      connection_state: :connecting,
      subscriptions: Subscriptions.new(),
      reconnect_enabled: true,
      reconnect_state: Reconnect.new(jitter: false)
    ]

    merged = Keyword.merge(defaults, overrides)
    struct!(Connection, merged)
  end
end
