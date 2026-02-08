defmodule AlpacaWebsocketClient.Connection do
  @moduledoc """
  WebSockex-based GenServer that manages the WebSocket connection to Alpaca.

  Handles the connection lifecycle: connect, authenticate, subscribe,
  and dispatch parsed messages to handler callbacks.

  ## Options

    * `:handler` (required) — module implementing `AlpacaWebsocketClient.Handler`
    * `:feed` — feed to connect to (default: from config or `:iex`)
    * `:api_key` — API key (default: from config)
    * `:api_secret` — API secret (default: from config)
    * `:sandbox` — use sandbox URL (default: from config or `false`)
    * `:subscriptions` — initial subscriptions as keyword list
    * `:name` — optional GenServer name
  """

  use WebSockex

  require Logger

  alias AlpacaWebsocketClient.{Handler, Messages, Parser, Subscriptions}

  alias AlpacaWebsocketClient.Types.{
    Bar,
    Trade,
    Quote,
    DailyBar,
    UpdatedBar,
    Status,
    LULD,
    Correction,
    CancelError,
    Imbalance
  }

  defstruct [
    :handler,
    :api_key,
    :api_secret,
    :feed,
    :sandbox,
    :initial_subscriptions,
    connection_state: :connecting,
    subscriptions: nil
  ]

  @type t :: %__MODULE__{
          handler: module(),
          api_key: String.t(),
          api_secret: String.t(),
          feed: atom(),
          sandbox: boolean(),
          initial_subscriptions: keyword() | nil,
          connection_state: :connecting | :authenticating | :authenticated | :disconnected,
          subscriptions: Subscriptions.t() | nil
        }

  @default_base_url "wss://stream.data.alpaca.markets"
  @sandbox_base_url "wss://stream.data.sandbox.alpaca.markets"

  # -- Public API --

  @doc """
  Starts the WebSocket connection process.

  ## Options

  See module documentation for available options.

  ## Examples

      {:ok, pid} = AlpacaWebsocketClient.Connection.start_link(
        handler: MyApp.StockHandler,
        feed: :iex,
        subscriptions: [bars: ["AAPL"], trades: ["TSLA"]]
      )

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    handler = Keyword.fetch!(opts, :handler)
    feed = opts[:feed] || config(:feed, :iex)
    api_key = opts[:api_key] || config(:api_key)
    api_secret = opts[:api_secret] || config(:api_secret)
    sandbox = opts[:sandbox] || config(:sandbox, false)
    subscriptions = opts[:subscriptions]
    name = opts[:name]

    state = %__MODULE__{
      handler: handler,
      api_key: api_key,
      api_secret: api_secret,
      feed: feed,
      sandbox: sandbox,
      initial_subscriptions: subscriptions,
      connection_state: :connecting,
      subscriptions: Subscriptions.new()
    }

    url = build_url(feed, sandbox)

    ws_opts = if name, do: [name: name], else: []

    WebSockex.start_link(url, __MODULE__, state, ws_opts)
  end

  @doc """
  Subscribes to additional symbols on the given channels.

  Computes the delta (only new symbols) and sends a subscribe message
  if the delta is non-empty.

  ## Examples

      AlpacaWebsocketClient.Connection.subscribe(pid, bars: ["SPY"], trades: ["AAPL"])

  """
  @spec subscribe(pid() | atom(), keyword()) :: :ok
  def subscribe(pid, subscriptions) do
    WebSockex.cast(pid, {:subscribe, subscriptions})
  end

  @doc """
  Unsubscribes from symbols on the given channels.

  Computes the delta (only actually-subscribed symbols) and sends an
  unsubscribe message if the delta is non-empty.

  ## Examples

      AlpacaWebsocketClient.Connection.unsubscribe(pid, quotes: ["*"])

  """
  @spec unsubscribe(pid() | atom(), keyword()) :: :ok
  def unsubscribe(pid, subscriptions) do
    WebSockex.cast(pid, {:unsubscribe, subscriptions})
  end

  @doc """
  Returns the current subscription state.
  """
  @spec subscriptions(pid() | atom()) :: {:ok, Subscriptions.t()}
  def subscriptions(pid) do
    send(pid, {:get_subscriptions, self()})

    receive do
      {:subscriptions, subs} -> {:ok, subs}
    after
      5_000 -> {:error, :timeout}
    end
  end

  @doc """
  Returns true if the connection is authenticated and ready.
  """
  @spec connected?(pid() | atom()) :: boolean()
  def connected?(pid) do
    send(pid, {:get_connected, self()})

    receive do
      {:connected, result} -> result
    after
      5_000 -> false
    end
  end

  @doc """
  Builds the WebSocket URL for the given feed and sandbox configuration.
  """
  @spec build_url(atom(), boolean()) :: String.t()
  def build_url(feed, sandbox \\ false) do
    base = if sandbox, do: @sandbox_base_url, else: config(:base_url, @default_base_url)
    "#{base}/v2/#{feed}"
  end

  # -- WebSockex Callbacks --

  @impl WebSockex
  def handle_connect(_conn, state) do
    Logger.info("WebSocket connected, awaiting welcome message")
    {:ok, %{state | connection_state: :connecting}}
  end

  @impl WebSockex
  def handle_frame({:text, text}, state) do
    text
    |> Parser.parse_frame()
    |> Enum.reduce({:ok, state}, fn
      _msg, {:close, _reason, _state} = close ->
        close

      msg, {:ok, acc_state} ->
        handle_parsed_message(msg, acc_state)

      msg, {:reply, _frame, acc_state} = prev_reply ->
        case handle_parsed_message(msg, acc_state) do
          {:ok, new_state} -> {:reply, elem(prev_reply, 1), new_state}
          other -> other
        end
    end)
  end

  def handle_frame(_frame, state), do: {:ok, state}

  @impl WebSockex
  def handle_cast({:subscribe, new_subs}, state) do
    {updated, delta} = Subscriptions.add(state.subscriptions, new_subs)
    new_state = %{state | subscriptions: updated}

    if Subscriptions.empty?(delta) do
      {:ok, new_state}
    else
      params = Subscriptions.to_subscribe_params(delta)
      msg = Messages.subscribe(params)
      {:reply, {:text, msg}, new_state}
    end
  end

  def handle_cast({:unsubscribe, remove_subs}, state) do
    {updated, delta} = Subscriptions.remove(state.subscriptions, remove_subs)
    new_state = %{state | subscriptions: updated}

    if Subscriptions.empty?(delta) do
      {:ok, new_state}
    else
      params = Subscriptions.to_subscribe_params(delta)
      msg = Messages.unsubscribe(params)
      {:reply, {:text, msg}, new_state}
    end
  end

  @impl WebSockex
  def handle_info({:get_subscriptions, caller}, state) do
    send(caller, {:subscriptions, state.subscriptions})
    {:ok, state}
  end

  def handle_info({:get_connected, caller}, state) do
    send(caller, {:connected, state.connection_state == :authenticated})
    {:ok, state}
  end

  def handle_info(_msg, state), do: {:ok, state}

  @impl WebSockex
  def handle_disconnect(%{reason: reason}, state) do
    Logger.info("WebSocket disconnected: #{inspect(reason)}")
    new_state = %{state | connection_state: :disconnected}
    Handler.safe_call(state.handler, :handle_disconnect, [reason, %{will_reconnect: false}])
    {:ok, new_state}
  end

  @impl WebSockex
  def terminate(reason, state) do
    Logger.debug("WebSocket terminating: #{inspect(reason)}")
    Handler.safe_call(state.handler, :handle_disconnect, [reason, %{will_reconnect: false}])
    :ok
  end

  # -- Internal message handling --

  defp handle_parsed_message({:connected}, state) do
    Logger.info("Received welcome, sending auth")
    auth_msg = Messages.auth(state.api_key, state.api_secret)
    {:reply, {:text, auth_msg}, %{state | connection_state: :authenticating}}
  end

  defp handle_parsed_message({:authenticated}, state) do
    Logger.info("Authentication successful")
    new_state = %{state | connection_state: :authenticated}
    Handler.safe_call(state.handler, :handle_connect, [%{feed: state.feed}])

    if state.initial_subscriptions do
      sub_msg = Messages.subscribe(state.initial_subscriptions)
      {:reply, {:text, sub_msg}, new_state}
    else
      {:ok, new_state}
    end
  end

  defp handle_parsed_message({:subscription, sub_state}, state) do
    Logger.debug("Subscription updated: #{inspect(sub_state)}")
    new_subs = Subscriptions.from_confirmation(sub_state)
    {:ok, %{state | subscriptions: new_subs}}
  end

  defp handle_parsed_message({:error, code, message}, state) do
    Logger.error("Alpaca error (#{code}): #{message}")
    Handler.safe_call(state.handler, :handle_error, [code, message])

    if message in ["auth failed", "auth timeout"] do
      {:close, {code, message}, %{state | connection_state: :disconnected}}
    else
      {:ok, state}
    end
  end

  defp handle_parsed_message({:unknown, msg}, state) do
    Logger.warning("Unknown message type: #{inspect(msg)}")
    {:ok, state}
  end

  defp handle_parsed_message(%Bar{} = msg, state) do
    Handler.safe_call(state.handler, :handle_bar, [msg])
    {:ok, state}
  end

  defp handle_parsed_message(%Trade{} = msg, state) do
    Handler.safe_call(state.handler, :handle_trade, [msg])
    {:ok, state}
  end

  defp handle_parsed_message(%Quote{} = msg, state) do
    Handler.safe_call(state.handler, :handle_quote, [msg])
    {:ok, state}
  end

  defp handle_parsed_message(%DailyBar{} = msg, state) do
    Handler.safe_call(state.handler, :handle_daily_bar, [msg])
    {:ok, state}
  end

  defp handle_parsed_message(%UpdatedBar{} = msg, state) do
    Handler.safe_call(state.handler, :handle_updated_bar, [msg])
    {:ok, state}
  end

  defp handle_parsed_message(%Status{} = msg, state) do
    Handler.safe_call(state.handler, :handle_status, [msg])
    {:ok, state}
  end

  defp handle_parsed_message(%LULD{} = msg, state) do
    Handler.safe_call(state.handler, :handle_luld, [msg])
    {:ok, state}
  end

  defp handle_parsed_message(%Correction{} = msg, state) do
    Handler.safe_call(state.handler, :handle_correction, [msg])
    {:ok, state}
  end

  defp handle_parsed_message(%CancelError{} = msg, state) do
    Handler.safe_call(state.handler, :handle_cancel_error, [msg])
    {:ok, state}
  end

  defp handle_parsed_message(%Imbalance{} = msg, state) do
    Handler.safe_call(state.handler, :handle_imbalance, [msg])
    {:ok, state}
  end

  defp config(key, default \\ nil) do
    Application.get_env(:alpaca_websocket_client, key, default)
  end
end
