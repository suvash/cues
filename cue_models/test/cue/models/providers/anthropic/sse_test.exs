defmodule Cue.Models.Providers.Anthropic.SSETest do
  use ExUnit.Case, async: true

  alias Cue.Models.Providers.Anthropic.SSE

  test "parses a single sse event" do
    state = SSE.new()
    chunk = "event: message_start\ndata: {\"type\":\"message_start\"}\n\n"

    {events, state} = SSE.feed(state, chunk)

    assert events == [%{event: "message_start", data: "{\"type\":\"message_start\"}"}]
    assert state.buffer == ""
  end

  test "parses events across chunk boundaries" do
    state = SSE.new()

    {events1, state} = SSE.feed(state, "event: message_start\ndata: {")
    assert events1 == []

    {events2, state} = SSE.feed(state, "\"type\":\"message_start\"}\n\n")

    assert events2 == [%{event: "message_start", data: "{\"type\":\"message_start\"}"}]
    assert state.buffer == ""
  end

  test "parses data-only events" do
    state = SSE.new()
    chunk = "data: {\"type\":\"ping\"}\n\n"

    {events, state} = SSE.feed(state, chunk)

    assert events == [%{event: nil, data: "{\"type\":\"ping\"}"}]
    assert state.buffer == ""
  end

  test "ignores comment lines" do
    state = SSE.new()
    chunk = ":keep-alive\n\nevent: message_stop\ndata: {\"type\":\"message_stop\"}\n\n"

    {events, state} = SSE.feed(state, chunk)

    assert events == [%{event: "message_stop", data: "{\"type\":\"message_stop\"}"}]
    assert state.buffer == ""
  end

  test "preserves event order across many events in one chunk" do
    state = SSE.new()

    events_chunk =
      Enum.map_join(1..20, "", fn i ->
        "event: content_block_delta\ndata: {\"index\":#{i}}\n\n"
      end)

    {events, _state} = SSE.feed(state, events_chunk)

    assert length(events) == 20
    indices = Enum.map(events, fn %{data: d} -> Jason.decode!(d)["index"] end)
    assert indices == Enum.to_list(1..20)
  end

  test "concats multiple data lines" do
    state = SSE.new()
    chunk = "event: message_delta\ndata: {\"type\":\"message_delta\",\ndata: \"foo\"}\n\n"

    {events, state} = SSE.feed(state, chunk)

    assert events == [
             %{event: "message_delta", data: "{\"type\":\"message_delta\",\n\"foo\"}"}
           ]

    assert state.buffer == ""
  end
end
