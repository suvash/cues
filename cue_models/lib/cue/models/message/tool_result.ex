defmodule Cue.Models.Message.ToolResult do
  @moduledoc """
  Tool result message.
  """

  defstruct tool_call_id: nil, tool_name: nil, content: nil, is_error: false

  @type t :: %__MODULE__{
          tool_call_id: String.t(),
          tool_name: String.t(),
          content: String.t() | list(),
          is_error: boolean()
        }
end
