defmodule Cue.Models.Providers.AnthropicTest do
  use ExUnit.Case, async: true

  alias Cue.Models, as: Models
  alias Cue.Models.Context
  alias Cue.Models.Message.User
  alias Cue.Models.Providers.Anthropic

  defmodule FakeHTTPClient do
    @behaviour Cue.Models.HTTPClient

    @impl true
    def stream(_url, _headers, _body, _opts) do
      [
        "event: message_start\ndata: {\"type\":\"message_start\",\"message\":{\"usage\":{\"input_tokens\":3,\"output_tokens\":0}}}\n\n",
        "event: content_block_start\ndata: {\"type\":\"content_block_start\",\"index\":0,\"content_block\":{\"type\":\"text\",\"text\":\"\"}}\n\n",
        "event: content_block_delta\ndata: {\"type\":\"content_block_delta\",\"index\":0,\"delta\":{\"type\":\"text_delta\",\"text\":\"Hi\"}}\n\n",
        "event: content_block_stop\ndata: {\"type\":\"content_block_stop\",\"index\":0}\n\n",
        "event: message_delta\ndata: {\"type\":\"message_delta\",\"delta\":{\"stop_reason\":\"end_turn\"},\"usage\":{\"output_tokens\":5}}\n\n",
        "event: message_stop\ndata: {\"type\":\"message_stop\"}\n\n"
      ]
    end
  end

  test "stream/3 emits text events and final response" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello"}
      ]
    }

    stream =
      Anthropic.stream(
        model,
        context,
        api_key: "test-key",
        http_client: FakeHTTPClient
      )

    events = Enum.to_list(stream)

    assert {:start, _} = hd(events)
    assert Enum.any?(events, fn event -> match?({:text_delta, 0, "Hi", _}, event) end)
    assert Enum.any?(events, fn event -> match?({:done, _}, event) end)
  end

  test "stream/3 retains the cancellation signal" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")
    signal = Cue.Models.Signal.new()

    context = %Context{
      messages: [
        %User{content: "Hello"}
      ]
    }

    stream =
      Anthropic.stream(
        model,
        context,
        api_key: "test-key",
        http_client: FakeHTTPClient,
        signal: signal
      )

    assert stream.signal == signal
  end

  defmodule CancelledSignalHTTPClient do
    @behaviour Cue.Models.HTTPClient

    @impl true
    def stream(_url, _headers, _body, _opts) do
      [
        "event: message_start\ndata: {\"type\":\"message_start\",\"message\":{\"usage\":{\"input_tokens\":1,\"output_tokens\":0}}}\n\n"
      ]
    end
  end

  test "stream/3 emits error when signal is cancelled" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")
    signal = Cue.Models.Signal.new()
    Cue.Models.Signal.cancel(signal)

    context = %Context{
      messages: [
        %User{content: "Hello"}
      ]
    }

    stream =
      Anthropic.stream(
        model,
        context,
        api_key: "test-key",
        http_client: CancelledSignalHTTPClient,
        signal: signal
      )

    events = Enum.to_list(stream)

    assert [{:error, response}] = events
    assert response.stop_reason == :aborted
    assert response.error_message == "cancelled"
  end

  defmodule DefaultHTTPClient do
    @behaviour Cue.Models.HTTPClient

    @impl true
    def stream(_url, _headers, _body, _opts) do
      [
        "event: message_start\ndata: {\"type\":\"message_start\",\"message\":{\"usage\":{\"input_tokens\":1,\"output_tokens\":0}}}\n\n",
        "event: content_block_start\ndata: {\"type\":\"content_block_start\",\"index\":0,\"content_block\":{\"type\":\"text\",\"text\":\"\"}}\n\n",
        "event: content_block_delta\ndata: {\"type\":\"content_block_delta\",\"index\":0,\"delta\":{\"type\":\"text_delta\",\"text\":\"OK\"}}\n\n",
        "event: content_block_stop\ndata: {\"type\":\"content_block_stop\",\"index\":0}\n\n",
        "event: message_stop\ndata: {\"type\":\"message_stop\"}\n\n"
      ]
    end
  end

  test "stream/3 uses default http client when not provided" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello"}
      ]
    }

    Application.put_env(:cue_models, :http_client, DefaultHTTPClient)
    on_exit(fn -> Application.delete_env(:cue_models, :http_client) end)

    stream =
      Anthropic.stream(
        model,
        context,
        api_key: "test-key"
      )

    events = Enum.to_list(stream)

    assert Enum.any?(events, fn event -> match?({:text_delta, 0, "OK", _}, event) end)
  end

  defmodule StatusStreamHTTPClient do
    @behaviour Cue.Models.HTTPClient

    @impl true
    def stream(_url, _headers, _body, _opts) do
      [
        {:status, 401}
      ]
    end
  end

  test "stream/3 emits error on non-200 status" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello"}
      ]
    }

    stream =
      Anthropic.stream(
        model,
        context,
        api_key: "test-key",
        http_client: StatusStreamHTTPClient
      )

    events = Enum.to_list(stream)

    assert [{:error, response}] = events
    assert response.stop_reason == :error
    assert String.contains?(response.error_message, "HTTP status 401")
  end
end
