# AlpacaWebsocketClient

Elixir WebSocket client for streaming real-time stock market data from [Alpaca's Data API v2](https://docs.alpaca.markets/docs/streaming-market-data).

## Installation

Add `alpaca_websocket_client` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:alpaca_websocket_client, "~> 0.1.0"}
  ]
end
```

## Quick Start

### 1. Create a handler

```elixir
defmodule MyApp.StockHandler do
  use AlpacaWebsocketClient.Handler

  @impl true
  def handle_bar(bar) do
    IO.puts("#{bar.symbol}: #{bar.close}")
    :ok
  end

  @impl true
  def handle_trade(trade) do
    IO.puts("Trade: #{trade.symbol} @ #{trade.price}")
    :ok
  end

  @impl true
  def handle_connect(info) do
    IO.puts("Connected to #{info.feed}")
    :ok
  end
end
```

### 2. Start the connection

```elixir
{:ok, pid} = AlpacaWebsocketClient.start_link(
  handler: MyApp.StockHandler,
  api_key: "your-api-key",
  api_secret: "your-api-secret",
  feed: :iex,
  subscriptions: [bars: ["AAPL"], trades: ["TSLA"]]
)
```

### 3. Manage subscriptions at runtime

```elixir
AlpacaWebsocketClient.subscribe(pid, bars: ["SPY", "MSFT"])
AlpacaWebsocketClient.unsubscribe(pid, trades: ["TSLA"])

{:ok, subs} = AlpacaWebsocketClient.subscriptions(pid)
AlpacaWebsocketClient.connected?(pid)
```

## Configuration

Configure via application environment or pass options directly to `start_link/1`:

```elixir
config :alpaca_websocket_client,
  api_key: System.get_env("ALPACA_API_KEY"),
  api_secret: System.get_env("ALPACA_API_SECRET"),
  feed: :iex,
  base_url: "wss://stream.data.alpaca.markets",
  sandbox: false,
  reconnect: true,
  reconnect_initial_delay: 500,
  reconnect_max_delay: 30_000,
  reconnect_max_attempts: :infinity
```

| Option | Default | Description |
|--------|---------|-------------|
| `:handler` | (required) | Module implementing `AlpacaWebsocketClient.Handler` |
| `:api_key` | from config | Alpaca API key |
| `:api_secret` | from config | Alpaca API secret |
| `:feed` | `:iex` | Data feed: `:sip`, `:iex`, `:delayed_sip`, or `:test` |
| `:sandbox` | `false` | Use Alpaca sandbox environment |
| `:subscriptions` | `nil` | Initial subscriptions as keyword list |
| `:name` | `nil` | Optional GenServer name |
| `:reconnect` | `true` | Enable automatic reconnection |
| `:reconnect_initial_delay` | `500` | Initial backoff delay in ms |
| `:reconnect_max_delay` | `30_000` | Maximum backoff delay in ms |
| `:reconnect_max_attempts` | `:infinity` | Max reconnect attempts |

## Channels and Message Types

| Channel | Message Type | Struct | Description |
|---------|-------------|--------|-------------|
| `trades` | Trade | `AlpacaWebsocketClient.Types.Trade` | Individual trades |
| `quotes` | Quote | `AlpacaWebsocketClient.Types.Quote` | NBBO quotes |
| `bars` | Bar | `AlpacaWebsocketClient.Types.Bar` | Minute aggregates |
| `daily_bars` | DailyBar | `AlpacaWebsocketClient.Types.DailyBar` | Daily aggregates |
| `updated_bars` | UpdatedBar | `AlpacaWebsocketClient.Types.UpdatedBar` | Corrected bars |
| `statuses` | Status | `AlpacaWebsocketClient.Types.Status` | Trading status |
| `lulds` | LULD | `AlpacaWebsocketClient.Types.LULD` | Limit Up/Limit Down |
| N/A | Correction | `AlpacaWebsocketClient.Types.Correction` | Trade corrections |
| N/A | CancelError | `AlpacaWebsocketClient.Types.CancelError` | Cancel errors |
| `imbalances` | Imbalance | `AlpacaWebsocketClient.Types.Imbalance` | Order imbalance |

Use `"*"` to subscribe to all symbols on a channel:

```elixir
AlpacaWebsocketClient.subscribe(pid, trades: ["*"])
```

## Handler Behaviour

The `AlpacaWebsocketClient.Handler` behaviour defines 13 optional callbacks.
Use `use AlpacaWebsocketClient.Handler` to get default no-op implementations
and only override the callbacks you need:

```elixir
defmodule MyApp.StockHandler do
  use AlpacaWebsocketClient.Handler

  # Only implement what you care about - everything else returns :ok

  @impl true
  def handle_bar(bar) do
    MyApp.process_bar(bar)
    :ok
  end

  @impl true
  def handle_disconnect(reason, %{will_reconnect: will_reconnect}) do
    unless will_reconnect do
      Logger.error("Permanently disconnected: #{inspect(reason)}")
    end
    :ok
  end
end
```

### Available callbacks

- `handle_trade/1` - Individual trade executions
- `handle_quote/1` - NBBO quote updates
- `handle_bar/1` - Minute bar aggregates
- `handle_daily_bar/1` - Daily bar aggregates
- `handle_updated_bar/1` - Corrected minute bars
- `handle_status/1` - Trading halt/resume status
- `handle_luld/1` - Limit Up/Limit Down bands
- `handle_correction/1` - Trade corrections
- `handle_cancel_error/1` - Trade cancel errors
- `handle_imbalance/1` - Order imbalance indicators
- `handle_connect/1` - Called on successful authentication
- `handle_disconnect/2` - Called on disconnect with reason and metadata
- `handle_error/2` - Called on Alpaca protocol errors

## Reconnection

The client automatically reconnects on disconnect with exponential backoff:

- First retry after 500ms, then 1s, 2s, 4s, ... up to 30s max
- Random jitter (±20%) prevents thundering herd
- On reconnect: re-authenticates and re-subscribes to all tracked channels
- `handle_connect/1` is called on each successful (re)connection
- `handle_disconnect/2` receives metadata including `attempt_number`, `next_delay`, and `will_reconnect`

Disable reconnection:

```elixir
AlpacaWebsocketClient.start_link(
  handler: MyHandler,
  reconnect: false
)
```

## Supervision

Use `AlpacaWebsocketClient.Supervisor` to supervise connection processes:

```elixir
{:ok, sup} = AlpacaWebsocketClient.Supervisor.start_link(name: MyApp.AlpacaSup)

{:ok, pid} = AlpacaWebsocketClient.Supervisor.start_child(MyApp.AlpacaSup,
  handler: MyApp.StockHandler,
  feed: :iex,
  subscriptions: [bars: ["AAPL"]]
)
```

The supervisor handles process crashes with restarts, while the Connection's
internal reconnect handles network disconnects.

## License

See LICENSE file for details.
