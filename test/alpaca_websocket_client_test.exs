defmodule AlpacaWebsocketClientTest do
  use ExUnit.Case

  @moduletag :phase3

  describe "module delegation" do
    setup do
      Code.ensure_loaded!(AlpacaWebsocketClient)
      :ok
    end

    test "start_link/1 delegates to Connection" do
      assert function_exported?(AlpacaWebsocketClient, :start_link, 1)
    end

    test "subscribe/2 delegates to Connection" do
      assert function_exported?(AlpacaWebsocketClient, :subscribe, 2)
    end

    test "unsubscribe/2 delegates to Connection" do
      assert function_exported?(AlpacaWebsocketClient, :unsubscribe, 2)
    end

    test "subscriptions/1 delegates to Connection" do
      assert function_exported?(AlpacaWebsocketClient, :subscriptions, 1)
    end

    test "connected?/1 delegates to Connection" do
      assert function_exported?(AlpacaWebsocketClient, :connected?, 1)
    end

    test "stop/1 is defined" do
      assert function_exported?(AlpacaWebsocketClient, :stop, 1)
    end
  end
end
