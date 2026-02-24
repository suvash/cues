defmodule Cue.Models.Response do
  @moduledoc """
  Model response emitted by providers.
  """

  alias Cue.Models.Content.Text
  alias Cue.Models.Content.Thinking
  alias Cue.Models.Content.ToolCall

  defstruct role: :assistant,
            content: [],
            usage: %{input: 0, output: 0, cache_read: 0, cache_write: 0, total: 0},
            stop_reason: :stop,
            error_message: nil,
            model: nil,
            provider: nil,
            timestamp: nil

  @type t :: %__MODULE__{
          role: :assistant,
          content: list(),
          usage: %{
            input: non_neg_integer,
            output: non_neg_integer,
            cache_read: non_neg_integer,
            cache_write: non_neg_integer,
            total: non_neg_integer
          },
          stop_reason:
            :end_turn
            | :max_tokens
            | :tool_use
            | :stop_sequence
            | :pause_turn
            | :refusal
            | :model_context_window_exceeded
            | :stop
            | :error
            | :aborted,
          error_message: String.t() | nil,
          model: String.t() | nil,
          provider: atom() | nil,
          timestamp: integer() | nil
        }

  @spec text(t()) :: String.t()
  def text(%__MODULE__{content: content}) do
    content
    |> Enum.flat_map(fn
      %Text{text: t} -> [t]
      _ -> []
    end)
    |> Enum.join()
  end

  @spec tool_calls(t()) :: [ToolCall.t()]
  def tool_calls(%__MODULE__{content: content}) do
    Enum.filter(content, &match?(%ToolCall{}, &1))
  end

  @spec thinking(t()) :: [Thinking.t()]
  def thinking(%__MODULE__{content: content}) do
    Enum.filter(content, &match?(%Thinking{}, &1))
  end
end
