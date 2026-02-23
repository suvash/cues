defmodule Cue.Models.Tool do
  @moduledoc """
  Tool definition for model tool use.
  """

  defstruct name: nil, description: nil, input_schema: %{}, strict: false

  @type t :: %__MODULE__{
          name: String.t(),
          description: String.t(),
          input_schema: map(),
          strict: boolean()
        }
end
