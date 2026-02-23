defmodule Cue.Models.Context do
  @moduledoc """
  Request context passed to providers.
  """

  defstruct system_prompt: nil, messages: [], tools: []

  @type t :: %__MODULE__{
          system_prompt: String.t() | nil,
          messages: list(),
          tools: list()
        }
end
