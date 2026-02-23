defmodule Cue.Models.ResponseTest do
  use ExUnit.Case, async: true

  alias Cue.Models.Response
  alias Cue.Models.Content.Text
  alias Cue.Models.Content.Thinking
  alias Cue.Models.Content.ToolCall

  defp response_with(content) do
    %Response{content: content}
  end

  describe "text/1" do
    test "joins all text blocks into a single string" do
      response =
        response_with([
          %Text{text: "Hello"},
          %Text{text: " world"}
        ])

      assert Response.text(response) == "Hello world"
    end

    test "returns empty string when there are no text blocks" do
      response = response_with([%ToolCall{id: "1", name: "bash", arguments: %{}}])

      assert Response.text(response) == ""
    end

    test "skips non-text blocks" do
      response =
        response_with([
          %Thinking{thinking: "step 1", signature: "sig"},
          %Text{text: "result"},
          %ToolCall{id: "1", name: "bash", arguments: %{}}
        ])

      assert Response.text(response) == "result"
    end

    test "returns empty string for empty content" do
      assert Response.text(%Response{}) == ""
    end
  end

  describe "tool_calls/1" do
    test "returns all tool call blocks" do
      call1 = %ToolCall{id: "1", name: "bash", arguments: %{"cmd" => "ls"}}
      call2 = %ToolCall{id: "2", name: "search", arguments: %{"q" => "elixir"}}
      response = response_with([%Text{text: "ok"}, call1, call2])

      assert Response.tool_calls(response) == [call1, call2]
    end

    test "returns empty list when there are no tool calls" do
      response = response_with([%Text{text: "plain text"}])

      assert Response.tool_calls(response) == []
    end

    test "returns empty list for empty content" do
      assert Response.tool_calls(%Response{}) == []
    end
  end

  describe "thinking/1" do
    test "returns all thinking blocks" do
      block1 = %Thinking{thinking: "step 1", signature: "s1"}
      block2 = %Thinking{thinking: "step 2", signature: "s2"}
      response = response_with([block1, %Text{text: "answer"}, block2])

      assert Response.thinking(response) == [block1, block2]
    end

    test "returns empty list when there are no thinking blocks" do
      response = response_with([%Text{text: "plain"}])

      assert Response.thinking(response) == []
    end

    test "returns empty list for empty content" do
      assert Response.thinking(%Response{}) == []
    end
  end
end
