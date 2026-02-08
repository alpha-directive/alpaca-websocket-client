defmodule AlpacaWebsocketClient.SubscriptionsTest do
  use ExUnit.Case, async: true

  alias AlpacaWebsocketClient.Subscriptions

  @moduletag :phase3

  describe "new/0" do
    test "creates empty subscription state" do
      subs = Subscriptions.new()
      assert MapSet.size(subs.trades) == 0
      assert MapSet.size(subs.quotes) == 0
      assert MapSet.size(subs.bars) == 0
      assert MapSet.size(subs.daily_bars) == 0
      assert MapSet.size(subs.updated_bars) == 0
      assert MapSet.size(subs.statuses) == 0
      assert MapSet.size(subs.lulds) == 0
      assert MapSet.size(subs.imbalances) == 0
    end
  end

  describe "new/1" do
    test "creates state from keyword list" do
      subs = Subscriptions.new(bars: ["AAPL", "TSLA"], trades: ["*"])
      assert MapSet.member?(subs.bars, "AAPL")
      assert MapSet.member?(subs.bars, "TSLA")
      assert MapSet.member?(subs.trades, "*")
      assert MapSet.size(subs.quotes) == 0
    end

    test "handles all channel keys" do
      subs =
        Subscriptions.new(
          trades: ["A"],
          quotes: ["B"],
          bars: ["C"],
          daily_bars: ["D"],
          updated_bars: ["E"],
          statuses: ["F"],
          lulds: ["G"],
          imbalances: ["H"]
        )

      assert MapSet.member?(subs.trades, "A")
      assert MapSet.member?(subs.quotes, "B")
      assert MapSet.member?(subs.bars, "C")
      assert MapSet.member?(subs.daily_bars, "D")
      assert MapSet.member?(subs.updated_bars, "E")
      assert MapSet.member?(subs.statuses, "F")
      assert MapSet.member?(subs.lulds, "G")
      assert MapSet.member?(subs.imbalances, "H")
    end

    test "ignores unknown channel keys" do
      subs = Subscriptions.new(bars: ["AAPL"], unknown: ["X"])
      assert MapSet.member?(subs.bars, "AAPL")
    end

    test "handles empty list" do
      subs = Subscriptions.new([])
      assert Subscriptions.empty?(subs)
    end
  end

  describe "add/2" do
    test "adds new symbols to empty state" do
      state = Subscriptions.new()
      {updated, delta} = Subscriptions.add(state, bars: ["AAPL"])

      assert MapSet.member?(updated.bars, "AAPL")
      assert MapSet.member?(delta.bars, "AAPL")
    end

    test "computes delta with only new symbols" do
      state = Subscriptions.new(bars: ["AAPL"])
      {updated, delta} = Subscriptions.add(state, bars: ["AAPL", "TSLA"])

      assert MapSet.member?(updated.bars, "AAPL")
      assert MapSet.member?(updated.bars, "TSLA")
      # Delta should only contain TSLA (new), not AAPL (already subscribed)
      refute MapSet.member?(delta.bars, "AAPL")
      assert MapSet.member?(delta.bars, "TSLA")
    end

    test "returns empty delta when subscribing to already-subscribed symbols" do
      state = Subscriptions.new(bars: ["AAPL", "TSLA"])
      {_updated, delta} = Subscriptions.add(state, bars: ["AAPL", "TSLA"])

      assert Subscriptions.empty?(delta)
    end

    test "adds across multiple channels" do
      state = Subscriptions.new(bars: ["AAPL"])
      {updated, delta} = Subscriptions.add(state, bars: ["TSLA"], trades: ["*"])

      assert MapSet.member?(updated.bars, "AAPL")
      assert MapSet.member?(updated.bars, "TSLA")
      assert MapSet.member?(updated.trades, "*")
      assert MapSet.member?(delta.bars, "TSLA")
      assert MapSet.member?(delta.trades, "*")
    end

    test "handles wildcard subscription" do
      state = Subscriptions.new()
      {updated, delta} = Subscriptions.add(state, bars: ["*"])

      assert MapSet.member?(updated.bars, "*")
      assert MapSet.member?(delta.bars, "*")
    end
  end

  describe "remove/2" do
    test "removes symbols from state" do
      state = Subscriptions.new(bars: ["AAPL", "TSLA"])
      {updated, delta} = Subscriptions.remove(state, bars: ["AAPL"])

      refute MapSet.member?(updated.bars, "AAPL")
      assert MapSet.member?(updated.bars, "TSLA")
      assert MapSet.member?(delta.bars, "AAPL")
    end

    test "returns empty delta when removing non-subscribed symbols" do
      state = Subscriptions.new(bars: ["AAPL"])
      {_updated, delta} = Subscriptions.remove(state, bars: ["SPY"])

      assert Subscriptions.empty?(delta)
    end

    test "only includes actually removed symbols in delta" do
      state = Subscriptions.new(bars: ["AAPL"])
      {_updated, delta} = Subscriptions.remove(state, bars: ["AAPL", "SPY"])

      assert MapSet.member?(delta.bars, "AAPL")
      refute MapSet.member?(delta.bars, "SPY")
    end

    test "removes across multiple channels" do
      state = Subscriptions.new(bars: ["AAPL"], trades: ["*"])
      {updated, delta} = Subscriptions.remove(state, bars: ["AAPL"], trades: ["*"])

      assert MapSet.size(updated.bars) == 0
      assert MapSet.size(updated.trades) == 0
      assert MapSet.member?(delta.bars, "AAPL")
      assert MapSet.member?(delta.trades, "*")
    end

    test "handles wildcard unsubscribe" do
      state = Subscriptions.new(quotes: ["*"])
      {updated, delta} = Subscriptions.remove(state, quotes: ["*"])

      assert MapSet.size(updated.quotes) == 0
      assert MapSet.member?(delta.quotes, "*")
    end
  end

  describe "from_confirmation/1" do
    test "parses Alpaca confirmation with camelCase keys" do
      confirmation = %{
        "trades" => ["AAPL"],
        "quotes" => [],
        "bars" => ["*"],
        "dailyBars" => ["SPY"],
        "updatedBars" => [],
        "statuses" => [],
        "lulds" => [],
        "imbalances" => []
      }

      subs = Subscriptions.from_confirmation(confirmation)

      assert MapSet.member?(subs.trades, "AAPL")
      assert MapSet.size(subs.quotes) == 0
      assert MapSet.member?(subs.bars, "*")
      assert MapSet.member?(subs.daily_bars, "SPY")
    end

    test "handles partial confirmation (not all keys present)" do
      confirmation = %{"trades" => ["AAPL"], "bars" => ["TSLA"]}

      subs = Subscriptions.from_confirmation(confirmation)

      assert MapSet.member?(subs.trades, "AAPL")
      assert MapSet.member?(subs.bars, "TSLA")
      assert MapSet.size(subs.quotes) == 0
    end

    test "ignores unknown keys in confirmation" do
      confirmation = %{"trades" => ["AAPL"], "unknownChannel" => ["X"]}

      subs = Subscriptions.from_confirmation(confirmation)

      assert MapSet.member?(subs.trades, "AAPL")
    end
  end

  describe "to_subscribe_params/1" do
    test "converts to keyword list format" do
      subs = Subscriptions.new(bars: ["AAPL"], trades: ["*"])
      params = Subscriptions.to_subscribe_params(subs)

      assert is_list(params)
      assert Keyword.get(params, :bars) == ["AAPL"]
      assert Keyword.get(params, :trades) == ["*"]
    end

    test "excludes empty channels" do
      subs = Subscriptions.new(bars: ["AAPL"])
      params = Subscriptions.to_subscribe_params(subs)

      assert length(params) == 1
      assert Keyword.has_key?(params, :bars)
      refute Keyword.has_key?(params, :trades)
    end

    test "returns empty list for empty subscriptions" do
      subs = Subscriptions.new()
      params = Subscriptions.to_subscribe_params(subs)

      assert params == []
    end
  end

  describe "empty?/1" do
    test "returns true for empty subscriptions" do
      assert Subscriptions.empty?(Subscriptions.new())
    end

    test "returns false when any channel has symbols" do
      refute Subscriptions.empty?(Subscriptions.new(bars: ["AAPL"]))
    end

    test "returns false with only one symbol on any channel" do
      refute Subscriptions.empty?(Subscriptions.new(imbalances: ["SPY"]))
    end
  end
end
