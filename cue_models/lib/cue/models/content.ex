defprotocol Cue.Models.Content do
  @moduledoc """
  Protocol for converting content blocks into provider payloads.
  """

  @spec to_user_block(t()) :: map() | nil
  def to_user_block(content)

  @spec to_assistant_block(t()) :: map() | nil
  def to_assistant_block(content)

  @spec to_tool_result_block(t()) :: map() | nil
  def to_tool_result_block(content)
end
