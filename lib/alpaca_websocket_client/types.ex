defmodule AlpacaWebsocketClient.Types do
  @moduledoc """
  Typed structs for all Alpaca WebSocket message types.

  Each struct corresponds to a message type received from the Alpaca
  real-time stock data WebSocket stream. The message type is identified
  by the "T" field in the JSON payload.
  """

  defmodule Bar do
    @moduledoc """
    Minute bar aggregate (T: "b").

    Contains OHLCV data for a one-minute period.
    """

    @enforce_keys [:symbol, :open, :high, :low, :close, :volume, :trade_count, :vwap, :timestamp]
    defstruct [:symbol, :open, :high, :low, :close, :volume, :trade_count, :vwap, :timestamp]

    @type t :: %__MODULE__{
            symbol: String.t(),
            open: float(),
            high: float(),
            low: float(),
            close: float(),
            volume: non_neg_integer(),
            trade_count: non_neg_integer(),
            vwap: float(),
            timestamp: DateTime.t()
          }
  end

  defmodule Trade do
    @moduledoc """
    Individual trade (T: "t").

    Represents a single executed trade.
    """

    @enforce_keys [:symbol, :trade_id, :exchange, :price, :size, :conditions, :timestamp, :tape]
    defstruct [:symbol, :trade_id, :exchange, :price, :size, :conditions, :timestamp, :tape]

    @type t :: %__MODULE__{
            symbol: String.t(),
            trade_id: integer(),
            exchange: String.t(),
            price: float(),
            size: non_neg_integer(),
            conditions: [String.t()],
            timestamp: DateTime.t(),
            tape: String.t()
          }
  end

  defmodule Quote do
    @moduledoc """
    Best bid/ask quote (T: "q").

    Represents the current best bid and ask prices.
    """

    @enforce_keys [
      :symbol,
      :ask_exchange,
      :ask_price,
      :ask_size,
      :bid_exchange,
      :bid_price,
      :bid_size,
      :conditions,
      :timestamp,
      :tape
    ]
    defstruct [
      :symbol,
      :ask_exchange,
      :ask_price,
      :ask_size,
      :bid_exchange,
      :bid_price,
      :bid_size,
      :conditions,
      :timestamp,
      :tape
    ]

    @type t :: %__MODULE__{
            symbol: String.t(),
            ask_exchange: String.t(),
            ask_price: float(),
            ask_size: non_neg_integer(),
            bid_exchange: String.t(),
            bid_price: float(),
            bid_size: non_neg_integer(),
            conditions: [String.t()],
            timestamp: DateTime.t(),
            tape: String.t()
          }
  end

  defmodule DailyBar do
    @moduledoc """
    Daily bar aggregate (T: "d").

    Contains OHLCV data for the trading day.
    """

    @enforce_keys [:symbol, :open, :high, :low, :close, :volume, :trade_count, :vwap, :timestamp]
    defstruct [:symbol, :open, :high, :low, :close, :volume, :trade_count, :vwap, :timestamp]

    @type t :: %__MODULE__{
            symbol: String.t(),
            open: float(),
            high: float(),
            low: float(),
            close: float(),
            volume: non_neg_integer(),
            trade_count: non_neg_integer(),
            vwap: float(),
            timestamp: DateTime.t()
          }
  end

  defmodule UpdatedBar do
    @moduledoc """
    Updated bar with late trade corrections (T: "u").

    Same fields as Bar, sent when a previously reported bar is corrected.
    """

    @enforce_keys [:symbol, :open, :high, :low, :close, :volume, :trade_count, :vwap, :timestamp]
    defstruct [:symbol, :open, :high, :low, :close, :volume, :trade_count, :vwap, :timestamp]

    @type t :: %__MODULE__{
            symbol: String.t(),
            open: float(),
            high: float(),
            low: float(),
            close: float(),
            volume: non_neg_integer(),
            trade_count: non_neg_integer(),
            vwap: float(),
            timestamp: DateTime.t()
          }
  end

  defmodule Status do
    @moduledoc """
    Trading status message (T: "s").

    Indicates trading halts, resumes, and other status changes.
    """

    @enforce_keys [
      :symbol,
      :status_code,
      :status_message,
      :reason_code,
      :reason_message,
      :timestamp,
      :tape
    ]
    defstruct [
      :symbol,
      :status_code,
      :status_message,
      :reason_code,
      :reason_message,
      :timestamp,
      :tape
    ]

    @type t :: %__MODULE__{
            symbol: String.t(),
            status_code: String.t(),
            status_message: String.t(),
            reason_code: String.t(),
            reason_message: String.t(),
            timestamp: DateTime.t(),
            tape: String.t()
          }
  end

  defmodule LULD do
    @moduledoc """
    Limit Up/Limit Down band (T: "l").

    Contains the current LULD price bands for a symbol.
    """

    @enforce_keys [:symbol, :limit_up, :limit_down, :indicator, :timestamp, :tape]
    defstruct [:symbol, :limit_up, :limit_down, :indicator, :timestamp, :tape]

    @type t :: %__MODULE__{
            symbol: String.t(),
            limit_up: float(),
            limit_down: float(),
            indicator: String.t(),
            timestamp: DateTime.t(),
            tape: String.t()
          }
  end

  defmodule Correction do
    @moduledoc """
    Trade correction (T: "c").

    Sent when a previously reported trade is corrected.
    """

    @enforce_keys [
      :symbol,
      :exchange,
      :original_id,
      :original_price,
      :original_size,
      :original_conditions,
      :corrected_id,
      :corrected_price,
      :corrected_size,
      :corrected_conditions,
      :timestamp,
      :tape
    ]
    defstruct [
      :symbol,
      :exchange,
      :original_id,
      :original_price,
      :original_size,
      :original_conditions,
      :corrected_id,
      :corrected_price,
      :corrected_size,
      :corrected_conditions,
      :timestamp,
      :tape
    ]

    @type t :: %__MODULE__{
            symbol: String.t(),
            exchange: String.t(),
            original_id: integer(),
            original_price: float(),
            original_size: non_neg_integer(),
            original_conditions: [String.t()],
            corrected_id: integer(),
            corrected_price: float(),
            corrected_size: non_neg_integer(),
            corrected_conditions: [String.t()],
            timestamp: DateTime.t(),
            tape: String.t()
          }
  end

  defmodule CancelError do
    @moduledoc """
    Trade cancel/error (T: "x").

    Sent when a previously reported trade is cancelled.
    """

    @enforce_keys [:symbol, :trade_id, :exchange, :price, :size, :action, :timestamp, :tape]
    defstruct [:symbol, :trade_id, :exchange, :price, :size, :action, :timestamp, :tape]

    @type t :: %__MODULE__{
            symbol: String.t(),
            trade_id: integer(),
            exchange: String.t(),
            price: float(),
            size: non_neg_integer(),
            action: String.t(),
            timestamp: DateTime.t(),
            tape: String.t()
          }
  end

  defmodule Imbalance do
    @moduledoc """
    Order imbalance (T: "i").

    Indicates order imbalances at the open or close.
    """

    @enforce_keys [:symbol, :price, :tape, :timestamp]
    defstruct [:symbol, :price, :tape, :timestamp]

    @type t :: %__MODULE__{
            symbol: String.t(),
            price: float(),
            tape: String.t(),
            timestamp: DateTime.t()
          }
  end
end
