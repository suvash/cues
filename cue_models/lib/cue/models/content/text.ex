defmodule Cue.Models.Content.Text do
  @moduledoc """
  Text content block.
  """

  defstruct text: ""

  @type t :: %__MODULE__{
          text: String.t()
        }
end

defimpl Cue.Models.Content, for: Cue.Models.Content.Text do
  def to_user_block(%{text: text}) when is_binary(text) do
    if String.trim(text) == "" do
      nil
    else
      %{type: "text", text: text}
    end
  end

  def to_user_block(_), do: nil

  def to_assistant_block(%{text: text}) when is_binary(text) do
    if String.trim(text) == "" do
      nil
    else
      %{type: "text", text: text}
    end
  end

  def to_assistant_block(_), do: nil

  def to_tool_result_block(%{text: text}) when is_binary(text) do
    if String.trim(text) == "" do
      nil
    else
      %{type: "text", text: text}
    end
  end

  def to_tool_result_block(_), do: nil
end
