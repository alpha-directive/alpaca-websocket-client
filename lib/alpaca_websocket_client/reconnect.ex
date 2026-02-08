defmodule AlpacaWebsocketClient.Reconnect do
  @moduledoc """
  Pure functional module for exponential backoff strategy.

  Manages reconnection state including attempt counting, delay calculation
  with exponential backoff and optional jitter, and max attempts tracking.
  """

  @enforce_keys [:attempt, :initial_delay, :max_delay, :max_attempts, :jitter]
  defstruct [:attempt, :initial_delay, :max_delay, :max_attempts, :jitter]

  @type t :: %__MODULE__{
          attempt: non_neg_integer(),
          initial_delay: pos_integer(),
          max_delay: pos_integer(),
          max_attempts: :infinity | pos_integer(),
          jitter: boolean()
        }

  @doc """
  Creates a new reconnect state from options.

  ## Options

    * `:initial_delay` — base delay in ms (default: 500)
    * `:max_delay` — maximum delay in ms (default: 30_000)
    * `:max_attempts` — max reconnect attempts, `:infinity` or integer (default: `:infinity`)
    * `:jitter` — add ±20% randomness to delay (default: `true`)

  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      attempt: 0,
      initial_delay: Keyword.get(opts, :initial_delay, 500),
      max_delay: Keyword.get(opts, :max_delay, 30_000),
      max_attempts: Keyword.get(opts, :max_attempts, :infinity),
      jitter: Keyword.get(opts, :jitter, true)
    }
  end

  @doc """
  Computes the next reconnect delay and increments the attempt counter.

  Returns `{:reconnect, delay_ms, updated_state}` or `{:stop, :max_attempts_reached}`.

  Uses exponential backoff: `min(initial_delay * 2^attempt, max_delay)` with
  optional ±20% jitter.
  """
  @spec next_delay(t()) :: {:reconnect, pos_integer(), t()} | {:stop, :max_attempts_reached}
  def next_delay(%__MODULE__{} = state) do
    if exhausted?(state) do
      {:stop, :max_attempts_reached}
    else
      base_delay = min(state.initial_delay * Integer.pow(2, state.attempt), state.max_delay)
      delay = if state.jitter, do: apply_jitter(base_delay), else: base_delay
      new_state = %{state | attempt: state.attempt + 1}
      {:reconnect, delay, new_state}
    end
  end

  @doc """
  Resets the attempt counter to 0. Called on successful reconnection.
  """
  @spec reset(t()) :: t()
  def reset(%__MODULE__{} = state) do
    %{state | attempt: 0}
  end

  @doc """
  Returns true if the maximum number of attempts has been reached.
  """
  @spec exhausted?(t()) :: boolean()
  def exhausted?(%__MODULE__{max_attempts: :infinity}), do: false
  def exhausted?(%__MODULE__{attempt: attempt, max_attempts: max}), do: attempt >= max

  # Applies ±20% jitter to a delay value
  defp apply_jitter(delay) do
    jitter_range = trunc(delay * 0.2)

    if jitter_range > 0 do
      offset = :rand.uniform(jitter_range * 2 + 1) - jitter_range - 1
      max(1, delay + offset)
    else
      delay
    end
  end
end
