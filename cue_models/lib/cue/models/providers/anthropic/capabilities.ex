defmodule Cue.Models.Providers.Anthropic.Capabilities do
  @moduledoc """
  Anthropic-specific capabilities.
  """

  defstruct adaptive_thinking: false,
            effort_levels: [],
            max_effort: nil,
            structured_outputs: false

  @type t :: %__MODULE__{
          adaptive_thinking: boolean(),
          effort_levels: list(),
          max_effort: atom() | nil,
          structured_outputs: boolean()
        }
end
