defmodule Cue.Models.Error do
  @moduledoc """
  Normalized error struct for stream failures.
  """

  defexception [:type, :message, :response]

  @type t :: %__MODULE__{
          type: atom(),
          message: String.t(),
          response: Cue.Models.Response.t() | nil
        }

  @spec from_response(Cue.Models.Response.t()) :: t()
  def from_response(%Cue.Models.Response{} = response) do
    %__MODULE__{
      type: response.stop_reason || :error,
      message: response.error_message || "request failed",
      response: response
    }
  end
end
