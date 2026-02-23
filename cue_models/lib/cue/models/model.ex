defmodule Cue.Models.Model do
  @moduledoc """
  Model metadata used by Cue.Models providers.
  """

  @type input_type :: :text | :image
  @type provider :: :anthropic
  @type api :: :anthropic_messages

  @enforce_keys [
    :provider,
    :id,
    :name,
    :api,
    :base_url,
    :context_window,
    :max_output_tokens,
    :capabilities,
    :provider_capabilities
  ]
  defstruct [
    :provider,
    :id,
    :name,
    :api,
    :base_url,
    :context_window,
    :max_output_tokens,
    :capabilities,
    :provider_capabilities
  ]

  @type t :: %__MODULE__{
          provider: provider,
          id: String.t(),
          name: String.t(),
          api: api,
          base_url: String.t(),
          context_window: pos_integer,
          max_output_tokens: pos_integer,
          capabilities: Cue.Models.Capabilities.t(),
          provider_capabilities: struct() | nil
        }
end
