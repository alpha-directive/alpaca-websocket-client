# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Elixir WebSocket client library for streaming real-time stock market data from Alpaca's API. Uses a behaviour callback pattern for message handling.

**Current Status:** Bootstrapped (Phase 0). Architecture is fully designed in `/docs/PROJECT_PLAN.md` — this is the primary implementation reference.

## Build & Test Commands

```bash
mix deps.get                    # Fetch dependencies
mix compile                     # Compile project
mix test                        # Run all tests
mix test --only phase1          # Run tests for a specific phase
mix format                      # Format code
```

## Architecture

The library is built in 5 sequential phases, each with its own test tag (`@tag :phase1`, etc.):

1. **Types & Parsing** — Typed structs for all Alpaca message types (Bar, Trade, Quote, etc.) and JSON parser
2. **Connection & Auth** — WebSockex-based GenServer handling connect → authenticate → ready flow
3. **Subscription Management** — Runtime subscribe/unsubscribe with delta optimization
4. **Reconnection** — Exponential backoff with automatic re-auth and re-subscribe
5. **Handler Behaviour** — `__using__` macro with no-op defaults, optional supervisor

**Module Structure:**
- `AlpacaWebsocketClient` — Top-level public API (delegates to Connection)
- `AlpacaWebsocketClient.Connection` — WebSockex GenServer managing the socket
- `AlpacaWebsocketClient.Handler` — Behaviour for consumer callbacks
- `AlpacaWebsocketClient.Types` — Typed structs for all message types
- `AlpacaWebsocketClient.Parser` — JSON frame → typed struct conversion
- `AlpacaWebsocketClient.Messages` — Outbound JSON encoding (auth, subscribe)
- `AlpacaWebsocketClient.Subscriptions` — Pure functional subscription state
- `AlpacaWebsocketClient.Reconnect` — Backoff strategy calculator

## Target Public API

```elixir
defmodule MyApp.StockHandler do
  use AlpacaWebsocketClient.Handler

  @impl true
  def handle_bar(bar), do: # process bar data
end

{:ok, pid} = AlpacaWebsocketClient.start_link(
  handler: MyApp.StockHandler,
  feed: :iex,
  subscriptions: %{bars: ["AAPL"], trades: ["TSLA"]}
)

AlpacaWebsocketClient.subscribe(pid, bars: ["SPY"])
AlpacaWebsocketClient.unsubscribe(pid, quotes: ["*"])
```

## Configuration

```elixir
config :alpaca_websocket_client,
  api_key: System.get_env("ALPACA_API_KEY"),
  api_secret: System.get_env("ALPACA_API_SECRET"),
  feed: :iex,                          # :sip | :iex | :delayed_sip | :test
  base_url: "wss://stream.data.alpaca.markets",
  sandbox: false,
  reconnect: true,
  reconnect_initial_delay: 500,
  reconnect_max_delay: 30_000,
  reconnect_max_attempts: :infinity
```

## Conventions

- All public functions return `{:ok, _}` or `{:error, _}` tagged tuples
- All types use `@enforce_keys`, `@type`, and `@moduledoc`
- Tests are tagged by phase for targeted runs
- Dependencies: `websockex ~> 0.4`, `jason ~> 1.4` (to be added in Phase 1)

## Alpaca WebSocket Protocol

- **URL:** `wss://stream.data.alpaca.markets/v2/{feed}`
- **Flow:** Connect → welcome → auth (within 10 sec) → subscribe → data
- **Channels:** trades, quotes, bars, dailyBars, updatedBars, statuses, lulds, corrections, cancelErrors, imbalances
- **Test feed:** Use `:test` feed with symbol "FAKEPACA" for integration tests
