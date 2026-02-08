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
