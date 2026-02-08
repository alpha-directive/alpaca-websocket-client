defmodule AlpacaWebsocketClient.Messages do
  @moduledoc """
  Outbound JSON message encoding for the Alpaca WebSocket protocol.

  Builds JSON strings for authentication, subscribe, and unsubscribe
  messages. Handles the snake_case (Elixir) to camelCase (JSON) key
  conversion.
  """

  @subscription_key_map %{
    trades: "trades",
    quotes: "quotes",
    bars: "bars",
    daily_bars: "dailyBars",
    updated_bars: "updatedBars",
    statuses: "statuses",
    lulds: "lulds",
    imbalances: "imbalances"
  }

  @doc """
  Returns a JSON string for the authentication message.

  ## Examples

      iex> AlpacaWebsocketClient.Messages.auth("key123", "secret456")
      ~s({"action":"auth","key":"key123","secret":"secret456"})

  """
  @spec auth(String.t(), String.t()) :: String.t()
  def auth(key, secret) do
    Jason.encode!(%{"action" => "auth", "key" => key, "secret" => secret})
  end

  @doc """
  Returns a JSON string for a subscribe message.

  Takes a keyword list where keys are channel names (snake_case) and
  values are lists of symbols. Keys are converted to camelCase for the
  JSON payload.

  ## Examples

      iex> AlpacaWebsocketClient.Messages.subscribe(bars: ["AAPL"], trades: ["*"])
      ~s({"action":"subscribe","bars":["AAPL"],"trades":["*"]})

  """
  @spec subscribe(keyword()) :: String.t()
  def subscribe(subscriptions) do
    build_subscription_message("subscribe", subscriptions)
  end

  @doc """
  Returns a JSON string for an unsubscribe message.

  Takes the same format as `subscribe/1`.

  ## Examples

      iex> AlpacaWebsocketClient.Messages.unsubscribe(quotes: ["*"])
      ~s({"action":"unsubscribe","quotes":["*"]})

  """
  @spec unsubscribe(keyword()) :: String.t()
  def unsubscribe(subscriptions) do
    build_subscription_message("unsubscribe", subscriptions)
  end

  defp build_subscription_message(action, subscriptions) do
    params =
      subscriptions
      |> Enum.reduce(%{"action" => action}, fn {key, symbols}, acc ->
        case Map.get(@subscription_key_map, key) do
          nil -> acc
          json_key -> Map.put(acc, json_key, symbols)
        end
      end)

    Jason.encode!(params)
  end
end
