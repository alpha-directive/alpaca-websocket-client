# AlpacaWebsocketClient — Project Plan

## Summary

A standalone Elixir library that connects to Alpaca's real-time stock market data WebSocket and streams trades, quotes, bars, and other market events to consumers via a behaviour callback pattern.

## Design Decisions

| Decision | Choice | Rationale |
|---|---|---|
| **Scope** | Stock market data only (v2) | Primary use case; crypto/news/trading updates deferred |
| **WebSocket lib** | WebSockex | GenServer-based, handles ping/pong, clean lifecycle callbacks |
| **Consumer pattern** | Behaviour (callback module) | Zero dependencies; Signal implements it and bridges to PubSub |
| **Reconnection** | Fully automatic | Exponential backoff + re-auth + re-subscribe, no consumer intervention |
| **Relationship** | Independent of alpaca_api_client | Own types, own modules; shares same config env keys |
| **Naming** | `alpaca_websocket_client` / `AlpacaWebsocketClient` | Consistent with alpaca_api_client naming convention |

## API Surface (Target)

```elixir
# 1. Define a handler
defmodule MyApp.StockHandler do
  @behaviour AlpacaWebsocketClient.Handler

  @impl true
  def handle_bar(bar), do: # ...

  @impl true
  def handle_trade(trade), do: # ...

  @impl true
  def handle_quote(quote), do: # ...

  # ... other callbacks with default no-op implementations
end

# 2. Start the client
{:ok, pid} = AlpacaWebsocketClient.start_link(
  handler: MyApp.StockHandler,
  feed: :iex,                    # :sip | :iex | :delayed_sip
  subscriptions: %{
    bars: ["AAPL", "TSLA"],
    trades: ["NVDA"],
    quotes: ["*"]
  }
)

# 3. Manage subscriptions at runtime
AlpacaWebsocketClient.subscribe(pid, bars: ["SPY"], trades: ["AAPL"])
AlpacaWebsocketClient.unsubscribe(pid, quotes: ["*"])
```

## Alpaca WebSocket Protocol Reference

**URL:** `wss://stream.data.alpaca.markets/v2/{feed}`
- Feeds: `sip`, `iex`, `delayed_sip` (plus beta: `v1beta1/boats`, `v1beta1/overnight`)
- Sandbox: `wss://stream.data.sandbox.alpaca.markets/v2/{feed}`
- Test: `wss://stream.data.alpaca.markets/v2/test` (symbol: FAKEPACA)

**Connection flow:**
1. Connect → receive `[{"T":"success","msg":"connected"}]`
2. Auth within 10 seconds → `{"action":"auth","key":"...","secret":"..."}`
3. Receive `[{"T":"success","msg":"authenticated"}]`
4. Subscribe → `{"action":"subscribe","trades":["AAPL"],"bars":["*"]}`
5. Receive subscription confirmation with current subscription state
6. Begin receiving data as JSON arrays (multiple messages per frame)

**Channels (stock stream):**
- `trades` (T: "t") — individual trades
- `quotes` (T: "q") — best bid/ask
- `bars` (T: "b") — minute bars
- `dailyBars` (T: "d") — daily aggregates
- `updatedBars` (T: "u") — late trade corrections to bars
- `statuses` (T: "s") — trading halts/resumes
- `lulds` (T: "l") — limit up/limit down bands
- `corrections` (T: "c") — trade corrections (auto with trades)
- `cancelErrors` (T: "x") — trade cancels (auto with trades)
- `imbalances` (T: "i") — order imbalances

**Connection limit:** 1 per endpoint per subscription tier.
**Compression:** RFC-7692 (per-message deflate).

**Error messages:**
- `auth failed` — bad credentials
- `auth timeout` — didn't auth within 10 seconds
- `connection limit exceeded` — already connected elsewhere
- `subscription limit exceeded` — too many symbols
- `invalid action` / `invalid subscribe` — malformed messages

## Architecture

