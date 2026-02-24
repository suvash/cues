defmodule Cue.Models.ContentTest do
  use ExUnit.Case, async: true

  alias Cue.Models.Content
  alias Cue.Models.Content.Image
  alias Cue.Models.Content.Text
  alias Cue.Models.Content.Thinking
  alias Cue.Models.Content.ToolCall

  test "text content maps to all block types" do
    block = %Text{text: "Hello"}

    assert Content.to_user_block(block) == %{type: "text", text: "Hello"}
    assert Content.to_assistant_block(block) == %{type: "text", text: "Hello"}
    assert Content.to_tool_result_block(block) == %{type: "text", text: "Hello"}
  end

  test "image content maps to user and tool result blocks" do
    block = %Image{data: "BASE64", media_type: "image/png"}

    assert Content.to_user_block(block) == %{
             type: "image",
             source: %{type: "base64", media_type: "image/png", data: "BASE64"}
           }

    assert Content.to_assistant_block(block) == nil
    assert Content.to_tool_result_block(block) != nil
  end

  test "thinking content only maps to assistant blocks" do
    block = %Thinking{thinking: "Step", signature: "sig"}

    assert Content.to_user_block(block) == nil

    assert Content.to_assistant_block(block) == %{
             type: "thinking",
             thinking: "Step",
             signature: "sig"
           }

    assert Content.to_tool_result_block(block) == nil
  end

  test "tool call content only maps to assistant blocks" do
    block = %ToolCall{id: "tool/1", name: "bash", arguments: %{"command" => "echo ok"}}

    assert Content.to_user_block(block) == nil

    assert Content.to_assistant_block(block) == %{
             type: "tool_use",
             id: "tool_1",
             name: "bash",
             input: %{"command" => "echo ok"}
           }

    assert Content.to_tool_result_block(block) == nil
  end
end
