defmodule AlpacaWebsocketClient.Supervisor do
  @moduledoc """
  A DynamicSupervisor for managing WebSocket connection processes.

  Provides supervision for one or more `AlpacaWebsocketClient.Connection`
  processes. The supervisor handles process crashes with automatic restarts,
  while the Connection's internal reconnect logic handles network disconnects.

  ## Usage

  Start the supervisor directly:

      {:ok, sup} = AlpacaWebsocketClient.Supervisor.start_link()

  Then add connections under it:

      {:ok, pid} = AlpacaWebsocketClient.Supervisor.start_child(sup,
        handler: MyApp.StockHandler,
        feed: :iex,
        subscriptions: [bars: ["AAPL"]]
      )

  Or start with a name:

      {:ok, sup} = AlpacaWebsocketClient.Supervisor.start_link(name: MyApp.AlpacaSupervisor)
      {:ok, pid} = AlpacaWebsocketClient.Supervisor.start_child(MyApp.AlpacaSupervisor,
        handler: MyApp.StockHandler
      )

  """

  use DynamicSupervisor

  @doc """
  Starts the connection supervisor.

  ## Options

    * `:name` — optional name for the supervisor process

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    {name, _opts} = Keyword.pop(opts, :name)

    if name do
      DynamicSupervisor.start_link(__MODULE__, :ok, name: name)
    else
      DynamicSupervisor.start_link(__MODULE__, :ok)
    end
  end

  @doc """
  Starts a new Connection process under the supervisor.

  Accepts all options supported by `AlpacaWebsocketClient.Connection.start_link/1`.

  ## Examples

      {:ok, pid} = AlpacaWebsocketClient.Supervisor.start_child(sup,
        handler: MyApp.StockHandler,
        feed: :iex
      )

  """
  @spec start_child(Supervisor.supervisor(), keyword()) :: DynamicSupervisor.on_start_child()
  def start_child(supervisor, opts) do
    spec = {AlpacaWebsocketClient.Connection, opts}
    DynamicSupervisor.start_child(supervisor, spec)
  end

  @impl true
  def init(:ok) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end
end
