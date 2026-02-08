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