```
AlpacaWebsocketClient
├── Application              # Optional app supervisor
├── Connection               # WebSockex GenServer - owns the socket
│   ├── connects, authenticates, manages lifecycle
│   ├── parses incoming frames → typed structs
│   └── delegates to Handler behaviour callbacks
├── Handler                  # Behaviour definition
│   ├── handle_bar/1, handle_trade/1, handle_quote/1
│   ├── handle_daily_bar/1, handle_updated_bar/1
│   ├── handle_status/1, handle_luld/1
│   ├── handle_correction/1, handle_cancel_error/1
│   ├── handle_imbalance/1
│   ├── handle_connect/1, handle_disconnect/2
│   └── All callbacks optional via __using__ macro with no-op defaults
├── Subscriptions            # Subscription state tracking + message building
├── Reconnect                # Exponential backoff strategy
├── Messages                 # JSON encoding of outbound messages
│   ├── auth/2, subscribe/1, unsubscribe/1
│   └── Returns encoded JSON strings
└── Types                    # Typed structs for all message types
    ├── Bar, Trade, Quote
    ├── DailyBar, UpdatedBar
    ├── Status, LULD
    ├── Correction, CancelError
    ├── Imbalance
    └── SubscriptionState
```

## Configuration

```elixir
# config/config.exs (same env keys as alpaca_api_client)
config :alpaca_websocket_client,
  api_key: System.get_env("ALPACA_API_KEY"),
  api_secret: System.get_env("ALPACA_API_SECRET"),
  feed: :iex,                          # default feed
  base_url: "wss://stream.data.alpaca.markets",
  sandbox: false,                      # use sandbox URL when true
  reconnect: true,                     # auto-reconnect on disconnect
  reconnect_initial_delay: 500,        # ms
  reconnect_max_delay: 30_000,         # ms
  reconnect_max_attempts: :infinity    # or integer
```

---

## Ralph Loop Phases

### Phase 0: Setup (Manual)

```bash
# Create the project
mix new alpaca_websocket_client --sup
cd alpaca_websocket_client

# Create CLAUDE.md with project context
```

**CLAUDE.md contents:**
```markdown
# AlpacaWebsocketClient

Elixir library for streaming real-time stock market data from Alpaca's WebSocket API.

## Key Conventions
- Module prefix: AlpacaWebsocketClient
- All public functions return tagged tuples {:ok, _} | {:error, _}
- All types are typed structs with @type and @enforce_keys
- Use @moduledoc and @doc on all public modules/functions
- Tests use ExUnit with Mox for WebSocket mocking
- No Phoenix dependency — this is a standalone library

## Dependencies
- websockex ~> 0.4 (WebSocket client)
- jason ~> 1.4 (JSON encoding/decoding)

## Testing
- Tag tests by phase: @tag :phase1, @tag :phase2, etc.
- Run specific phase: mix test --only phase1
- Mock WebSockex for unit tests

## Config
- :alpaca_websocket_client, :api_key
- :alpaca_websocket_client, :api_secret
- :alpaca_websocket_client, :feed (default :iex)
- :alpaca_websocket_client, :base_url
- :alpaca_websocket_client, :sandbox (default false)
```

---

### Phase 1: Types & Message Parsing

**Prompt file:** `PROMPT_PHASE1.md`

