defmodule Cue.Models.Registry do
  @moduledoc """
  Minimal model registry for supported providers.
  """

  alias Cue.Models.Model

  @anthropic_base_url "https://api.anthropic.com"

  @anthropic_models %{
    "claude-opus-4-6" => %Model{
      provider: :anthropic,
      id: "claude-opus-4-6",
      name: "Claude Opus 4.6",
      api: :anthropic_messages,
      base_url: @anthropic_base_url,
      context_window: 200_000,
      max_output_tokens: 128_000,
      capabilities: %Cue.Models.Capabilities{
        tool_calling: true,
        streaming_tool_args: true,
        reasoning: true,
        input: [:text, :image]
      },
      provider_capabilities: %Cue.Models.Providers.Anthropic.Capabilities{
        adaptive_thinking: true,
        effort_levels: [:low, :medium, :high, :max],
        max_effort: :max,
        structured_outputs: true
      }
    },
    "claude-sonnet-4-6" => %Model{
      provider: :anthropic,
      id: "claude-sonnet-4-6",
      name: "Claude Sonnet 4.6",
      api: :anthropic_messages,
      base_url: @anthropic_base_url,
      context_window: 200_000,
      max_output_tokens: 64_000,
      capabilities: %Cue.Models.Capabilities{
        tool_calling: true,
        streaming_tool_args: true,
        reasoning: true,
        input: [:text, :image]
      },
      provider_capabilities: %Cue.Models.Providers.Anthropic.Capabilities{
        adaptive_thinking: true,
        effort_levels: [:low, :medium, :high],
        max_effort: :high,
        structured_outputs: false
      }
    },
    "claude-haiku-4-5-20251001" => %Model{
      provider: :anthropic,
      id: "claude-haiku-4-5-20251001",
      name: "Claude Haiku 4.5",
      api: :anthropic_messages,
      base_url: @anthropic_base_url,
      context_window: 200_000,
      max_output_tokens: 64_000,
      capabilities: %Cue.Models.Capabilities{
        tool_calling: true,
        streaming_tool_args: true,
        reasoning: false,
        input: [:text, :image]
      },
      provider_capabilities: %Cue.Models.Providers.Anthropic.Capabilities{
        adaptive_thinking: false,
        effort_levels: [],
        max_effort: nil,
        structured_outputs: true
      }
    }
  }

  @registry %{
    anthropic: @anthropic_models
  }

  @spec get(Model.provider(), String.t()) :: Model.t() | nil
  def get(provider, model_id) do
    provider_models = Map.get(@registry, provider, %{})
    Map.get(provider_models, model_id)
  end

  @spec providers() :: [Model.provider()]
  def providers do
    Map.keys(@registry)
  end

  @spec models(Model.provider()) :: [Model.t()]
  def models(provider) do
    provider_models = Map.get(@registry, provider, %{})
    Map.values(provider_models)
  end
end
