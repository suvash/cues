defmodule Cue.Models.HTTPClient.FinchTest do
  use ExUnit.Case, async: true

  test "finch adapter exports stream" do
    assert Code.ensure_loaded?(Cue.Models.HTTPClient.Finch)
    assert function_exported?(Cue.Models.HTTPClient.Finch, :stream, 4)
  end
end