```markdown
Build the typed structs and JSON message parser for the Alpaca stock WebSocket stream.

## Context
Read CLAUDE.md for project conventions. This is Phase 1 of a WebSocket client library
for Alpaca's real-time stock data stream. Messages arrive as JSON arrays where each
element has a "T" field indicating the message type.

## Requirements

### Types module: AlpacaWebsocketClient.Types

Create typed structs with @enforce_keys and @type for each message type:

1. **Bar** (T: "b") — symbol, open, high, low, close, volume, trade_count, vwap, timestamp
2. **Trade** (T: "t") — symbol, trade_id, exchange, price, size, conditions, timestamp, tape
3. **Quote** (T: "q") — symbol, ask_exchange, ask_price, ask_size, bid_exchange, bid_price, bid_size, conditions, timestamp, tape
4. **DailyBar** (T: "d") — same fields as Bar
5. **UpdatedBar** (T: "u") — same fields as Bar
6. **Status** (T: "s") — symbol, status_code, status_message, reason_code, reason_message, timestamp, tape
7. **LULD** (T: "l") — symbol, limit_up, limit_down, indicator, timestamp, tape
8. **Correction** (T: "c") — symbol, exchange, original_id, original_price, original_size, original_conditions, corrected_id, corrected_price, corrected_size, corrected_conditions, timestamp, tape
9. **CancelError** (T: "x") — symbol, trade_id, exchange, price, size, action, timestamp, tape
10. **Imbalance** (T: "i") — symbol, price, tape, timestamp

All timestamp fields must be parsed to DateTime structs.

### Parser module: AlpacaWebsocketClient.Parser

- `parse_frame/1` — takes a raw JSON string (which is a JSON array), decodes it, and
  returns a list of typed structs
- Handle control messages: `{"T":"success","msg":"connected"}`,
  `{"T":"success","msg":"authenticated"}`, `{"T":"subscription",...}`,
  `{"T":"error",...}` — return these as tagged tuples:
  `{:connected}`, `{:authenticated}`, `{:subscription, map}`, `{:error, code, message}`
- Unknown message types return `{:unknown, map}`
- The parser must be a pure function with no side effects

### Messages module: AlpacaWebsocketClient.Messages

- `auth(key, secret)` — returns JSON string for auth message
- `subscribe(subscriptions)` — takes keyword list like `[bars: ["AAPL"], trades: ["*"]]`,
  returns JSON string. Support keys: :trades, :quotes, :bars, :daily_bars, :updated_bars,
  :statuses, :lulds, :imbalances
- `unsubscribe(subscriptions)` — same format, returns unsubscribe JSON string

Note: the JSON keys use camelCase (dailyBars, updatedBars) but Elixir uses snake_case.

### Tests
- Tag all tests with `@tag :phase1`
- Test parsing of every message type with realistic fixture data from the Alpaca docs
- Test that timestamps parse to DateTime correctly
- Test control message parsing (success, error, subscription)
- Test Messages encoding produces valid JSON with correct keys
- Test edge cases: empty arrays, multiple messages in one frame, unknown T values

When complete:
- All tests pass: `mix test --only phase1`
- Every struct has @enforce_keys, @type, and @moduledoc
- Parser handles all 10 data message types + 4 control message types
- Output: <promise>PHASE1_COMPLETE</promise>
```

**Run:**
```bash
/ralph-loop "$(cat PROMPT_PHASE1.md)" --max-iterations 25
```

---

### Phase 2: Connection & Authentication

**Prompt file:** `PROMPT_PHASE2.md`

```markdown
Build the WebSocket connection module that connects to Alpaca and authenticates.

## Context
Read CLAUDE.md for project conventions. Phase 1 is complete — typed structs and parser
exist in AlpacaWebsocketClient.Types, AlpacaWebsocketClient.Parser, and
AlpacaWebsocketClient.Messages. This is Phase 2.

## Requirements

### Connection module: AlpacaWebsocketClient.Connection

A GenServer (using WebSockex) that:

1. **Connects** to the appropriate Alpaca WebSocket URL based on config:
   - URL pattern: `{base_url}/v2/{feed}`
   - Feed from config or start_link opts (default :iex)
   - Sandbox support: `wss://stream.data.sandbox.alpaca.markets/v2/{feed}`
   - Test feed: when feed is :test, URL is `{base_url}/v2/test`

2. **Authenticates** on connect:
   - On receiving the welcome message `{"T":"success","msg":"connected"}`, immediately
     send auth message using credentials from config or start_link opts
   - Track connection state: :connecting, :authenticating, :authenticated, :disconnected
   - If auth fails, log error and disconnect

3. **State management:**
   - Tracks current connection state
   - Stores handler module reference
   - Stores current subscriptions (for re-subscribe on reconnect)
   - Stores config (feed, credentials, etc.)

4. **start_link/1 options:**
   - `:handler` (required) — module implementing AlpacaWebsocketClient.Handler
   - `:feed` — override config feed
   - `:api_key` — override config key
   - `:api_secret` — override config secret
   - `:sandbox` — override config sandbox flag
   - `:subscriptions` — initial subscriptions map
   - `:name` — optional GenServer name

5. **WebSockex callbacks:**
   - `handle_connect/2` — log connection, state -> :authenticating
   - `handle_frame/2` — decode with Parser, dispatch based on message type
   - `handle_disconnect/2` — log, state -> :disconnected (reconnect in Phase 4)
   - `terminate/2` — cleanup

6. **Frame handling after parsing:**
   - `{:connected}` → send auth message
   - `{:authenticated}` → state -> :authenticated, send initial subscriptions if any,
     call handler.handle_connect/1
   - `{:subscription, state}` → update tracked subscriptions
   - `{:error, code, msg}` → log, call handler.handle_error/2
   - Data structs (Bar, Trade, etc.) → call appropriate handler callback
   - `{:unknown, _}` → log warning, ignore

