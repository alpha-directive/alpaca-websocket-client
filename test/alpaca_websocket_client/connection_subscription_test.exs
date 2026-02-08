defmodule AlpacaWebsocketClient.ConnectionSubscriptionTest do
  use ExUnit.Case, async: false

  alias AlpacaWebsocketClient.Connection
  alias AlpacaWebsocketClient.Subscriptions

  @moduletag :phase3

  setup do
    Process.put(:test_handler_pid, self())
    :ok
  end

  describe "handle_cast {:subscribe, ...}" do
    test "sends subscribe message for new symbols" do
      state = build_state(connection_state: :authenticated)

      assert {:reply, {:text, json}, new_state} =
               Connection.handle_cast({:subscribe, [bars: ["AAPL"]]}, state)

      decoded = Jason.decode!(json)
      assert decoded["action"] == "subscribe"
      assert decoded["bars"] == ["AAPL"]
      assert MapSet.member?(new_state.subscriptions.bars, "AAPL")
    end

    test "does not send message when subscribing to already-subscribed symbols" do
      state =
        build_state(
          connection_state: :authenticated,
          subscriptions: Subscriptions.new(bars: ["AAPL"])
        )

      assert {:ok, _new_state} = Connection.handle_cast({:subscribe, [bars: ["AAPL"]]}, state)
    end

    test "only sends delta for partially new subscriptions" do
      state =
        build_state(
          connection_state: :authenticated,
          subscriptions: Subscriptions.new(bars: ["AAPL"])
        )

      assert {:reply, {:text, json}, new_state} =
               Connection.handle_cast({:subscribe, [bars: ["AAPL", "TSLA"]]}, state)

      decoded = Jason.decode!(json)
      assert decoded["action"] == "subscribe"
      # Only TSLA should be in the subscribe message (AAPL is already subscribed)
      assert decoded["bars"] == ["TSLA"]
      # But the state should have both
      assert MapSet.member?(new_state.subscriptions.bars, "AAPL")
      assert MapSet.member?(new_state.subscriptions.bars, "TSLA")
    end

    test "handles multiple channels at once" do
      state = build_state(connection_state: :authenticated)

      assert {:reply, {:text, json}, new_state} =
               Connection.handle_cast({:subscribe, [bars: ["AAPL"], trades: ["*"]]}, state)

      decoded = Jason.decode!(json)
      assert decoded["action"] == "subscribe"
      assert decoded["bars"] == ["AAPL"]
      assert decoded["trades"] == ["*"]
      assert MapSet.member?(new_state.subscriptions.bars, "AAPL")
      assert MapSet.member?(new_state.subscriptions.trades, "*")
    end
  end

  describe "handle_cast {:unsubscribe, ...}" do
    test "sends unsubscribe message for subscribed symbols" do
      state =
        build_state(
          connection_state: :authenticated,
          subscriptions: Subscriptions.new(bars: ["AAPL", "TSLA"])
        )

      assert {:reply, {:text, json}, new_state} =
               Connection.handle_cast({:unsubscribe, [bars: ["AAPL"]]}, state)

      decoded = Jason.decode!(json)
      assert decoded["action"] == "unsubscribe"
      assert decoded["bars"] == ["AAPL"]
      refute MapSet.member?(new_state.subscriptions.bars, "AAPL")
      assert MapSet.member?(new_state.subscriptions.bars, "TSLA")
    end

    test "does not send message when unsubscribing from non-subscribed symbols" do
      state =
        build_state(
          connection_state: :authenticated,
          subscriptions: Subscriptions.new(bars: ["AAPL"])
        )

      assert {:ok, _new_state} = Connection.handle_cast({:unsubscribe, [bars: ["SPY"]]}, state)
    end

    test "only sends delta for actually-subscribed symbols" do
      state =
        build_state(
          connection_state: :authenticated,
          subscriptions: Subscriptions.new(bars: ["AAPL"])
        )

      assert {:reply, {:text, json}, _new_state} =
               Connection.handle_cast({:unsubscribe, [bars: ["AAPL", "SPY"]]}, state)

      decoded = Jason.decode!(json)
      # Only AAPL should be in the unsubscribe message (SPY was never subscribed)
      assert decoded["bars"] == ["AAPL"]
    end

    test "handles wildcard unsubscribe" do
      state =
        build_state(
          connection_state: :authenticated,
          subscriptions: Subscriptions.new(quotes: ["*"])
        )

      assert {:reply, {:text, json}, new_state} =
               Connection.handle_cast({:unsubscribe, [quotes: ["*"]]}, state)

      decoded = Jason.decode!(json)
      assert decoded["action"] == "unsubscribe"
      assert decoded["quotes"] == ["*"]
      assert MapSet.size(new_state.subscriptions.quotes) == 0
    end
  end

  describe "handle_info queries" do
    test "get_subscriptions returns current subscriptions" do
      subs = Subscriptions.new(bars: ["AAPL"])
      state = build_state(subscriptions: subs)

      assert {:ok, ^state} = Connection.handle_info({:get_subscriptions, self()}, state)
      assert_receive {:subscriptions, ^subs}
    end

    test "get_connected returns true when authenticated" do
      state = build_state(connection_state: :authenticated)

      assert {:ok, ^state} = Connection.handle_info({:get_connected, self()}, state)
      assert_receive {:connected, true}
    end

    test "get_connected returns false when not authenticated" do
      state = build_state(connection_state: :connecting)

      assert {:ok, ^state} = Connection.handle_info({:get_connected, self()}, state)
      assert_receive {:connected, false}
    end

    test "get_connected returns false when disconnected" do
      state = build_state(connection_state: :disconnected)

      assert {:ok, ^state} = Connection.handle_info({:get_connected, self()}, state)
      assert_receive {:connected, false}
    end
  end

  describe "subscription confirmation updates Subscriptions struct" do
    test "from_confirmation integrates with handle_frame" do
      state = build_state(connection_state: :authenticated)

      frame =
        {:text,
         ~s([{"T":"subscription","trades":["AAPL"],"quotes":[],"bars":["*"],"dailyBars":["SPY"]}])}

      assert {:ok, new_state} = Connection.handle_frame(frame, state)
      assert MapSet.member?(new_state.subscriptions.trades, "AAPL")
      assert MapSet.member?(new_state.subscriptions.bars, "*")
      assert MapSet.member?(new_state.subscriptions.daily_bars, "SPY")
      assert MapSet.size(new_state.subscriptions.quotes) == 0
    end
  end

  # -- Helpers --

  defp build_state(overrides) do
    defaults = [
      handler: AlpacaWebsocketClient.TestHandler,
      api_key: "test-key",
      api_secret: "test-secret",
      feed: :iex,
      sandbox: false,
      connection_state: :connecting,
      subscriptions: Subscriptions.new()
    ]

    merged = Keyword.merge(defaults, overrides)
    struct!(Connection, merged)
  end
end
