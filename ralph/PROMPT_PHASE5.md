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