### Tests
- Tag all tests with `@tag :phase2`
- Test URL construction for each feed type (sip, iex, delayed_sip, test, sandbox)
- Test that start_link validates required :handler option
- Test state transitions: connecting -> authenticating -> authenticated
- Test that auth message is sent after receiving welcome
- Test that initial subscriptions are sent after authentication
- Test frame dispatch to correct handler callbacks
- Use a mock handler module for testing
- Use Mox or a test helper to simulate WebSocket frames

When complete:
- All tests pass: `mix test --only phase2`
- Can construct correct URLs for all feed/sandbox combinations
- Auth flow works: connect → welcome → auth → authenticated → subscribe
- Handler callbacks are invoked correctly
- Output: <promise>PHASE2_COMPLETE</promise>
```

**Run:**
```bash
/ralph-loop "$(cat PROMPT_PHASE2.md)" --max-iterations 30
```

---

### Phase 3: Subscription Management

**Prompt file:** `PROMPT_PHASE3.md`

```markdown
Build runtime subscription management for the WebSocket client.

## Context
Read CLAUDE.md for project conventions. Phases 1-2 are complete. The Connection module
can connect, authenticate, and dispatch initial subscriptions. This is Phase 3.

## Requirements

### Subscriptions module: AlpacaWebsocketClient.Subscriptions

A pure functional module that manages subscription state:

1. **State struct** with fields for each channel (trades, quotes, bars, daily_bars,
   updated_bars, statuses, lulds, imbalances) — each is a MapSet of symbols

2. **new/0** — empty subscription state
3. **new/1** — from keyword list like `[bars: ["AAPL"], trades: ["*"]]`
4. **add/2** — merge new subscriptions into existing state, return
   `{updated_state, delta}` where delta is only the NEW symbols to subscribe
5. **remove/2** — subtract subscriptions from state, return
   `{updated_state, delta}` where delta is only the REMOVED symbols to unsubscribe
6. **from_confirmation/1** — parse the subscription confirmation message from Alpaca
   (which includes all current subscriptions) into a Subscriptions struct
7. **to_subscribe_params/1** — convert a delta to the keyword list format
   Messages.subscribe/1 expects
8. **empty?/1** — returns true if no subscriptions

### Connection integration

Add public API functions to AlpacaWebsocketClient.Connection:

1. **subscribe/2** — `subscribe(pid, bars: ["SPY"])` — computes delta, sends subscribe
   message if delta is non-empty, updates internal state
2. **unsubscribe/2** — same pattern for unsubscribe
3. **subscriptions/1** — returns current subscription state
4. **connected?/1** — returns true if authenticated and connected

### Top-level API module: AlpacaWebsocketClient

Create the main module that delegates to Connection:

1. **start_link/1** — delegates to Connection.start_link
2. **subscribe/2** — delegates to Connection
3. **unsubscribe/2** — delegates to Connection
4. **subscriptions/1** — delegates to Connection
5. **connected?/1** — delegates to Connection
6. **stop/1** — graceful shutdown

### Tests
- Tag all tests with `@tag :phase3`
- Test Subscriptions state management (add, remove, delta computation)
- Test that subscribing to already-subscribed symbols produces empty delta (no message sent)
- Test that unsubscribing from non-subscribed symbols produces empty delta
- Test wildcard "*" handling
- Test from_confirmation/1 with realistic Alpaca confirmation payloads
- Test the public API through AlpacaWebsocketClient module
- Test that subscribe/unsubscribe sends correct WebSocket messages

When complete:
- All tests pass: `mix test --only phase3`
- Runtime subscribe/unsubscribe works with delta optimization
- Top-level API module provides clean interface
- Output: <promise>PHASE3_COMPLETE</promise>
```

**Run:**
```bash
/ralph-loop "$(cat PROMPT_PHASE3.md)" --max-iterations 25
```

---

### Phase 4: Reconnection & Resilience

**Prompt file:** `PROMPT_PHASE4.md`

```markdown
Build automatic reconnection with exponential backoff, re-authentication,
and re-subscription.

## Context
Read CLAUDE.md for project conventions. Phases 1-3 are complete. The Connection module
connects, authenticates, manages subscriptions, and dispatches to handlers. This is Phase 4.

## Requirements

### Reconnect module: AlpacaWebsocketClient.Reconnect

A pure functional module for backoff strategy:

1. **State struct:**
   - attempt (integer, starts at 0)
   - initial_delay (ms, default 500)
   - max_delay (ms, default 30_000)
   - max_attempts (:infinity or integer)
   - jitter (boolean, default true — add ±20% randomness)

