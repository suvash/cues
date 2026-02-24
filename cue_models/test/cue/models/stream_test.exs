defmodule Cue.Models.StreamTest do
  use ExUnit.Case, async: true

  alias Cue.Models.Stream

  test "stream emits pushed events in order" do
    stream = Stream.new()

    Stream.push(stream, {:start, %{}})
    Stream.push(stream, {:delta, "a"})
    Stream.push(stream, {:done, :ok})

    assert Enum.to_list(stream) == [{:start, %{}}, {:delta, "a"}, {:done, :ok}]
    assert Stream.result(stream) == :ok
  end

  test "stream ignores pushes after done" do
    stream = Stream.new()

    Stream.push(stream, {:done, :ok})
    Stream.push(stream, {:delta, "late"})

    assert Enum.to_list(stream) == [{:done, :ok}]
    assert Stream.result(stream) == :ok
  end

  test "stream can be cancelled" do
    stream = Stream.new()

    Stream.push(stream, {:start, %{}})
    Stream.cancel(stream, :cancelled)
    Stream.push(stream, {:delta, "late"})

    events = Enum.to_list(stream)
    assert [{:start, %{}}, {:error, %Cue.Models.Response{}}] = events

    response = Stream.result(stream)
    assert response.stop_reason == :aborted
    assert response.error_message == "cancelled"
  end

  test "signal can be cancelled" do
    signal = Cue.Models.Signal.new()

    refute Cue.Models.Signal.cancelled?(signal)
    Cue.Models.Signal.cancel(signal)
    assert Cue.Models.Signal.cancelled?(signal)
  end

  test "stream cancel propagates to signal" do
    signal = Cue.Models.Signal.new()
    stream = Stream.new(signal: signal)

    refute Cue.Models.Signal.cancelled?(signal)
    Stream.cancel(stream, :cancelled)
    assert Cue.Models.Signal.cancelled?(signal)
  end

  test "text/1 accumulates streamed text deltas" do
    stream = Stream.new()

    Stream.push(stream, {:start, %{}})
    Stream.push(stream, {:text_delta, 0, "Hello", %{}})
    Stream.push(stream, {:text_delta, 0, " ", %{}})
    Stream.push(stream, {:text_delta, 0, "world", %{}})
    Stream.push(stream, {:done, %{}})

    assert Stream.text(stream) == "Hello world"
  end

  test "text/1 ignores non-text events" do
    stream = Stream.new()

    Stream.push(stream, {:thinking_delta, 0, "step", %{}})
    Stream.push(stream, {:toolcall_delta, 0, %{"cmd" => "echo ok"}, %{}})
    Stream.push(stream, {:done, %{}})

    assert Stream.text(stream) == ""
  end

  test "response/1 returns the final response" do
    stream = Stream.new()
    response = %{stop_reason: :end_turn}

    Stream.push(stream, {:done, response})

    assert Stream.response(stream) == response
  end

  test "result/2 raises if stream is not done within the given timeout" do
    stream = Stream.new()
    # Never push a terminal event - stream will never complete

    assert_raise RuntimeError, ~r/stream result timed out/, fn ->
      Stream.result(stream, 50)
    end
  end

  test "error/1 returns structured error for failures" do
    stream = Stream.new()
    response = %Cue.Models.Response{stop_reason: :error, error_message: "bad request"}

    Stream.push(stream, {:error, response})

    error = Stream.error(stream)
    assert %Cue.Models.Error{} = error
    assert error.type == :error
    assert error.message == "bad request"
    assert error.response == response
  end
end
