defmodule Cue.Models.HTTPClient do
  @moduledoc """
  HTTP client behaviour for providers.
  """

  @typedoc """
  Optional cancellation signal. Implementations may stop streaming when cancelled.
  """
  @type signal :: Cue.Models.Signal.t() | nil

  @callback stream(
              url :: String.t(),
              headers :: [{String.t(), String.t()}],
              body :: iodata(),
              opts :: keyword()
            ) :: Enumerable.t()
end
