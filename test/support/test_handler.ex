defmodule AlpacaWebsocketClient.TestHandler do
  @moduledoc false
  @behaviour AlpacaWebsocketClient.Handler

  @doc """
  A test handler that sends all callback invocations to the process
  registered under `:test_handler_pid` in the process dictionary
  or via `Process.get(:test_handler_pid)`.

  Usage in tests:

      Process.put(:test_handler_pid, self())
      # ... trigger callbacks ...
      assert_receive {:handle_bar, %Bar{}}
  """

  def handle_trade(trade), do: notify({:handle_trade, trade})
  def handle_quote(quote_msg), do: notify({:handle_quote, quote_msg})
  def handle_bar(bar), do: notify({:handle_bar, bar})
  def handle_daily_bar(bar), do: notify({:handle_daily_bar, bar})
  def handle_updated_bar(bar), do: notify({:handle_updated_bar, bar})
  def handle_status(status), do: notify({:handle_status, status})
  def handle_luld(luld), do: notify({:handle_luld, luld})
  def handle_correction(correction), do: notify({:handle_correction, correction})
  def handle_cancel_error(cancel), do: notify({:handle_cancel_error, cancel})
  def handle_imbalance(imbalance), do: notify({:handle_imbalance, imbalance})
  def handle_connect(info), do: notify({:handle_connect, info})
  def handle_disconnect(reason, meta), do: notify({:handle_disconnect, reason, meta})
  def handle_error(code, message), do: notify({:handle_error, code, message})

  defp notify(msg) do
    case Process.get(:test_handler_pid) do
      pid when is_pid(pid) -> send(pid, msg)
      _ -> :ok
    end

    :ok
  end
end
