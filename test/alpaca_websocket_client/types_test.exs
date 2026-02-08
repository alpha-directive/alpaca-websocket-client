defmodule AlpacaWebsocketClient.TypesTest do
  use ExUnit.Case, async: true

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

  @moduletag :phase1

  describe "Bar" do
    test "creates struct with all required fields" do
      bar = %Bar{
        symbol: "AAPL",
        open: 150.0,
        high: 155.0,
        low: 149.0,
        close: 154.0,
        volume: 1_000_000,
        trade_count: 5000,
        vwap: 152.5,
        timestamp: ~U[2024-01-15 14:30:00Z]
      }

      assert bar.symbol == "AAPL"
      assert bar.open == 150.0
      assert bar.volume == 1_000_000
      assert bar.timestamp == ~U[2024-01-15 14:30:00Z]
    end

    test "raises on missing required fields" do
      assert_raise ArgumentError, fn ->
        struct!(Bar, symbol: "AAPL")
      end
    end
  end

  describe "Trade" do
    test "creates struct with all required fields" do
      trade = %Trade{
        symbol: "TSLA",
        trade_id: 12345,
        exchange: "V",
        price: 250.50,
        size: 100,
        conditions: ["@", "T"],
        timestamp: ~U[2024-01-15 14:30:00.123456Z],
        tape: "C"
      }

      assert trade.symbol == "TSLA"
      assert trade.trade_id == 12345
      assert trade.conditions == ["@", "T"]
      assert trade.tape == "C"
    end
  end

  describe "Quote" do
    test "creates struct with all required fields" do
      quote_msg = %Quote{
        symbol: "NVDA",
        ask_exchange: "Q",
        ask_price: 500.25,
        ask_size: 200,
        bid_exchange: "P",
        bid_price: 500.10,
        bid_size: 150,
        conditions: ["R"],
        timestamp: ~U[2024-01-15 14:30:00Z],
        tape: "C"
      }

      assert quote_msg.ask_price == 500.25
      assert quote_msg.bid_price == 500.10
      assert quote_msg.bid_size == 150
    end
  end

  describe "DailyBar" do
    test "creates struct with same fields as Bar" do
      daily = %DailyBar{
        symbol: "SPY",
        open: 450.0,
        high: 455.0,
        low: 448.0,
        close: 453.0,
        volume: 50_000_000,
        trade_count: 250_000,
        vwap: 451.5,
        timestamp: ~U[2024-01-15 20:00:00Z]
      }

      assert daily.symbol == "SPY"
      assert daily.close == 453.0
    end
  end

  describe "UpdatedBar" do
    test "creates struct with same fields as Bar" do
      updated = %UpdatedBar{
        symbol: "MSFT",
        open: 380.0,
        high: 385.0,
        low: 378.0,
        close: 383.0,
        volume: 2_000_000,
        trade_count: 10_000,
        vwap: 381.5,
        timestamp: ~U[2024-01-15 14:31:00Z]
      }

      assert updated.symbol == "MSFT"
      assert updated.vwap == 381.5
    end
  end

  describe "Status" do
    test "creates struct with all required fields" do
      status = %Status{
        symbol: "AAPL",
        status_code: "H",
        status_message: "Trading Halt",
        reason_code: "T1",
        reason_message: "Halt - News Pending",
        timestamp: ~U[2024-01-15 14:30:00Z],
        tape: "C"
      }

      assert status.status_code == "H"
      assert status.reason_message == "Halt - News Pending"
    end
  end

  describe "LULD" do
    test "creates struct with all required fields" do
      luld = %LULD{
        symbol: "AAPL",
        limit_up: 155.50,
        limit_down: 144.50,
        indicator: "B",
        timestamp: ~U[2024-01-15 14:30:00Z],
        tape: "C"
      }

      assert luld.limit_up == 155.50
      assert luld.limit_down == 144.50
      assert luld.indicator == "B"
    end
  end

  describe "Correction" do
    test "creates struct with all required fields" do
      correction = %Correction{
        symbol: "AAPL",
        exchange: "V",
        original_id: 100,
        original_price: 150.0,
        original_size: 100,
        original_conditions: ["@"],
        corrected_id: 101,
        corrected_price: 150.50,
        corrected_size: 100,
        corrected_conditions: ["@"],
        timestamp: ~U[2024-01-15 14:30:00Z],
        tape: "C"
      }

      assert correction.original_price == 150.0
      assert correction.corrected_price == 150.50
    end
  end

  describe "CancelError" do
    test "creates struct with all required fields" do
      cancel = %CancelError{
        symbol: "AAPL",
        trade_id: 12345,
        exchange: "V",
        price: 150.0,
        size: 100,
        action: "C",
        timestamp: ~U[2024-01-15 14:30:00Z],
        tape: "C"
      }

      assert cancel.action == "C"
      assert cancel.trade_id == 12345
    end
  end

  describe "Imbalance" do
    test "creates struct with all required fields" do
      imbalance = %Imbalance{
        symbol: "AAPL",
        price: 150.25,
        tape: "C",
        timestamp: ~U[2024-01-15 14:30:00Z]
      }

      assert imbalance.price == 150.25
      assert imbalance.tape == "C"
    end
  end
end
