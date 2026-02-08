defmodule AlpacaWebsocketClient.ParserTest do
  use ExUnit.Case, async: true

  alias AlpacaWebsocketClient.Parser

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

  # -- Control messages --

  describe "parse_frame/1 control messages" do
    test "parses connected message" do
      json = ~s([{"T":"success","msg":"connected"}])
      assert [{:connected}] = Parser.parse_frame(json)
    end

    test "parses authenticated message" do
      json = ~s([{"T":"success","msg":"authenticated"}])
      assert [{:authenticated}] = Parser.parse_frame(json)
    end

    test "parses subscription confirmation" do
      json = ~s([{"T":"subscription","trades":["AAPL"],"quotes":[],"bars":["*"]}])
      assert [{:subscription, subs}] = Parser.parse_frame(json)
      assert subs["trades"] == ["AAPL"]
      assert subs["quotes"] == []
      assert subs["bars"] == ["*"]
      refute Map.has_key?(subs, "T")
    end

    test "parses error message" do
      json = ~s([{"T":"error","code":402,"msg":"auth failed"}])
      assert [{:error, 402, "auth failed"}] = Parser.parse_frame(json)
    end

    test "parses error with auth timeout" do
      json = ~s([{"T":"error","code":406,"msg":"auth timeout"}])
      assert [{:error, 406, "auth timeout"}] = Parser.parse_frame(json)
    end
  end

  # -- Data messages --

  describe "parse_frame/1 bar (T: b)" do
    test "parses bar message with correct types" do
      json =
        ~s([{"T":"b","S":"AAPL","o":150.12,"h":155.0,"l":149.5,"c":154.75,"v":1000000,"n":5000,"vw":152.34,"t":"2024-01-15T14:30:00Z"}])

      assert [%Bar{} = bar] = Parser.parse_frame(json)
      assert bar.symbol == "AAPL"
      assert bar.open == 150.12
      assert bar.high == 155.0
      assert bar.low == 149.5
      assert bar.close == 154.75
      assert bar.volume == 1_000_000
      assert bar.trade_count == 5000
      assert bar.vwap == 152.34
      assert %DateTime{} = bar.timestamp
      assert bar.timestamp == ~U[2024-01-15 14:30:00Z]
    end
  end

  describe "parse_frame/1 trade (T: t)" do
    test "parses trade message" do
      json =
        ~s([{"T":"t","S":"TSLA","i":12345,"x":"V","p":250.50,"s":100,"c":["@","T"],"t":"2024-01-15T14:30:00.123456Z","z":"C"}])

      assert [%Trade{} = trade] = Parser.parse_frame(json)
      assert trade.symbol == "TSLA"
      assert trade.trade_id == 12345
      assert trade.exchange == "V"
      assert trade.price == 250.50
      assert trade.size == 100
      assert trade.conditions == ["@", "T"]
      assert %DateTime{} = trade.timestamp
      assert trade.tape == "C"
    end

    test "parses trade with no conditions" do
      json =
        ~s([{"T":"t","S":"AAPL","i":1,"x":"V","p":150.0,"s":50,"t":"2024-01-15T14:30:00Z","z":"C"}])

      assert [%Trade{} = trade] = Parser.parse_frame(json)
      assert trade.conditions == []
    end
  end

  describe "parse_frame/1 quote (T: q)" do
    test "parses quote message" do
      json =
        ~s([{"T":"q","S":"NVDA","ax":"Q","ap":500.25,"as":200,"bx":"P","bp":500.10,"bs":150,"c":["R"],"t":"2024-01-15T14:30:00Z","z":"C"}])

      assert [%Quote{} = q] = Parser.parse_frame(json)
      assert q.symbol == "NVDA"
      assert q.ask_exchange == "Q"
      assert q.ask_price == 500.25
      assert q.ask_size == 200
      assert q.bid_exchange == "P"
      assert q.bid_price == 500.10
      assert q.bid_size == 150
      assert q.conditions == ["R"]
      assert q.tape == "C"
    end
  end

  describe "parse_frame/1 daily bar (T: d)" do
    test "parses daily bar message" do
      json =
        ~s([{"T":"d","S":"SPY","o":450.0,"h":455.0,"l":448.0,"c":453.0,"v":50000000,"n":250000,"vw":451.5,"t":"2024-01-15T20:00:00Z"}])

      assert [%DailyBar{} = bar] = Parser.parse_frame(json)
      assert bar.symbol == "SPY"
      assert bar.close == 453.0
      assert bar.volume == 50_000_000
    end
  end

  describe "parse_frame/1 updated bar (T: u)" do
    test "parses updated bar message" do
      json =
        ~s([{"T":"u","S":"MSFT","o":380.0,"h":385.0,"l":378.0,"c":383.0,"v":2000000,"n":10000,"vw":381.5,"t":"2024-01-15T14:31:00Z"}])

      assert [%UpdatedBar{} = bar] = Parser.parse_frame(json)
      assert bar.symbol == "MSFT"
      assert bar.vwap == 381.5
    end
  end

  describe "parse_frame/1 status (T: s)" do
    test "parses status message" do
      json =
        ~s([{"T":"s","S":"AAPL","sc":"H","sm":"Trading Halt","rc":"T1","rm":"Halt - News Pending","t":"2024-01-15T14:30:00Z","z":"C"}])

      assert [%Status{} = status] = Parser.parse_frame(json)
      assert status.symbol == "AAPL"
      assert status.status_code == "H"
      assert status.status_message == "Trading Halt"
      assert status.reason_code == "T1"
      assert status.reason_message == "Halt - News Pending"
      assert status.tape == "C"
    end
  end

  describe "parse_frame/1 LULD (T: l)" do
    test "parses LULD message" do
      json =
        ~s([{"T":"l","S":"AAPL","u":155.50,"d":144.50,"i":"B","t":"2024-01-15T14:30:00Z","z":"C"}])

      assert [%LULD{} = luld] = Parser.parse_frame(json)
      assert luld.symbol == "AAPL"
      assert luld.limit_up == 155.50
      assert luld.limit_down == 144.50
      assert luld.indicator == "B"
      assert luld.tape == "C"
    end
  end

  describe "parse_frame/1 correction (T: c)" do
    test "parses correction message" do
      json =
        ~s([{"T":"c","S":"AAPL","x":"V","oi":100,"op":150.0,"os":100,"oc":["@"],"ci":101,"cp":150.50,"cs":100,"cc":["@"],"t":"2024-01-15T14:30:00Z","z":"C"}])

      assert [%Correction{} = correction] = Parser.parse_frame(json)
      assert correction.symbol == "AAPL"
      assert correction.exchange == "V"
      assert correction.original_id == 100
      assert correction.original_price == 150.0
      assert correction.original_size == 100
      assert correction.original_conditions == ["@"]
      assert correction.corrected_id == 101
      assert correction.corrected_price == 150.50
      assert correction.corrected_size == 100
      assert correction.corrected_conditions == ["@"]
    end
  end

  describe "parse_frame/1 cancel error (T: x)" do
    test "parses cancel error message" do
      json =
        ~s([{"T":"x","S":"AAPL","i":12345,"x":"V","p":150.0,"s":100,"a":"C","t":"2024-01-15T14:30:00Z","z":"C"}])

      assert [%CancelError{} = cancel] = Parser.parse_frame(json)
      assert cancel.symbol == "AAPL"
      assert cancel.trade_id == 12345
      assert cancel.exchange == "V"
      assert cancel.price == 150.0
      assert cancel.size == 100
      assert cancel.action == "C"
    end
  end

  describe "parse_frame/1 imbalance (T: i)" do
    test "parses imbalance message" do
      json = ~s([{"T":"i","S":"AAPL","p":150.25,"z":"C","t":"2024-01-15T14:30:00Z"}])
      assert [%Imbalance{} = imbalance] = Parser.parse_frame(json)
      assert imbalance.symbol == "AAPL"
      assert imbalance.price == 150.25
      assert imbalance.tape == "C"
    end
  end

  # -- Timestamp parsing --

  describe "timestamp parsing" do
    test "parses ISO 8601 timestamps to DateTime" do
      json =
        ~s([{"T":"b","S":"AAPL","o":150.0,"h":155.0,"l":149.0,"c":154.0,"v":1000,"n":50,"vw":152.0,"t":"2024-01-15T14:30:00Z"}])

      assert [%Bar{timestamp: ts}] = Parser.parse_frame(json)
      assert %DateTime{} = ts
      assert ts.year == 2024
      assert ts.month == 1
      assert ts.day == 15
      assert ts.hour == 14
      assert ts.minute == 30
    end

    test "parses timestamps with microseconds" do
      json =
        ~s([{"T":"t","S":"AAPL","i":1,"x":"V","p":150.0,"s":50,"c":[],"t":"2024-01-15T14:30:00.123456Z","z":"C"}])

      assert [%Trade{timestamp: ts}] = Parser.parse_frame(json)
      assert %DateTime{} = ts
      assert ts.microsecond == {123_456, 6}
    end

    test "parses timestamps with timezone offset" do
      json =
        ~s([{"T":"b","S":"AAPL","o":150.0,"h":155.0,"l":149.0,"c":154.0,"v":1000,"n":50,"vw":152.0,"t":"2024-01-15T14:30:00+00:00"}])

      assert [%Bar{timestamp: ts}] = Parser.parse_frame(json)
      assert %DateTime{} = ts
    end
  end

  # -- Edge cases --

  describe "edge cases" do
    test "handles empty array" do
      assert [] = Parser.parse_frame("[]")
    end

    test "handles multiple messages in one frame" do
      json = ~s([{"T":"success","msg":"connected"},{"T":"success","msg":"authenticated"}])
      assert [{:connected}, {:authenticated}] = Parser.parse_frame(json)
    end

    test "handles mixed data and control messages in one frame" do
      json =
        ~s([{"T":"t","S":"AAPL","i":1,"x":"V","p":150.0,"s":50,"c":[],"t":"2024-01-15T14:30:00Z","z":"C"},{"T":"b","S":"TSLA","o":250.0,"h":255.0,"l":248.0,"c":253.0,"v":500000,"n":2500,"vw":251.0,"t":"2024-01-15T14:30:00Z"}])

      result = Parser.parse_frame(json)
      assert length(result) == 2
      assert [%Trade{symbol: "AAPL"}, %Bar{symbol: "TSLA"}] = result
    end

    test "returns unknown tuple for unrecognized message type" do
      json = ~s([{"T":"z","foo":"bar"}])
      assert [{:unknown, %{"T" => "z", "foo" => "bar"}}] = Parser.parse_frame(json)
    end

    test "returns unknown tuple for message without T field" do
      json = ~s([{"foo":"bar"}])
      assert [{:unknown, %{"foo" => "bar"}}] = Parser.parse_frame(json)
    end

    test "handles integer prices (converted to float)" do
      json =
        ~s([{"T":"b","S":"AAPL","o":150,"h":155,"l":149,"c":154,"v":1000,"n":50,"vw":152,"t":"2024-01-15T14:30:00Z"}])

      assert [%Bar{} = bar] = Parser.parse_frame(json)
      assert is_float(bar.open)
      assert bar.open == 150.0
    end
  end
end
