defmodule AlpacaWebsocketClient.Parser do
  @moduledoc """
  JSON frame parser for Alpaca WebSocket messages.

  Decodes raw JSON strings (which are JSON arrays) into typed structs
  and tagged tuples. This module is a pure function with no side effects.

  ## Message Types

  Data messages are converted to typed structs from `AlpacaWebsocketClient.Types`.
  Control messages are returned as tagged tuples:

    * `{:connected}` — welcome message
    * `{:authenticated}` — successful authentication
    * `{:subscription, map}` — subscription confirmation
    * `{:error, code, message}` — error from Alpaca
    * `{:unknown, map}` — unrecognized message type
  """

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

  @doc """
  Parses a raw JSON frame string into a list of typed structs and tagged tuples.

  The input is expected to be a JSON array where each element has a "T" field
  indicating the message type.

  ## Examples

      iex> AlpacaWebsocketClient.Parser.parse_frame(~s([{"T":"success","msg":"connected"}]))
      [{:connected}]

  """
  @spec parse_frame(String.t()) :: [struct() | tuple()]
  def parse_frame(json) when is_binary(json) do
    json
    |> Jason.decode!()
    |> Enum.map(&parse_message/1)
  end

  defp parse_message(%{"T" => "success", "msg" => "connected"}), do: {:connected}
  defp parse_message(%{"T" => "success", "msg" => "authenticated"}), do: {:authenticated}

  defp parse_message(%{"T" => "subscription"} = msg) do
    subs = Map.delete(msg, "T")
    {:subscription, subs}
  end

  defp parse_message(%{"T" => "error", "code" => code, "msg" => message}) do
    {:error, code, message}
  end

  defp parse_message(%{"T" => "b"} = msg), do: parse_bar(msg, Bar)
  defp parse_message(%{"T" => "d"} = msg), do: parse_bar(msg, DailyBar)
  defp parse_message(%{"T" => "u"} = msg), do: parse_bar(msg, UpdatedBar)
  defp parse_message(%{"T" => "t"} = msg), do: parse_trade(msg)
  defp parse_message(%{"T" => "q"} = msg), do: parse_quote(msg)
  defp parse_message(%{"T" => "s"} = msg), do: parse_status(msg)
  defp parse_message(%{"T" => "l"} = msg), do: parse_luld(msg)
  defp parse_message(%{"T" => "c"} = msg), do: parse_correction(msg)
  defp parse_message(%{"T" => "x"} = msg), do: parse_cancel_error(msg)
  defp parse_message(%{"T" => "i"} = msg), do: parse_imbalance(msg)
  defp parse_message(msg), do: {:unknown, msg}

  defp parse_bar(msg, struct_mod) do
    struct!(struct_mod,
      symbol: msg["S"],
      open: to_float(msg["o"]),
      high: to_float(msg["h"]),
      low: to_float(msg["l"]),
      close: to_float(msg["c"]),
      volume: msg["v"],
      trade_count: msg["n"],
      vwap: to_float(msg["vw"]),
      timestamp: parse_timestamp(msg["t"])
    )
  end

  defp parse_trade(msg) do
    %Trade{
      symbol: msg["S"],
      trade_id: msg["i"],
      exchange: msg["x"],
      price: to_float(msg["p"]),
      size: msg["s"],
      conditions: msg["c"] || [],
      timestamp: parse_timestamp(msg["t"]),
      tape: msg["z"]
    }
  end

  defp parse_quote(msg) do
    %Quote{
      symbol: msg["S"],
      ask_exchange: msg["ax"],
      ask_price: to_float(msg["ap"]),
      ask_size: msg["as"],
      bid_exchange: msg["bx"],
      bid_price: to_float(msg["bp"]),
      bid_size: msg["bs"],
      conditions: msg["c"] || [],
      timestamp: parse_timestamp(msg["t"]),
      tape: msg["z"]
    }
  end

  defp parse_status(msg) do
    %Status{
      symbol: msg["S"],
      status_code: msg["sc"],
      status_message: msg["sm"],
      reason_code: msg["rc"],
      reason_message: msg["rm"],
      timestamp: parse_timestamp(msg["t"]),
      tape: msg["z"]
    }
  end

  defp parse_luld(msg) do
    %LULD{
      symbol: msg["S"],
      limit_up: to_float(msg["u"]),
      limit_down: to_float(msg["d"]),
      indicator: msg["i"],
      timestamp: parse_timestamp(msg["t"]),
      tape: msg["z"]
    }
  end

  defp parse_correction(msg) do
    %Correction{
      symbol: msg["S"],
      exchange: msg["x"],
      original_id: msg["oi"],
      original_price: to_float(msg["op"]),
      original_size: msg["os"],
      original_conditions: msg["oc"] || [],
      corrected_id: msg["ci"],
      corrected_price: to_float(msg["cp"]),
      corrected_size: msg["cs"],
      corrected_conditions: msg["cc"] || [],
      timestamp: parse_timestamp(msg["t"]),
      tape: msg["z"]
    }
  end

  defp parse_cancel_error(msg) do
    %CancelError{
      symbol: msg["S"],
      trade_id: msg["i"],
      exchange: msg["x"],
      price: to_float(msg["p"]),
      size: msg["s"],
      action: msg["a"],
      timestamp: parse_timestamp(msg["t"]),
      tape: msg["z"]
    }
  end

  defp parse_imbalance(msg) do
    %Imbalance{
      symbol: msg["S"],
      price: to_float(msg["p"]),
      tape: msg["z"],
      timestamp: parse_timestamp(msg["t"])
    }
  end

  defp parse_timestamp(nil), do: nil

  defp parse_timestamp(ts) when is_binary(ts) do
    case DateTime.from_iso8601(ts) do
      {:ok, datetime, _offset} -> datetime
      {:error, _} -> ts
    end
  end

  defp to_float(nil), do: nil
  defp to_float(val) when is_float(val), do: val
  defp to_float(val) when is_integer(val), do: val / 1
end
