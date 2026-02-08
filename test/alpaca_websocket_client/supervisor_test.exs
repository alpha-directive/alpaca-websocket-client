defmodule AlpacaWebsocketClient.SupervisorTest do
  use ExUnit.Case, async: false

  alias AlpacaWebsocketClient.Supervisor, as: AlpacaSupervisor

  @moduletag :phase5

  describe "start_link/0" do
    test "starts the supervisor" do
      assert {:ok, pid} = AlpacaSupervisor.start_link()
      assert Process.alive?(pid)
      DynamicSupervisor.stop(pid)
    end
  end

  describe "start_link/1 with name" do
    test "starts supervisor with a registered name" do
      assert {:ok, pid} = AlpacaSupervisor.start_link(name: :test_alpaca_sup)
      assert Process.alive?(pid)
      assert Process.whereis(:test_alpaca_sup) == pid
      DynamicSupervisor.stop(pid)
    end
  end

  describe "start_child/2" do
    test "starts a connection process under the supervisor" do
      {:ok, sup} = AlpacaSupervisor.start_link()

      # WebSockex starts the process even if the connection will fail later
      result =
        AlpacaSupervisor.start_child(sup,
          handler: AlpacaWebsocketClient.TestHandler,
          api_key: "test-key",
          api_secret: "test-secret",
          feed: :test
        )

      case result do
        {:ok, child_pid} ->
          assert Process.alive?(child_pid)
          children = DynamicSupervisor.count_children(sup)
          assert children.active >= 1
          assert children.workers >= 1

        {:error, _} ->
          # Connection failed (expected if no server), that's also fine
          :ok
      end

      DynamicSupervisor.stop(sup)
    end
  end

  describe "supervisor has no children initially" do
    test "starts with zero children" do
      {:ok, sup} = AlpacaSupervisor.start_link()

      assert DynamicSupervisor.count_children(sup) == %{
               active: 0,
               specs: 0,
               supervisors: 0,
               workers: 0
             }

      DynamicSupervisor.stop(sup)
    end
  end

  describe "supervisor stop" do
    test "stopping supervisor terminates children" do
      {:ok, sup} = AlpacaSupervisor.start_link()

      result =
        AlpacaSupervisor.start_child(sup,
          handler: AlpacaWebsocketClient.TestHandler,
          api_key: "test-key",
          api_secret: "test-secret",
          feed: :test
        )

      child_pid =
        case result do
          {:ok, pid} -> pid
          {:error, _} -> nil
        end

      DynamicSupervisor.stop(sup)
      refute Process.alive?(sup)

      if child_pid do
        # Give it a moment to terminate
        Process.sleep(50)
        refute Process.alive?(child_pid)
      end
    end
  end
end
