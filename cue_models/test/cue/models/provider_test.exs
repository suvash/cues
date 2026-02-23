defmodule Cue.Models.ProviderTest do
  use ExUnit.Case, async: true

  alias Cue.Models.Provider

  defmodule CustomHTTPClient do
  end

  test "http_client/1 returns option override" do
    assert Provider.http_client(http_client: CustomHTTPClient) == CustomHTTPClient
  end

  test "http_client/1 uses application config when set" do
    Application.put_env(:cue_models, :http_client, CustomHTTPClient)
    on_exit(fn -> Application.delete_env(:cue_models, :http_client) end)

    assert Provider.http_client([]) == CustomHTTPClient
  end

  test "http_client/1 falls back to Finch adapter" do
    Application.delete_env(:cue_models, :http_client)
    assert Provider.http_client([]) == Cue.Models.HTTPClient.Finch
  end
end
