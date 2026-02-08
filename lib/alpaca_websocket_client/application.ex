defmodule AlpacaWebsocketClient.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children =
      if Application.get_env(:alpaca_websocket_client, :start_supervisor, false) do
        [{AlpacaWebsocketClient.Supervisor, name: AlpacaWebsocketClient.DefaultSupervisor}]
      else
        []
      end

    opts = [strategy: :one_for_one, name: AlpacaWebsocketClient.AppSupervisor]
    Supervisor.start_link(children, opts)
  end
end
