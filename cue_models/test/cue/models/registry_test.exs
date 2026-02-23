defmodule Cue.Models.RegistryTest do
  use ExUnit.Case, async: true

  alias Cue.Models.Registry
  alias Cue.Models.Model

  test "providers/0 returns anthropic" do
    assert Registry.providers() == [:anthropic]
  end

  test "models/1 returns all anthropic models" do
    models = Registry.models(:anthropic)
    ids = Enum.map(models, & &1.id) |> Enum.sort()

    assert ids == [
             "claude-haiku-4-5-20251001",
             "claude-opus-4-6",
             "claude-sonnet-4-6"
           ]
  end

  test "get/2 returns the model struct" do
    model = Registry.get(:anthropic, "claude-opus-4-6")

    assert %Model{} = model
    assert model.provider == :anthropic
    assert model.id == "claude-opus-4-6"
  end

  test "get/2 returns nil for unknown provider or model" do
    assert Registry.get(:unknown, "claude-opus-4-6") == nil
    assert Registry.get(:anthropic, "missing-model") == nil
  end
end
