defmodule Cue.Models.Options do
  @moduledoc """
  Option validation for the public API.
  """

  @schema [
    api_key: [type: :string, required: true],
    base_url: [type: :string],
    http_client: [type: :atom],
    beta: [type: {:list, :string}],
    signal: [type: :any],
    adaptive_thinking: [type: :boolean],
    effort: [type: {:in, [:low, :medium, :high, :max]}],
    max_output_tokens: [type: :non_neg_integer],
    output_format: [type: :map],
    strict_tools: [type: :boolean],
    finch: [type: :atom]
  ]

  @schema_keys Keyword.keys(@schema)

  @spec validate!(keyword()) :: keyword()
  def validate!(opts) do
    unknown = opts |> Keyword.keys() |> Enum.uniq() |> Kernel.--(@schema_keys)

    if unknown != [] do
      raise ArgumentError, "unknown option(s): #{Enum.map_join(unknown, ", ", &inspect/1)}"
    end

    NimbleOptions.validate!(opts, @schema)

    opts
  end
end
