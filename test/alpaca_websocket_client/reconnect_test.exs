defmodule AlpacaWebsocketClient.ReconnectTest do
  use ExUnit.Case, async: true

  alias AlpacaWebsocketClient.Reconnect

  @moduletag :phase4

  describe "new/0" do
    test "creates state with defaults" do
      state = Reconnect.new()
      assert state.attempt == 0
      assert state.initial_delay == 500
      assert state.max_delay == 30_000
      assert state.max_attempts == :infinity
      assert state.jitter == true
    end
  end

  describe "new/1" do
    test "accepts custom options" do
      state =
        Reconnect.new(initial_delay: 1000, max_delay: 60_000, max_attempts: 5, jitter: false)

      assert state.initial_delay == 1000
      assert state.max_delay == 60_000
      assert state.max_attempts == 5
      assert state.jitter == false
    end
  end

  describe "next_delay/1 - exponential growth" do
    test "first delay equals initial_delay (no jitter)" do
      state = Reconnect.new(initial_delay: 500, jitter: false)
      {:reconnect, delay, new_state} = Reconnect.next_delay(state)
      assert delay == 500
      assert new_state.attempt == 1
    end

    test "delay doubles each attempt (no jitter)" do
      state = Reconnect.new(initial_delay: 500, jitter: false)

      {:reconnect, delay_0, state} = Reconnect.next_delay(state)
      assert delay_0 == 500

      {:reconnect, delay_1, state} = Reconnect.next_delay(state)
      assert delay_1 == 1000

      {:reconnect, delay_2, state} = Reconnect.next_delay(state)
      assert delay_2 == 2000

      {:reconnect, delay_3, _state} = Reconnect.next_delay(state)
      assert delay_3 == 4000
    end

    test "delay is capped at max_delay (no jitter)" do
      state = Reconnect.new(initial_delay: 500, max_delay: 2000, jitter: false)

      {:reconnect, 500, state} = Reconnect.next_delay(state)
      {:reconnect, 1000, state} = Reconnect.next_delay(state)
      {:reconnect, 2000, state} = Reconnect.next_delay(state)
      {:reconnect, delay, _state} = Reconnect.next_delay(state)
      assert delay == 2000
    end
  end

  describe "next_delay/1 - jitter" do
    test "delay with jitter is within ±20% of base delay" do
      # Run multiple times to verify jitter bounds
      for _ <- 1..50 do
        state = Reconnect.new(initial_delay: 1000, jitter: true)
        {:reconnect, delay, _new_state} = Reconnect.next_delay(state)
        assert delay >= 800
        assert delay <= 1200
      end
    end

    test "jitter produces varying delays" do
      state = Reconnect.new(initial_delay: 1000, jitter: true)

      delays =
        for _ <- 1..20 do
          {:reconnect, delay, _} = Reconnect.next_delay(state)
          delay
        end

      # With 20 samples at ±20% jitter, we should see at least 2 unique values
      unique_delays = Enum.uniq(delays)
      assert length(unique_delays) > 1
    end
  end

  describe "next_delay/1 - max attempts exhaustion" do
    test "returns :stop when max_attempts reached" do
      state = Reconnect.new(max_attempts: 2, jitter: false)

      {:reconnect, _delay, state} = Reconnect.next_delay(state)
      {:reconnect, _delay, state} = Reconnect.next_delay(state)
      assert {:stop, :max_attempts_reached} = Reconnect.next_delay(state)
    end

    test "never stops with :infinity max_attempts" do
      state = Reconnect.new(max_attempts: :infinity, jitter: false)

      # Run 100 iterations - should never stop
      final_state =
        Enum.reduce(1..100, state, fn _, acc ->
          {:reconnect, _delay, new_state} = Reconnect.next_delay(acc)
          new_state
        end)

      assert final_state.attempt == 100
    end
  end

  describe "reset/1" do
    test "resets attempt counter to 0" do
      state = Reconnect.new(jitter: false)
      {:reconnect, _delay, state} = Reconnect.next_delay(state)
      {:reconnect, _delay, state} = Reconnect.next_delay(state)
      assert state.attempt == 2

      reset_state = Reconnect.reset(state)
      assert reset_state.attempt == 0
    end

    test "preserves other settings after reset" do
      state = Reconnect.new(initial_delay: 1000, max_delay: 5000, max_attempts: 10, jitter: false)
      {:reconnect, _delay, state} = Reconnect.next_delay(state)
      reset_state = Reconnect.reset(state)

      assert reset_state.initial_delay == 1000
      assert reset_state.max_delay == 5000
      assert reset_state.max_attempts == 10
      assert reset_state.jitter == false
    end

    test "delay restarts from initial after reset" do
      state = Reconnect.new(initial_delay: 500, jitter: false)
      {:reconnect, 500, state} = Reconnect.next_delay(state)
      {:reconnect, 1000, state} = Reconnect.next_delay(state)

      reset_state = Reconnect.reset(state)
      {:reconnect, delay, _} = Reconnect.next_delay(reset_state)
      assert delay == 500
    end
  end

  describe "exhausted?/1" do
    test "returns false when attempts remain" do
      state = Reconnect.new(max_attempts: 5)
      refute Reconnect.exhausted?(state)
    end

    test "returns true when max attempts reached" do
      state = %{Reconnect.new(max_attempts: 3) | attempt: 3}
      assert Reconnect.exhausted?(state)
    end

    test "returns false for :infinity max_attempts" do
      state = %{Reconnect.new(max_attempts: :infinity) | attempt: 1_000_000}
      refute Reconnect.exhausted?(state)
    end
  end
end