2. **new/1** — create from opts keyword list
3. **next_delay/1** — returns `{:reconnect, delay_ms, updated_state}` or
   `{:stop, :max_attempts_reached}`. Uses exponential backoff: `min(initial * 2^attempt, max)`
   with optional jitter
4. **reset/1** — reset attempt counter to 0 (called on successful connection)
5. **exhausted?/1** — true if max attempts reached

### Connection integration

Modify AlpacaWebsocketClient.Connection to handle disconnects:

1. On `handle_disconnect/2`:
   - If reconnect enabled: compute next delay, schedule reconnect via Process.send_after
   - If reconnect disabled or exhausted: call handler.handle_disconnect/2 with
     reason and stop
   - Log each reconnect attempt with attempt number and delay

2. On successful re-authentication:
   - Reset backoff counter
   - Re-subscribe to ALL previously tracked subscriptions (full state, not delta)
   - Call handler.handle_connect/1 so consumer knows connection is back

3. Handle the "connection limit exceeded" error specifically:
   - This means another client is connected — use longer backoff
   - Log a clear warning message

4. Config options (from start_link opts or app config):
   - `:reconnect` (boolean, default true)
   - `:reconnect_initial_delay` (ms, default 500)
   - `:reconnect_max_delay` (ms, default 30_000)
   - `:reconnect_max_attempts` (:infinity or integer)

### Handler behaviour update

Add to AlpacaWebsocketClient.Handler:

- `handle_disconnect(reason, metadata)` — called on disconnect.
  metadata includes: attempt_number, next_delay (nil if not reconnecting), will_reconnect
- `handle_error(code, message)` — called on Alpaca error messages

Both should have default no-op implementations via __using__.

### Tests
- Tag all tests with `@tag :phase4`
- Test Reconnect backoff calculation (exponential growth, max cap, jitter bounds)
- Test Reconnect max_attempts exhaustion
- Test Reconnect reset after successful connection
- Test that disconnect triggers reconnect scheduling
- Test that re-authentication happens on reconnect
- Test that full subscription state is re-sent on reconnect (not just delta)
- Test that handler.handle_disconnect is called with correct metadata
- Test connection_limit_exceeded handling
- Test reconnect disabled (reconnect: false) stops on disconnect

When complete:
- All tests pass: `mix test --only phase4`
- Automatic reconnect with exponential backoff works
- Full re-auth and re-subscribe on reconnect
- Handler notified of connect/disconnect lifecycle
- Output: <promise>PHASE4_COMPLETE</promise>
```

**Run:**
```bash
/ralph-loop "$(cat PROMPT_PHASE4.md)" --max-iterations 30
```

---

### Phase 5: Handler Behaviour & Supervision

**Prompt file:** `PROMPT_PHASE5.md`

```markdown
Finalize the Handler behaviour with __using__ macro defaults and build an
optional supervision tree.

## Context
Read CLAUDE.md for project conventions. Phases 1-4 are complete. Connection, parsing,
subscriptions, and reconnection all work. This is Phase 5 — polish and supervision.

## Requirements

### Handler behaviour: AlpacaWebsocketClient.Handler

Finalize the behaviour with all callbacks and a __using__ macro:

```elixir
defmodule AlpacaWebsocketClient.Handler do
  @callback handle_trade(AlpacaWebsocketClient.Types.Trade.t()) :: :ok
  @callback handle_quote(AlpacaWebsocketClient.Types.Quote.t()) :: :ok
  @callback handle_bar(AlpacaWebsocketClient.Types.Bar.t()) :: :ok
  @callback handle_daily_bar(AlpacaWebsocketClient.Types.DailyBar.t()) :: :ok
  @callback handle_updated_bar(AlpacaWebsocketClient.Types.UpdatedBar.t()) :: :ok
  @callback handle_status(AlpacaWebsocketClient.Types.Status.t()) :: :ok
  @callback handle_luld(AlpacaWebsocketClient.Types.LULD.t()) :: :ok
  @callback handle_correction(AlpacaWebsocketClient.Types.Correction.t()) :: :ok
  @callback handle_cancel_error(AlpacaWebsocketClient.Types.CancelError.t()) :: :ok
  @callback handle_imbalance(AlpacaWebsocketClient.Types.Imbalance.t()) :: :ok
  @callback handle_connect(map()) :: :ok
  @callback handle_disconnect(reason :: term(), metadata :: map()) :: :ok
  @callback handle_error(code :: integer() | nil, message :: String.t()) :: :ok

  @optional_callbacks [all of the above]

  defmacro __using__(_opts) do
    # Generate default no-op implementations for all callbacks
  end
end
```

