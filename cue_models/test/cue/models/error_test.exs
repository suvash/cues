defmodule Cue.Models.ErrorTest do
  use ExUnit.Case, async: true

  alias Cue.Models.Error

  test "from_response/1 maps error responses" do
    response = %Cue.Models.Response{stop_reason: :error, error_message: "bad request"}

    error = Error.from_response(response)

    assert error.type == :error
    assert error.message == "bad request"
    assert error.response == response
  end

  test "from_response/1 uses default message when missing" do
    response = %Cue.Models.Response{stop_reason: :aborted, error_message: nil}

    error = Error.from_response(response)

    assert error.type == :aborted
    assert error.message == "request failed"
  end
end
