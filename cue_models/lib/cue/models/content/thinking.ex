defmodule Cue.Models.Content.Thinking do
  @moduledoc """
  Adaptive thinking content block.
  """

  defstruct thinking: "", signature: ""

  @type t :: %__MODULE__{
          thinking: String.t(),
          signature: String.t()
        }
end

defimpl Cue.Models.Content, for: Cue.Models.Content.Thinking do
  def to_user_block(_), do: nil

  def to_assistant_block(%{thinking: thinking, signature: signature})
      when is_binary(thinking) and is_binary(signature) do
    if String.trim(thinking) == "" do
      nil
    else
      %{type: "thinking", thinking: thinking, signature: signature}
    end
  end

  def to_assistant_block(_), do: nil

  def to_tool_result_block(_), do: nil
end
