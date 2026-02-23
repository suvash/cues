defmodule Cue.Models.Message.User do
  @moduledoc """
  User message.
  """

  defstruct content: nil

  @type t :: %__MODULE__{
          content: String.t() | list()
        }
end
