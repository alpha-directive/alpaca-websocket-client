defmodule AlpacaWebsocketClient.Subscriptions do
  @moduledoc """
  Pure functional module for managing subscription state.

  Tracks which symbols are subscribed to on each channel using MapSets.
  Provides delta computation for efficient subscribe/unsubscribe operations
  that only send changes to the server.
  """

  @enforce_keys [
    :trades,
    :quotes,
    :bars,
    :daily_bars,
    :updated_bars,
    :statuses,
    :lulds,
    :imbalances
  ]
  defstruct [
    :trades,
    :quotes,
    :bars,
    :daily_bars,
    :updated_bars,
    :statuses,
    :lulds,
    :imbalances
  ]

  @type t :: %__MODULE__{
          trades: MapSet.t(String.t()),
          quotes: MapSet.t(String.t()),
          bars: MapSet.t(String.t()),
          daily_bars: MapSet.t(String.t()),
          updated_bars: MapSet.t(String.t()),
          statuses: MapSet.t(String.t()),
          lulds: MapSet.t(String.t()),
          imbalances: MapSet.t(String.t())
        }

  @channels [:trades, :quotes, :bars, :daily_bars, :updated_bars, :statuses, :lulds, :imbalances]

  @camel_to_snake %{
    "trades" => :trades,
    "quotes" => :quotes,
    "bars" => :bars,
    "dailyBars" => :daily_bars,
    "updatedBars" => :updated_bars,
    "statuses" => :statuses,
    "lulds" => :lulds,
    "imbalances" => :imbalances
  }

  @doc """
  Creates an empty subscription state.
  """
  @spec new() :: t()
  def new do
    %__MODULE__{
      trades: MapSet.new(),
      quotes: MapSet.new(),
      bars: MapSet.new(),
      daily_bars: MapSet.new(),
      updated_bars: MapSet.new(),
      statuses: MapSet.new(),
      lulds: MapSet.new(),
      imbalances: MapSet.new()
    }
  end

  @doc """
  Creates a subscription state from a keyword list.

  ## Examples

      iex> subs = AlpacaWebsocketClient.Subscriptions.new(bars: ["AAPL", "TSLA"], trades: ["*"])
      iex> MapSet.member?(subs.bars, "AAPL")
      true

  """
  @spec new(keyword()) :: t()
  def new(subscriptions) when is_list(subscriptions) do
    Enum.reduce(subscriptions, new(), fn {channel, symbols}, acc ->
      if channel in @channels do
        Map.put(acc, channel, MapSet.new(symbols))
      else
        acc
      end
    end)
  end

  @doc """
  Merges new subscriptions into existing state.

  Returns `{updated_state, delta}` where delta is a `Subscriptions` struct
  containing only the NEW symbols that need to be subscribed.

  ## Examples

      iex> state = AlpacaWebsocketClient.Subscriptions.new(bars: ["AAPL"])
      iex> {new_state, delta} = AlpacaWebsocketClient.Subscriptions.add(state, bars: ["TSLA"], trades: ["*"])
      iex> MapSet.member?(new_state.bars, "AAPL")
      true
      iex> MapSet.member?(new_state.bars, "TSLA")
      true
      iex> MapSet.member?(delta.bars, "TSLA")
      true
      iex> MapSet.member?(delta.bars, "AAPL")
      false

  """
  @spec add(t(), keyword()) :: {t(), t()}
  def add(%__MODULE__{} = state, subscriptions) do
    incoming = new(subscriptions)

    {updated, delta} =
      Enum.reduce(@channels, {state, new()}, fn channel, {acc_state, acc_delta} ->
        current = Map.get(acc_state, channel)
        to_add = Map.get(incoming, channel)
        new_symbols = MapSet.difference(to_add, current)
        merged = MapSet.union(current, to_add)

        {Map.put(acc_state, channel, merged), Map.put(acc_delta, channel, new_symbols)}
      end)

    {updated, delta}
  end

  @doc """
  Removes subscriptions from existing state.

  Returns `{updated_state, delta}` where delta is a `Subscriptions` struct
  containing only the symbols that were ACTUALLY REMOVED.

  ## Examples

      iex> state = AlpacaWebsocketClient.Subscriptions.new(bars: ["AAPL", "TSLA"])
      iex> {new_state, delta} = AlpacaWebsocketClient.Subscriptions.remove(state, bars: ["AAPL"])
      iex> MapSet.member?(new_state.bars, "AAPL")
      false
      iex> MapSet.member?(delta.bars, "AAPL")
      true

  """
  @spec remove(t(), keyword()) :: {t(), t()}
  def remove(%__MODULE__{} = state, subscriptions) do
    to_remove = new(subscriptions)

    {updated, delta} =
      Enum.reduce(@channels, {state, new()}, fn channel, {acc_state, acc_delta} ->
        current = Map.get(acc_state, channel)
        removing = Map.get(to_remove, channel)
        actually_removed = MapSet.intersection(current, removing)
        remaining = MapSet.difference(current, removing)

        {Map.put(acc_state, channel, remaining), Map.put(acc_delta, channel, actually_removed)}
      end)

    {updated, delta}
  end

  @doc """
  Parses an Alpaca subscription confirmation message into a Subscriptions struct.

  The confirmation message is a map with camelCase keys (e.g., "dailyBars")
  and list values.

  ## Examples

      iex> subs = AlpacaWebsocketClient.Subscriptions.from_confirmation(%{"trades" => ["AAPL"], "bars" => ["*"], "quotes" => []})
      iex> MapSet.member?(subs.trades, "AAPL")
      true

  """
  @spec from_confirmation(map()) :: t()
  def from_confirmation(confirmation) when is_map(confirmation) do
    Enum.reduce(confirmation, new(), fn {key, symbols}, acc ->
      case Map.get(@camel_to_snake, key) do
        nil -> acc
        channel -> Map.put(acc, channel, MapSet.new(symbols))
      end
    end)
  end

  @doc """
  Converts a subscriptions struct to keyword list format for `Messages.subscribe/1`.

  Only includes channels that have at least one symbol.

  ## Examples

      iex> delta = AlpacaWebsocketClient.Subscriptions.new(bars: ["AAPL"], trades: ["*"])
      iex> params = AlpacaWebsocketClient.Subscriptions.to_subscribe_params(delta)
      iex> Keyword.get(params, :bars)
      ["AAPL"]

  """
  @spec to_subscribe_params(t()) :: keyword()
  def to_subscribe_params(%__MODULE__{} = subs) do
    @channels
    |> Enum.reduce([], fn channel, acc ->
      symbols = Map.get(subs, channel)

      if MapSet.size(symbols) > 0 do
        [{channel, MapSet.to_list(symbols)} | acc]
      else
        acc
      end
    end)
    |> Enum.reverse()
  end

  @doc """
  Returns true if no symbols are subscribed on any channel.
  """
  @spec empty?(t()) :: boolean()
  def empty?(%__MODULE__{} = subs) do
    Enum.all?(@channels, fn channel ->
      MapSet.size(Map.get(subs, channel)) == 0
    end)
  end
end
