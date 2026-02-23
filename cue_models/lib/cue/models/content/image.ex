defmodule Cue.Models.Content.Image do
  @moduledoc """
  Image content block (base64).
  """

  defstruct data: nil, media_type: nil

  @type t :: %__MODULE__{
          data: String.t(),
          media_type: String.t()
        }
end

defimpl Cue.Models.Content, for: Cue.Models.Content.Image do
  def to_user_block(%{data: data, media_type: media_type})
      when is_binary(data) and is_binary(media_type) do
    %{
      type: "image",
      source: %{type: "base64", media_type: media_type, data: data}
    }
  end

  def to_user_block(_), do: nil

  def to_assistant_block(_), do: nil

  def to_tool_result_block(%{data: data, media_type: media_type})
      when is_binary(data) and is_binary(media_type) do
    %{
      type: "image",
      source: %{type: "base64", media_type: media_type, data: data}
    }
  end

  def to_tool_result_block(_), do: nil
end
