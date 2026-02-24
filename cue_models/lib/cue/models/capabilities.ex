defmodule Cue.Models.Capabilities do
  @moduledoc """
  Cross-provider capabilities.
  """

  defstruct tool_calling: false,
            streaming_tool_args: false,
            reasoning: false,
            input: [:text]

  @type t :: %__MODULE__{
          tool_calling: boolean(),
          streaming_tool_args: boolean(),
          reasoning: boolean(),
          input: list()
        }
end
