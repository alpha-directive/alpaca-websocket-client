defmodule AlpacaWebsocketClient.Handler do
  @moduledoc """
  Behaviour for handling Alpaca WebSocket messages.

  Implement this behaviour in your module to receive callbacks for
  market data events. All callbacks are optional — unimplemented
  callbacks default to `:ok`.

  ## Example

      defmodule MyApp.StockHandler do
        @behaviour AlpacaWebsocketClient.Handler

        @impl true
        def handle_bar(bar) do
          IO.inspect(bar, label: "bar")
          :ok
        end

        @impl true
        def handle_trade(trade) do
          IO.inspect(trade, label: "trade")
          :ok
        end
      end
  """

  alias AlpacaWebsocketClient.Types

  @callback handle_trade(Types.Trade.t()) :: :ok
  @callback handle_quote(Types.Quote.t()) :: :ok
  @callback handle_bar(Types.Bar.t()) :: :ok
  @callback handle_daily_bar(Types.DailyBar.t()) :: :ok
  @callback handle_updated_bar(Types.UpdatedBar.t()) :: :ok
  @callback handle_status(Types.Status.t()) :: :ok
  @callback handle_luld(Types.LULD.t()) :: :ok
  @callback handle_correction(Types.Correction.t()) :: :ok
  @callback handle_cancel_error(Types.CancelError.t()) :: :ok
  @callback handle_imbalance(Types.Imbalance.t()) :: :ok
  @callback handle_connect(map()) :: :ok
  @callback handle_disconnect(reason :: term(), metadata :: map()) :: :ok
  @callback handle_error(code :: integer() | nil, message :: String.t()) :: :ok

  @optional_callbacks [
    handle_trade: 1,
    handle_quote: 1,
    handle_bar: 1,
    handle_daily_bar: 1,
    handle_updated_bar: 1,
    handle_status: 1,
    handle_luld: 1,
    handle_correction: 1,
    handle_cancel_error: 1,
    handle_imbalance: 1,
    handle_connect: 1,
    handle_disconnect: 2,
    handle_error: 2
  ]

  @doc false
  def safe_call(handler, function, args) do
    Code.ensure_loaded(handler)

    if function_exported?(handler, function, length(args)) do
      apply(handler, function, args)
    else
      :ok
    end
  end
end
