defmodule AlpacaWebsocketClient.HandlerTest do
  use ExUnit.Case, async: true

  alias AlpacaWebsocketClient.Handler
  alias AlpacaWebsocketClient.Types.Bar

  @moduletag :phase5

  describe "__using__ macro - no callbacks implemented" do
    test "module with use and no overrides compiles and works" do
      defmodule NoOpHandler do
        use AlpacaWebsocketClient.Handler
      end

      # All default implementations return :ok
      assert NoOpHandler.handle_trade(nil) == :ok
      assert NoOpHandler.handle_bar(nil) == :ok
      assert NoOpHandler.handle_quote(nil) == :ok
      assert NoOpHandler.handle_daily_bar(nil) == :ok
      assert NoOpHandler.handle_updated_bar(nil) == :ok
      assert NoOpHandler.handle_status(nil) == :ok
      assert NoOpHandler.handle_luld(nil) == :ok
      assert NoOpHandler.handle_correction(nil) == :ok
      assert NoOpHandler.handle_cancel_error(nil) == :ok
      assert NoOpHandler.handle_imbalance(nil) == :ok
      assert NoOpHandler.handle_connect(%{feed: :iex}) == :ok
      assert NoOpHandler.handle_disconnect(:normal, %{}) == :ok
      assert NoOpHandler.handle_error(400, "bad request") == :ok
    end

    test "all callbacks are exported" do
      defmodule ExportCheckHandler do
        use AlpacaWebsocketClient.Handler
      end

      Code.ensure_loaded!(ExportCheckHandler)

      assert function_exported?(ExportCheckHandler, :handle_trade, 1)
      assert function_exported?(ExportCheckHandler, :handle_quote, 1)
      assert function_exported?(ExportCheckHandler, :handle_bar, 1)
      assert function_exported?(ExportCheckHandler, :handle_daily_bar, 1)
      assert function_exported?(ExportCheckHandler, :handle_updated_bar, 1)
      assert function_exported?(ExportCheckHandler, :handle_status, 1)
      assert function_exported?(ExportCheckHandler, :handle_luld, 1)
      assert function_exported?(ExportCheckHandler, :handle_correction, 1)
      assert function_exported?(ExportCheckHandler, :handle_cancel_error, 1)
      assert function_exported?(ExportCheckHandler, :handle_imbalance, 1)
      assert function_exported?(ExportCheckHandler, :handle_connect, 1)
      assert function_exported?(ExportCheckHandler, :handle_disconnect, 2)
      assert function_exported?(ExportCheckHandler, :handle_error, 2)
    end
  end

  describe "__using__ macro - partial callbacks" do
    test "module can override specific callbacks" do
      defmodule PartialHandler do
        use AlpacaWebsocketClient.Handler

        @impl true
        def handle_bar(bar) do
          send(self(), {:got_bar, bar.symbol})
          :ok
        end

        @impl true
        def handle_connect(info) do
          send(self(), {:connected, info.feed})
          :ok
        end
      end

      bar = %Bar{
        symbol: "AAPL",
        open: 1.0,
        high: 2.0,
        low: 0.5,
        close: 1.5,
        volume: 100,
        trade_count: 10,
        vwap: 1.2,
        timestamp: DateTime.utc_now()
      }

      PartialHandler.handle_bar(bar)
      assert_receive {:got_bar, "AAPL"}

      PartialHandler.handle_connect(%{feed: :iex})
      assert_receive {:connected, :iex}

      # Non-overridden callbacks still return :ok
      assert PartialHandler.handle_trade(nil) == :ok
      assert PartialHandler.handle_quote(nil) == :ok
      assert PartialHandler.handle_disconnect(:normal, %{}) == :ok
    end
  end

  describe "__using__ macro - works with Connection.handle_frame" do
    test "handler using __using__ macro works with Connection dispatch" do
      defmodule UsingMacroHandler do
        use AlpacaWebsocketClient.Handler

        @impl true
        def handle_bar(bar) do
          test_pid = Process.get(:test_handler_pid)
          if test_pid, do: send(test_pid, {:handle_bar, bar})
          :ok
        end
      end

      Process.put(:test_handler_pid, self())

      state =
        struct!(AlpacaWebsocketClient.Connection,
          handler: UsingMacroHandler,
          api_key: "key",
          api_secret: "secret",
          feed: :iex,
          sandbox: false,
          connection_state: :authenticated,
          subscriptions: AlpacaWebsocketClient.Subscriptions.new(),
          reconnect_enabled: true,
          reconnect_state: AlpacaWebsocketClient.Reconnect.new(jitter: false)
        )

      frame =
        {:text,
         ~s([{"T":"b","S":"TEST","o":1.0,"h":2.0,"l":0.5,"c":1.5,"v":100,"n":10,"vw":1.2,"t":"2024-01-15T14:30:00Z"}])}

      assert {:ok, _state} = AlpacaWebsocketClient.Connection.handle_frame(frame, state)
      assert_receive {:handle_bar, %Bar{symbol: "TEST"}}
    end
  end

  describe "safe_call/3 works with __using__ handlers" do
    test "calls overridden callbacks" do
      defmodule SafeCallTestHandler do
        use AlpacaWebsocketClient.Handler

        @impl true
        def handle_connect(info) do
          send(self(), {:safe_connect, info})
          :ok
        end
      end

      Handler.safe_call(SafeCallTestHandler, :handle_connect, [%{feed: :iex}])
      assert_receive {:safe_connect, %{feed: :iex}}
    end

    test "calls default no-op callbacks from __using__" do
      defmodule SafeCallDefaultHandler do
        use AlpacaWebsocketClient.Handler
      end

      assert Handler.safe_call(SafeCallDefaultHandler, :handle_bar, [nil]) == :ok
      assert Handler.safe_call(SafeCallDefaultHandler, :handle_disconnect, [:normal, %{}]) == :ok
    end
  end
end
