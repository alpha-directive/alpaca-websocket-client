defmodule AlpacaWebsocketClient.Handler do
  @moduledoc """
  Behaviour for handling Alpaca WebSocket messages.

  Implement this behaviour in your module to receive callbacks for
  market data events. All callbacks are optional — unimplemented
  callbacks default to `:ok`.

  ## Usage with `use`

  The recommended way to implement a handler is with `use`, which
  automatically provides default no-op implementations for all callbacks:

      defmodule MyApp.StockHandler do
        use AlpacaWebsocketClient.Handler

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

  You only need to implement the callbacks you care about. All others
  will silently return `:ok`.

  ## Usage with `@behaviour`

  You can also use the raw behaviour without defaults:

      defmodule MyApp.StockHandler do
        @behaviour AlpacaWebsocketClient.Handler

        # Must handle that unimplemented callbacks won't be called
      end

  ## Callbacks

    * `handle_trade/1` — called for each trade message
    * `handle_quote/1` — called for each quote message
    * `handle_bar/1` — called for each minute bar
    * `handle_daily_bar/1` — called for each daily bar
    * `handle_updated_bar/1` — called for corrected minute bars
    * `handle_status/1` — called for trading status changes
    * `handle_luld/1` — called for Limit Up/Limit Down events
    * `handle_correction/1` — called for trade corrections
    * `handle_cancel_error/1` — called for trade cancel errors
    * `handle_imbalance/1` — called for order imbalance indicators
    * `handle_connect/1` — called when connection is authenticated
    * `handle_disconnect/2` — called on disconnect with reason and metadata
    * `handle_error/2` — called on Alpaca error messages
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

  @doc """
  Sets up a module as an Alpaca WebSocket handler with default no-op
  implementations for all callbacks.

  ## Example

      defmodule MyHandler do
        use AlpacaWebsocketClient.Handler

        @impl true
        def handle_bar(bar) do
          # Only implement what you need
          IO.inspect(bar)
          :ok
        end
      end

  """
  defmacro __using__(_opts) do
    quote do
      @behaviour AlpacaWebsocketClient.Handler

      @impl true
      def handle_trade(_trade), do: :ok
      @impl true
      def handle_quote(_quote), do: :ok
      @impl true
      def handle_bar(_bar), do: :ok
      @impl true
      def handle_daily_bar(_bar), do: :ok
      @impl true
      def handle_updated_bar(_bar), do: :ok
      @impl true
      def handle_status(_status), do: :ok
      @impl true
      def handle_luld(_luld), do: :ok
      @impl true
      def handle_correction(_correction), do: :ok
      @impl true
      def handle_cancel_error(_cancel_error), do: :ok
      @impl true
      def handle_imbalance(_imbalance), do: :ok
      @impl true
      def handle_connect(_info), do: :ok
      @impl true
      def handle_disconnect(_reason, _metadata), do: :ok
      @impl true
      def handle_error(_code, _message), do: :ok

      defoverridable handle_trade: 1,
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
    end
  end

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
