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