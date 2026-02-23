defmodule Cue.Models.Provider do
  @moduledoc """
  Provider behaviour for model completion and streaming.
  """

  @callback stream(model :: Cue.Models.Model.t(), context :: map(), opts :: keyword()) ::
              Cue.Models.Stream.t()

  defmacro __using__(_opts) do
    quote do
      @behaviour Cue.Models.Provider
    end
  end

  @spec http_client(keyword()) :: module()
  def http_client(opts) do
    Keyword.get(opts, :http_client) ||
      Application.get_env(:cue_models, :http_client, Cue.Models.HTTPClient.Finch)
  end
end
