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
