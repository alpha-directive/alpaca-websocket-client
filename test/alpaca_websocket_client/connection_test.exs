defmodule AlpacaWebsocketClient.ConnectionTest do
  use ExUnit.Case, async: false

  alias AlpacaWebsocketClient.Connection
  alias AlpacaWebsocketClient.Types.{Bar, Trade, Quote, DailyBar, UpdatedBar}
  alias AlpacaWebsocketClient.Types.{Status, LULD, Correction, CancelError, Imbalance}

  @moduletag :phase2

  setup do
    Process.put(:test_handler_pid, self())
    :ok
  end

  # -- URL Construction --

  describe "build_url/2" do
    test "constructs URL for iex feed" do
      assert Connection.build_url(:iex) == "wss://stream.data.alpaca.markets/v2/iex"
    end

    test "constructs URL for sip feed" do
      assert Connection.build_url(:sip) == "wss://stream.data.alpaca.markets/v2/sip"
    end

    test "constructs URL for delayed_sip feed" do
      assert Connection.build_url(:delayed_sip) ==
               "wss://stream.data.alpaca.markets/v2/delayed_sip"
    end

    test "constructs URL for test feed" do
      assert Connection.build_url(:test) == "wss://stream.data.alpaca.markets/v2/test"
    end

    test "constructs sandbox URL" do
      assert Connection.build_url(:iex, true) ==
               "wss://stream.data.sandbox.alpaca.markets/v2/iex"
    end

    test "constructs sandbox URL for sip feed" do
      assert Connection.build_url(:sip, true) ==
               "wss://stream.data.sandbox.alpaca.markets/v2/sip"
    end

    test "uses base_url from config when set" do
      Application.put_env(:alpaca_websocket_client, :base_url, "wss://custom.example.com")

      try do
        assert Connection.build_url(:iex) == "wss://custom.example.com/v2/iex"
      after
        Application.delete_env(:alpaca_websocket_client, :base_url)
      end
    end

    test "sandbox overrides custom base_url" do
      Application.put_env(:alpaca_websocket_client, :base_url, "wss://custom.example.com")

      try do
        assert Connection.build_url(:iex, true) ==
                 "wss://stream.data.sandbox.alpaca.markets/v2/iex"
      after
        Application.delete_env(:alpaca_websocket_client, :base_url)
      end
    end
  end

  # -- start_link validation --

  describe "start_link/1" do
    test "raises when handler option is missing" do
      assert_raise KeyError, ~r/key :handler not found/, fn ->
        Connection.start_link(api_key: "key", api_secret: "secret")
      end
    end
  end

  # -- State transitions via handle_frame --

  describe "handle_frame/2 - auth flow" do
    test "sends auth on welcome message (connected)" do
      state = build_state()
      frame = text_frame(~s([{"T":"success","msg":"connected"}]))

      assert {:reply, {:text, auth_json}, new_state} = Connection.handle_frame(frame, state)
      assert new_state.connection_state == :authenticating

      decoded = Jason.decode!(auth_json)
      assert decoded["action"] == "auth"
      assert decoded["key"] == "test-key"
      assert decoded["secret"] == "test-secret"
    end

    test "transitions to authenticated on auth success" do
      state = build_state(connection_state: :authenticating)
      frame = text_frame(~s([{"T":"success","msg":"authenticated"}]))

      assert {:ok, new_state} = Connection.handle_frame(frame, state)
      assert new_state.connection_state == :authenticated
    end

    test "calls handler.handle_connect on authentication" do
      state = build_state(connection_state: :authenticating)
      frame = text_frame(~s([{"T":"success","msg":"authenticated"}]))

      Connection.handle_frame(frame, state)

      assert_receive {:handle_connect, %{feed: :iex}}
    end
  end

  describe "handle_frame/2 - initial subscriptions" do
    test "transitions to authenticated even when initial subscriptions are set" do
      state =
        build_state(
          connection_state: :authenticating,
          initial_subscriptions: [bars: ["AAPL"]]
        )

      frame = text_frame(~s([{"T":"success","msg":"authenticated"}]))

      # WebSockex.send_frame won't work outside a real process,
      # but the state transition should still happen
      result = Connection.handle_frame(frame, state)

      case result do
        {:ok, new_state} ->
          assert new_state.connection_state == :authenticated

        {:reply, {:text, _sub_json}, new_state} ->
          assert new_state.connection_state == :authenticated
      end
    end
  end

  describe "handle_frame/2 - subscription confirmation" do
    test "updates subscription state on confirmation" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(~s([{"T":"subscription","trades":["AAPL"],"quotes":[],"bars":["*"]}]))

      assert {:ok, new_state} = Connection.handle_frame(frame, state)
      assert MapSet.member?(new_state.subscriptions.trades, "AAPL")
      assert MapSet.member?(new_state.subscriptions.bars, "*")
    end
  end

  describe "handle_frame/2 - error handling" do
    test "calls handler.handle_error on error message" do
      state = build_state(connection_state: :authenticated)
      frame = text_frame(~s([{"T":"error","code":405,"msg":"symbol limit exceeded"}]))

      Connection.handle_frame(frame, state)

      assert_receive {:handle_error, 405, "symbol limit exceeded"}
    end

    test "closes connection on auth failed error" do
      state = build_state(connection_state: :authenticating)
      frame = text_frame(~s([{"T":"error","code":402,"msg":"auth failed"}]))

      assert {:close, {402, "auth failed"}, new_state} = Connection.handle_frame(frame, state)
      assert new_state.connection_state == :disconnected
    end

    test "closes connection on auth timeout error" do
      state = build_state(connection_state: :authenticating)
      frame = text_frame(~s([{"T":"error","code":406,"msg":"auth timeout"}]))

      assert {:close, {406, "auth timeout"}, new_state} = Connection.handle_frame(frame, state)
      assert new_state.connection_state == :disconnected
    end

    test "does not close on non-auth errors" do
      state = build_state(connection_state: :authenticated)
      frame = text_frame(~s([{"T":"error","code":405,"msg":"symbol limit exceeded"}]))

      assert {:ok, _state} = Connection.handle_frame(frame, state)
    end
  end

  describe "handle_frame/2 - data message dispatch" do
    test "dispatches bar to handle_bar" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(
          ~s([{"T":"b","S":"AAPL","o":150.0,"h":155.0,"l":149.0,"c":154.0,"v":1000,"n":50,"vw":152.0,"t":"2024-01-15T14:30:00Z"}])
        )

      Connection.handle_frame(frame, state)

      assert_receive {:handle_bar, %Bar{symbol: "AAPL"}}
    end

    test "dispatches trade to handle_trade" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(
          ~s([{"T":"t","S":"TSLA","i":1,"x":"V","p":250.0,"s":100,"c":[],"t":"2024-01-15T14:30:00Z","z":"C"}])
        )

      Connection.handle_frame(frame, state)

      assert_receive {:handle_trade, %Trade{symbol: "TSLA"}}
    end

    test "dispatches quote to handle_quote" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(
          ~s([{"T":"q","S":"NVDA","ax":"Q","ap":500.0,"as":200,"bx":"P","bp":499.0,"bs":150,"c":[],"t":"2024-01-15T14:30:00Z","z":"C"}])
        )

      Connection.handle_frame(frame, state)

      assert_receive {:handle_quote, %Quote{symbol: "NVDA"}}
    end

    test "dispatches daily bar to handle_daily_bar" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(
          ~s([{"T":"d","S":"SPY","o":450.0,"h":455.0,"l":448.0,"c":453.0,"v":5000000,"n":25000,"vw":451.0,"t":"2024-01-15T20:00:00Z"}])
        )

      Connection.handle_frame(frame, state)

      assert_receive {:handle_daily_bar, %DailyBar{symbol: "SPY"}}
    end

    test "dispatches updated bar to handle_updated_bar" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(
          ~s([{"T":"u","S":"MSFT","o":380.0,"h":385.0,"l":378.0,"c":383.0,"v":200000,"n":1000,"vw":381.0,"t":"2024-01-15T14:31:00Z"}])
        )

      Connection.handle_frame(frame, state)

      assert_receive {:handle_updated_bar, %UpdatedBar{symbol: "MSFT"}}
    end

    test "dispatches status to handle_status" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(
          ~s([{"T":"s","S":"AAPL","sc":"H","sm":"Trading Halt","rc":"T1","rm":"Halt - News Pending","t":"2024-01-15T14:30:00Z","z":"C"}])
        )

      Connection.handle_frame(frame, state)

      assert_receive {:handle_status, %Status{symbol: "AAPL"}}
    end

    test "dispatches LULD to handle_luld" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(
          ~s([{"T":"l","S":"AAPL","u":155.0,"d":145.0,"i":"B","t":"2024-01-15T14:30:00Z","z":"C"}])
        )

      Connection.handle_frame(frame, state)

      assert_receive {:handle_luld, %LULD{symbol: "AAPL"}}
    end

    test "dispatches correction to handle_correction" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(
          ~s([{"T":"c","S":"AAPL","x":"V","oi":100,"op":150.0,"os":100,"oc":[],"ci":101,"cp":150.5,"cs":100,"cc":[],"t":"2024-01-15T14:30:00Z","z":"C"}])
        )

      Connection.handle_frame(frame, state)

      assert_receive {:handle_correction, %Correction{symbol: "AAPL"}}
    end

    test "dispatches cancel error to handle_cancel_error" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(
          ~s([{"T":"x","S":"AAPL","i":12345,"x":"V","p":150.0,"s":100,"a":"C","t":"2024-01-15T14:30:00Z","z":"C"}])
        )

      Connection.handle_frame(frame, state)

      assert_receive {:handle_cancel_error, %CancelError{symbol: "AAPL"}}
    end

    test "dispatches imbalance to handle_imbalance" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(~s([{"T":"i","S":"AAPL","p":150.25,"z":"C","t":"2024-01-15T14:30:00Z"}]))

      Connection.handle_frame(frame, state)

      assert_receive {:handle_imbalance, %Imbalance{symbol: "AAPL"}}
    end

    test "handles multiple messages in a single frame" do
      state = build_state(connection_state: :authenticated)

      frame =
        text_frame(
          ~s([{"T":"b","S":"AAPL","o":150.0,"h":155.0,"l":149.0,"c":154.0,"v":1000,"n":50,"vw":152.0,"t":"2024-01-15T14:30:00Z"},{"T":"t","S":"TSLA","i":1,"x":"V","p":250.0,"s":100,"c":[],"t":"2024-01-15T14:30:00Z","z":"C"}])
        )

      Connection.handle_frame(frame, state)

      assert_receive {:handle_bar, %Bar{symbol: "AAPL"}}
      assert_receive {:handle_trade, %Trade{symbol: "TSLA"}}
    end
  end

  describe "handle_frame/2 - unknown messages" do
    test "handles unknown message type without crashing" do
      state = build_state(connection_state: :authenticated)
      frame = text_frame(~s([{"T":"z","data":"test"}]))

      assert {:ok, _state} = Connection.handle_frame(frame, state)
    end
  end

  describe "handle_frame/2 - handler without optional callbacks" do
    test "works when handler does not implement optional callbacks" do
      state =
        build_state(
          handler: AlpacaWebsocketClient.MinimalHandler,
          connection_state: :authenticated
        )

      frame =
        text_frame(
          ~s([{"T":"b","S":"AAPL","o":150.0,"h":155.0,"l":149.0,"c":154.0,"v":1000,"n":50,"vw":152.0,"t":"2024-01-15T14:30:00Z"}])
        )

      assert {:ok, _state} = Connection.handle_frame(frame, state)
    end
  end

  describe "handle_connect/2 callback" do
    test "sets state to connecting" do
      state = build_state()
      assert {:ok, new_state} = Connection.handle_connect(%{}, state)
      assert new_state.connection_state == :connecting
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
      subscriptions: AlpacaWebsocketClient.Subscriptions.new()
    ]

    merged = Keyword.merge(defaults, overrides)
    struct!(Connection, merged)
  end

  defp text_frame(json), do: {:text, json}
end
