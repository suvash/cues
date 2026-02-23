defmodule Cue.Models do
  @moduledoc """
  Public API for model lookup.
  """

  alias Cue.Models.Registry
  alias Cue.Models.Model
  alias Cue.Models.Options

  @type stream_result :: Cue.Models.Stream.t()

  @spec get(Model.provider(), String.t()) :: Model.t() | nil
  def get(provider, model_id) do
    Registry.get(provider, model_id)
  end

  @spec get!(Model.provider(), String.t()) :: Model.t()
  def get!(provider, model_id) do
    case get(provider, model_id) do
      %Model{} = model ->
        model

      nil ->
        if provider in providers() do
          raise ArgumentError,
                "unknown model #{inspect(model_id)} for provider #{inspect(provider)}"
        else
          raise ArgumentError, "unknown provider #{inspect(provider)}"
        end
    end
  end

  @spec providers() :: [Model.provider()]
  def providers do
    Registry.providers()
  end

  @spec models(Model.provider()) :: [Model.t()]
  def models(provider) do
    Registry.models(provider)
  end

  @spec default(Model.provider()) :: Model.t()
  def default(:anthropic) do
    get!(:anthropic, "claude-sonnet-4-6")
  end

  def default(provider) do
    raise ArgumentError, "no default for provider #{inspect(provider)}"
  end

  @spec supports_input?(Model.t(), Model.input_type()) :: boolean
  def supports_input?(%Model{} = model, input_type) do
    input_type in model.capabilities.input
  end

  @spec reasoning?(Model.t()) :: boolean
  def reasoning?(%Model{} = model) do
    model.capabilities.reasoning == true
  end

  @spec supports?(Model.t(), atom()) :: boolean
  def supports?(%Model{} = model, capability) when is_atom(capability) do
    Map.get(Map.from_struct(model.capabilities), capability, false) == true
  end

  @spec provider_capabilities(Model.t()) :: struct() | nil
  def provider_capabilities(%Model{} = model) do
    model.provider_capabilities
  end

  @spec stream(Model.t(), Cue.Models.Context.t(), keyword()) :: stream_result()
  def stream(%Model{provider: :anthropic} = model, %Cue.Models.Context{} = context, opts) do
    Options.validate!(opts)
    Cue.Models.Providers.Anthropic.stream(model, context, opts)
  end
end