The __using__ macro must generate default implementations that return :ok for every
callback, so consumers only implement the callbacks they care about.

### Supervision

Create AlpacaWebsocketClient.Supervisor — a simple one_for_one supervisor:

1. Can supervise one or more Connection processes
2. `start_link/1` accepts opts passed through to Connection
3. `start_child/2` adds a new connection under the supervisor
4. Handles restart strategy: the supervisor restarts the Connection process
   if it crashes, but the Connection's internal reconnect handles network disconnects

Also ensure AlpacaWebsocketClient.Application starts the supervisor if the
library is used as an OTP application (optional, not started by default).

### Documentation

- Add @moduledoc to every module with usage examples
- Add @doc to every public function
- Add a README.md with:
  - Installation instructions
  - Quick start example
  - Configuration reference
  - Available channels and message types
  - Handler behaviour documentation
  - Reconnection behavior explanation

### Final integration tests

- A full lifecycle test using the test feed (FAKEPACA):
  connect → auth → subscribe → receive messages → unsubscribe → disconnect
- Test the __using__ macro: module with no callbacks implemented still works
- Test the __using__ macro: module with partial callbacks implemented works
- Test supervisor start/stop/restart

### Tests
- Tag all tests with `@tag :phase5`
- All previous phase tests must still pass

When complete:
- ALL tests pass: `mix test` (all phases)
- mix format --check-formatted passes
- No compiler warnings
- Handler __using__ macro works with partial implementations
- Supervisor tree is functional
- README.md exists with complete documentation
- Output: <promise>PHASE5_COMPLETE</promise>
```

**Run:**
```bash
/ralph-loop "$(cat PROMPT_PHASE5.md)" --max-iterations 30
```

---

## Phase Dependency Graph

```
Phase 1: Types & Parsing ──────────┐
                                    ├──→ Phase 2: Connection & Auth
                                    │         │
                                    │         ├──→ Phase 3: Subscriptions
                                    │         │         │
                                    │         │         ├──→ Phase 4: Reconnection
                                    │         │         │         │
                                    │         │         │         ├──→ Phase 5: Handler & Supervision
```

Each phase builds on the previous. Commit between phases for easy rollback.

## Run All Phases Script

```bash
#!/bin/bash
set -e

PHASES=(1 2 3 4 5)

for phase in "${PHASES[@]}"; do
  echo "=========================================="
  echo "Starting Phase $phase"
  echo "=========================================="

  /ralph-loop "$(cat PROMPT_PHASE${phase}.md)" --max-iterations 30

  # Verify
  if ! mix test --only phase${phase}; then
    echo "ERROR: Phase $phase tests failed!"
    exit 1
  fi

  echo "Phase $phase COMPLETE ✓"

  git add -A
  git commit -m "Phase $phase complete" || true
done

echo ""
echo "Running full test suite..."
mix test

echo "Running quality checks..."
mix format --check-formatted
mix credo --strict

echo "BUILD SUCCESSFUL ✓"
```

## Quick Reference

```bash
# Individual phases
/ralph-loop "$(cat PROMPT_PHASE1.md)" --max-iterations 25   # Types & Parsing
/ralph-loop "$(cat PROMPT_PHASE2.md)" --max-iterations 30   # Connection & Auth
/ralph-loop "$(cat PROMPT_PHASE3.md)" --max-iterations 25   # Subscriptions
/ralph-loop "$(cat PROMPT_PHASE4.md)" --max-iterations 30   # Reconnection
/ralph-loop "$(cat PROMPT_PHASE5.md)" --max-iterations 30   # Handler & Supervision

# Verify specific phase
mix test --only phase1

# Run all tests
mix test

# Quality checks
mix format --check-formatted
mix credo --strict
```

## Tips

1. **Run phases sequentially** — each builds on the previous
2. **Commit between phases** — easy rollback if something goes sideways
3. **Phase 1 is the foundation** — get this right and everything else flows
4. **WebSockex mocking** — the trickiest testing challenge; Phase 2 will establish the pattern
5. **Test feed** — use `:test` feed with FAKEPACA symbol for integration tests
6. **If stuck, add guardrails** — edit the prompt with more specific guidance