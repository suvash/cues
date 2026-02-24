defmodule Cue.Models.Providers.Anthropic.SSE do
  @moduledoc """
  Minimal SSE parser for Anthropic streaming.
  """

  defstruct buffer: ""

  @type event :: %{event: String.t() | nil, data: String.t()}
  @type t :: %__MODULE__{buffer: String.t()}

  def new do
    %__MODULE__{}
  end

  @spec feed(t(), String.t()) :: {[event()], t()}
  def feed(%__MODULE__{buffer: buffer} = state, chunk) when is_binary(chunk) do
    data = buffer <> chunk
    {events, rest} = split_events(data, [])
    {events, %__MODULE__{state | buffer: rest}}
  end

  defp split_events(data, acc) do
    case String.split(data, "\n\n", parts: 2) do
      [event_block, rest] ->
        case parse_event_block(event_block) do
          nil -> split_events(rest, acc)
          event -> split_events(rest, [event | acc])
        end

      [_incomplete] ->
        {Enum.reverse(acc), data}
    end
  end

  defp parse_event_block(block) do
    lines = String.split(block, "\n")

    {event, data_lines} =
      Enum.reduce(lines, {nil, []}, fn line, {event, data_lines} ->
        cond do
          String.starts_with?(line, ":") ->
            {event, data_lines}

          String.starts_with?(line, "event:") ->
            value = String.trim_leading(line, "event:") |> String.trim()
            {value, data_lines}

          String.starts_with?(line, "data:") ->
            value = String.trim_leading(line, "data:") |> String.trim_leading()
            {event, data_lines ++ [value]}

          true ->
            {event, data_lines}
        end
      end)

    data = Enum.join(data_lines, "\n")

    if is_nil(event) and data == "" do
      nil
    else
      %{event: event, data: data}
    end
  end
end
