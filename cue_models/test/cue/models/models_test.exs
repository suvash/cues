defmodule Cue.ModelsTest do
  use ExUnit.Case, async: true

  alias Cue.Models, as: Models
  alias Cue.Models.Model

  defmodule FakeHTTPClient do
    @behaviour Cue.Models.HTTPClient

    @impl true
    def stream(_url, _headers, _body, _opts) do
      [
        "event: message_start\ndata: {\"type\":\"message_start\",\"message\":{\"usage\":{\"input_tokens\":1,\"output_tokens\":0}}}\n\n",
        "event: message_stop\ndata: {\"type\":\"message_stop\"}\n\n"
      ]
    end
  end

  test "get/2 returns the model struct" do
    model = Models.get(:anthropic, "claude-opus-4-6")

    assert %Model{} = model
    assert model.provider == :anthropic
    assert model.id == "claude-opus-4-6"
  end

  test "get/2 returns nil for unknown provider or model" do
    assert Models.get(:unknown, "claude-opus-4-6") == nil
    assert Models.get(:anthropic, "missing-model") == nil
  end

  test "get!/2 raises on missing provider or model" do
    assert_raise ArgumentError, ~r/unknown provider/, fn ->
      Models.get!(:unknown, "claude-opus-4-6")
    end

    assert_raise ArgumentError, ~r/unknown model/, fn ->
      Models.get!(:anthropic, "missing-model")
    end
  end

  test "providers/0 returns anthropic" do
    assert Models.providers() == [:anthropic]
  end

  test "models/1 returns all anthropic models" do
    models = Models.models(:anthropic)
    ids = Enum.map(models, & &1.id) |> Enum.sort()

    assert ids == [
             "claude-haiku-4-5-20251001",
             "claude-opus-4-6",
             "claude-sonnet-4-6"
           ]
  end

  test "default/1 returns the latest anthropic sonnet model" do
    model = Models.default(:anthropic)

    assert %Model{} = model
    assert model.id == "claude-sonnet-4-6"
  end

  test "default/1 raises a useful error for unknown providers" do
    assert_raise ArgumentError, ~r/no default for provider :openai/, fn ->
      Models.default(:openai)
    end
  end

  test "supports_input?/2 reflects model input capabilities" do
    model = Models.get!(:anthropic, "claude-opus-4-6")

    assert Models.supports_input?(model, :text)
    assert Models.supports_input?(model, :image)
    refute Models.supports_input?(model, :audio)
  end

  test "reasoning?/1 returns true for models with reasoning capability" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    assert Models.reasoning?(model)
  end

  test "reasoning?/1 returns false for models without reasoning capability" do
    model = Models.get!(:anthropic, "claude-haiku-4-5-20251001")

    refute Models.reasoning?(model)
  end

  test "capabilities are exposed on the model" do
    model = Models.get!(:anthropic, "claude-opus-4-6")

    assert %Cue.Models.Capabilities{} = model.capabilities
    assert model.capabilities.tool_calling == true
  end

  test "supports?/2 reads capabilities map" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    assert Models.supports?(model, :tool_calling)
    assert Models.supports?(model, :streaming_tool_args)
    refute Models.supports?(model, :json_mode)
  end

  test "provider capabilities are exposed" do
    model = Models.get!(:anthropic, "claude-opus-4-6")

    assert %Cue.Models.Providers.Anthropic.Capabilities{} = model.provider_capabilities
    assert model.provider_capabilities.adaptive_thinking == true
  end

  test "top-level stream delegates to provider" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Cue.Models.Context{
      messages: [
        %Cue.Models.Message.User{content: "Hello"}
      ]
    }

    stream =
      Models.stream(model, context,
        api_key: "test-key",
        http_client: Cue.ModelsTest.FakeHTTPClient
      )

    events = Enum.to_list(stream)
    assert Enum.any?(events, fn event -> match?({:done, _}, event) end)
  end

  test "stream/3 validates options" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Cue.Models.Context{
      messages: [
        %Cue.Models.Message.User{content: "Hello"}
      ]
    }

    assert_raise NimbleOptions.ValidationError, ~r/api_key/, fn ->
      Models.stream(model, context, [])
    end

    assert_raise ArgumentError, ~r/unknown option/, fn ->
      Models.stream(model, context,
        api_key: "test-key",
        stream: true
      )
    end
  end
end
