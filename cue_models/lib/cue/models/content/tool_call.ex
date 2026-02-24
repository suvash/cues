defmodule Cue.Models.Content.ToolCall do
  @moduledoc """
  Tool call content block.
  """

  defstruct id: nil, name: nil, arguments: %{}

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          arguments: map()
        }

  @spec normalize_id(String.t()) :: String.t()
  def normalize_id(id) when is_binary(id) do
    id
    |> String.replace(~r/[^a-zA-Z0-9_-]/, "_")
    |> String.slice(0, 64)
  end
end

defimpl Cue.Models.Content, for: Cue.Models.Content.ToolCall do
  def to_user_block(_), do: nil

  def to_assistant_block(%{id: id, name: name, arguments: arguments})
      when is_binary(id) and is_binary(name) and is_map(arguments) do
    %{
      type: "tool_use",
      id: Cue.Models.Content.ToolCall.normalize_id(id),
      name: name,
      input: arguments
    }
  end

  def to_assistant_block(_), do: nil

  def to_tool_result_block(_), do: nil
end
