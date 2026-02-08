defmodule AlpacaWebsocketClient.MessagesTest do
  use ExUnit.Case, async: true

  alias AlpacaWebsocketClient.Messages

  @moduletag :phase1

  describe "auth/2" do
    test "returns valid JSON auth message" do
      json = Messages.auth("APCA-KEY-123", "secret-456")
      decoded = Jason.decode!(json)

      assert decoded["action"] == "auth"
      assert decoded["key"] == "APCA-KEY-123"
      assert decoded["secret"] == "secret-456"
    end

    test "encodes special characters in credentials" do
      json = Messages.auth("key+with/special=chars", "secret&more")
      decoded = Jason.decode!(json)

      assert decoded["key"] == "key+with/special=chars"
      assert decoded["secret"] == "secret&more"
    end
  end

  describe "subscribe/1" do
    test "returns valid JSON subscribe message with single channel" do
      json = Messages.subscribe(bars: ["AAPL"])
      decoded = Jason.decode!(json)

      assert decoded["action"] == "subscribe"
      assert decoded["bars"] == ["AAPL"]
    end

    test "returns valid JSON subscribe message with multiple channels" do
      json = Messages.subscribe(bars: ["AAPL", "TSLA"], trades: ["*"], quotes: ["NVDA"])
      decoded = Jason.decode!(json)

      assert decoded["action"] == "subscribe"
      assert decoded["bars"] == ["AAPL", "TSLA"]
      assert decoded["trades"] == ["*"]
      assert decoded["quotes"] == ["NVDA"]
    end

    test "converts snake_case keys to camelCase" do
      json = Messages.subscribe(daily_bars: ["AAPL"], updated_bars: ["TSLA"])
      decoded = Jason.decode!(json)

      assert decoded["action"] == "subscribe"
      assert decoded["dailyBars"] == ["AAPL"]
      assert decoded["updatedBars"] == ["TSLA"]
    end

    test "supports all channel keys" do
      json =
        Messages.subscribe(
          trades: ["A"],
          quotes: ["B"],
          bars: ["C"],
          daily_bars: ["D"],
          updated_bars: ["E"],
          statuses: ["F"],
          lulds: ["G"],
          imbalances: ["H"]
        )

      decoded = Jason.decode!(json)

      assert decoded["trades"] == ["A"]
      assert decoded["quotes"] == ["B"]
      assert decoded["bars"] == ["C"]
      assert decoded["dailyBars"] == ["D"]
      assert decoded["updatedBars"] == ["E"]
      assert decoded["statuses"] == ["F"]
      assert decoded["lulds"] == ["G"]
      assert decoded["imbalances"] == ["H"]
    end

    test "ignores unknown keys" do
      json = Messages.subscribe(bars: ["AAPL"], unknown_channel: ["X"])
      decoded = Jason.decode!(json)

      assert decoded["bars"] == ["AAPL"]
      refute Map.has_key?(decoded, "unknown_channel")
      refute Map.has_key?(decoded, "unknownChannel")
    end

    test "handles empty subscription list" do
      json = Messages.subscribe([])
      decoded = Jason.decode!(json)

      assert decoded["action"] == "subscribe"
      assert map_size(decoded) == 1
    end
  end

  describe "unsubscribe/1" do
    test "returns valid JSON unsubscribe message" do
      json = Messages.unsubscribe(quotes: ["*"])
      decoded = Jason.decode!(json)

      assert decoded["action"] == "unsubscribe"
      assert decoded["quotes"] == ["*"]
    end

    test "converts snake_case keys to camelCase" do
      json = Messages.unsubscribe(daily_bars: ["AAPL"])
      decoded = Jason.decode!(json)

      assert decoded["action"] == "unsubscribe"
      assert decoded["dailyBars"] == ["AAPL"]
    end

    test "supports multiple channels" do
      json = Messages.unsubscribe(bars: ["AAPL"], trades: ["TSLA"])
      decoded = Jason.decode!(json)

      assert decoded["action"] == "unsubscribe"
      assert decoded["bars"] == ["AAPL"]
      assert decoded["trades"] == ["TSLA"]
    end
  end
end
