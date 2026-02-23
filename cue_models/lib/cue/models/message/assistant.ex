defmodule Cue.Models.Message.Assistant do
  @moduledoc """
  Assistant message.
  """

  defstruct content: nil

  @type t :: %__MODULE__{
          content: String.t() | list()
        }
end
