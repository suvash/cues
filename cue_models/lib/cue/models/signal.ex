defmodule Cue.Models.Signal do
  @moduledoc """
  Simple cancellation signal for long-running operations.
  """

  defstruct atomics: nil

  @type t :: %__MODULE__{atomics: :atomics.atomics_ref()}

  def new do
    %__MODULE__{atomics: :atomics.new(1, [])}
  end

  def cancel(%__MODULE__{atomics: atomics}) do
    :atomics.put(atomics, 1, 1)
    :ok
  end

  def cancelled?(%__MODULE__{atomics: atomics}) do
    :atomics.get(atomics, 1) == 1
  end
end
