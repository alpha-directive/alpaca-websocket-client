defmodule AlpacaWebsocketClientTest do
  use ExUnit.Case
  doctest AlpacaWebsocketClient

  test "greets the world" do
    assert AlpacaWebsocketClient.hello() == :world
  end
end
