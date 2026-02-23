defmodule Cue.Models.Providers.Anthropic.StreamTest do
  use ExUnit.Case, async: true

  alias Cue.Models
  alias Cue.Models.Providers.Anthropic.Stream

  test "maps text streaming events into internal events" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")
    state = Stream.new(model)

    {state, events1} =
      Stream.handle_sse(state, %{
        event: "message_start",
        data:
          ~s({"type":"message_start","message":{"usage":{"input_tokens":10,"output_tokens":0}}})
      })

    assert match?([{:start, _}], events1)

    {state, events2} =
      Stream.handle_sse(state, %{
        event: "content_block_start",
        data:
          ~s({"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}})
      })

    assert events2 == [{:text_start, 0, Stream.response(state)}]

    {state, events3} =
      Stream.handle_sse(state, %{
        event: "content_block_delta",
        data:
          ~s({"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Hi"}})
      })

    assert events3 == [{:text_delta, 0, "Hi", Stream.response(state)}]

    {state, events4} =
      Stream.handle_sse(state, %{
        event: "content_block_stop",
        data: ~s({"type":"content_block_stop","index":0})
      })

    assert events4 == [{:text_end, 0, "Hi", Stream.response(state)}]

    {state, events5} =
      Stream.handle_sse(state, %{
        event: "message_delta",
        data:
          ~s({"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":5}})
      })

    assert events5 == []
    assert Stream.response(state).stop_reason == :end_turn

    {_state, events6} =
      Stream.handle_sse(state, %{
        event: "message_stop",
        data: ~s({"type":"message_stop"})
      })

    assert match?([{:done, _}], events6)
  end

  test "response.content holds typed Content.Text struct after text block" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")
    state = Stream.new(model)

    {state, _} =
      Stream.handle_sse(state, %{
        event: "content_block_start",
        data:
          ~s({"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}})
      })

    {state, _} =
      Stream.handle_sse(state, %{
        event: "content_block_delta",
        data:
          ~s({"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Hello"}})
      })

    {state, _} =
      Stream.handle_sse(state, %{
        event: "content_block_stop",
        data: ~s({"type":"content_block_stop","index":0})
      })

    assert [%Cue.Models.Content.Text{text: "Hello"}] = Stream.response(state).content
  end

  test "maps tool call events into internal events" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")
    state = Stream.new(model)

    {state, events1} =
      Stream.handle_sse(state, %{
        event: "content_block_start",
        data:
          ~s({"type":"content_block_start","index":0,"content_block":{"type":"tool_use","id":"tool_1","name":"get_weather","input":{}}})
      })

    assert events1 == [{:toolcall_start, 0, Stream.response(state)}]

    {state, events2} =
      Stream.handle_sse(state, %{
        event: "content_block_delta",
        data:
          ~s({"type":"content_block_delta","index":0,"delta":{"type":"input_json_delta","partial_json":"{\\"location\\":\\"Paris\\"}"}})
      })

    assert events2 == [{:toolcall_delta, 0, %{"location" => "Paris"}, Stream.response(state)}]

    {state, events3} =
      Stream.handle_sse(state, %{
        event: "content_block_stop",
        data: ~s({"type":"content_block_stop","index":0})
      })

    assert match?([{:toolcall_end, 0, _tool_call, _response}], events3)

    response = Stream.response(state)

    assert [
             %Cue.Models.Content.ToolCall{
               id: "tool_1",
               name: "get_weather",
               arguments: %{"location" => "Paris"}
             }
           ] =
             response.content
  end

  test "maps adaptive thinking events into internal events" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")
    state = Stream.new(model)

    {state, events1} =
      Stream.handle_sse(state, %{
        event: "content_block_start",
        data:
          ~s({"type":"content_block_start","index":0,"content_block":{"type":"thinking","thinking":""}})
      })

    assert events1 == [{:thinking_start, 0, Stream.response(state)}]

    {state, events2} =
      Stream.handle_sse(state, %{
        event: "content_block_delta",
        data:
          ~s({"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"Step 1"}})
      })

    assert events2 == [{:thinking_delta, 0, "Step 1", Stream.response(state)}]

    {state, _events3} =
      Stream.handle_sse(state, %{
        event: "content_block_delta",
        data:
          ~s({"type":"content_block_delta","index":0,"delta":{"type":"signature_delta","signature":"sig"}})
      })

    {state, events4} =
      Stream.handle_sse(state, %{
        event: "content_block_stop",
        data: ~s({"type":"content_block_stop","index":0})
      })

    assert events4 == [{:thinking_end, 0, "Step 1", Stream.response(state)}]

    response = Stream.response(state)
    assert [%Cue.Models.Content.Thinking{thinking: "Step 1", signature: "sig"}] = response.content
  end

  test "maps error event payloads into error response" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")
    state = Stream.new(model)

    {state, events} =
      Stream.handle_sse(state, %{
        event: "error",
        data: ~s({"type":"error","error":{"message":"bad request"}})
      })

    assert events == [{:error, Stream.response(state)}]
    assert Stream.response(state).stop_reason == :error
    assert Stream.response(state).error_message == "bad request"
  end

  test "error event without message uses fallback" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")
    state = Stream.new(model)

    {state, events} =
      Stream.handle_sse(state, %{
        event: "error",
        data: ~s({"type":"error","error":{"type":"invalid_request_error"}})
      })

    assert events == [{:error, Stream.response(state)}]
    assert Stream.response(state).stop_reason == :error
    assert Stream.response(state).error_message == "unknown error"
  end

  test "maps additional stop reasons" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")
    state = Stream.new(model)

    {state, _events1} =
      Stream.handle_sse(state, %{
        event: "message_delta",
        data: ~s({"type":"message_delta","delta":{"stop_reason":"stop_sequence"}})
      })

    assert Stream.response(state).stop_reason == :stop_sequence

    {state, _events2} =
      Stream.handle_sse(state, %{
        event: "message_delta",
        data: ~s({"type":"message_delta","delta":{"stop_reason":"pause_turn"}})
      })

    assert Stream.response(state).stop_reason == :pause_turn

    {state, _events3} =
      Stream.handle_sse(state, %{
        event: "message_delta",
        data: ~s({"type":"message_delta","delta":{"stop_reason":"refusal"}})
      })

    assert Stream.response(state).stop_reason == :refusal

    {state, _events4} =
      Stream.handle_sse(state, %{
        event: "message_delta",
        data: ~s({"type":"message_delta","delta":{"stop_reason":"model_context_window_exceeded"}})
      })

    assert Stream.response(state).stop_reason == :model_context_window_exceeded
  end
end
