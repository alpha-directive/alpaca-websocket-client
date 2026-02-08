defmodule AlpacaWebsocketClient do
  @moduledoc """
  Elixir client library for streaming real-time stock market data
  from Alpaca's WebSocket API.

  ## Quick Start

      defmodule MyApp.StockHandler do
        @behaviour AlpacaWebsocketClient.Handler

        @impl true
        def handle_bar(bar) do
          IO.inspect(bar, label: "bar")
          :ok
        end
      end

      {:ok, pid} = AlpacaWebsocketClient.start_link(
        handler: MyApp.StockHandler,
        feed: :iex,
        subscriptions: [bars: ["AAPL"], trades: ["TSLA"]]
      )

      AlpacaWebsocketClient.subscribe(pid, bars: ["SPY"])
      AlpacaWebsocketClient.unsubscribe(pid, trades: ["TSLA"])

  """

  alias AlpacaWebsocketClient.Connection

  @doc """
  Starts the WebSocket connection process.

  See `AlpacaWebsocketClient.Connection.start_link/1` for options.
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  defdelegate start_link(opts), to: Connection

  @doc """
  Subscribes to additional symbols on the given channels.

  ## Examples

      AlpacaWebsocketClient.subscribe(pid, bars: ["SPY"], trades: ["AAPL"])

  """
  @spec subscribe(pid() | atom(), keyword()) :: :ok
  defdelegate subscribe(pid, subscriptions), to: Connection

  @doc """
  Unsubscribes from symbols on the given channels.

  ## Examples

      AlpacaWebsocketClient.unsubscribe(pid, quotes: ["*"])

  """
  @spec unsubscribe(pid() | atom(), keyword()) :: :ok
  defdelegate unsubscribe(pid, subscriptions), to: Connection

  @doc """
  Returns the current subscription state.
  """
  @spec subscriptions(pid() | atom()) :: {:ok, AlpacaWebsocketClient.Subscriptions.t()}
  defdelegate subscriptions(pid), to: Connection

  @doc """
  Returns true if the connection is authenticated and ready.
  """
  @spec connected?(pid() | atom()) :: boolean()
  defdelegate connected?(pid), to: Connection

  @doc """
  Gracefully stops the WebSocket connection.
  """
  @spec stop(pid() | atom()) :: :ok
  def stop(pid) do
    Process.exit(pid, :normal)
    :ok
  end
end
