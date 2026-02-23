defmodule Cue.Models.Providers.Anthropic do
  @moduledoc """
  Anthropic provider implementation.
  """

  use Cue.Models.Provider

  alias Cue.Models.Stream
  alias Cue.Models.Provider
  alias Cue.Models.Providers.Anthropic.SSE
  alias Cue.Models.Providers.Anthropic.Transform
  alias Cue.Models.Providers.Anthropic.Stream, as: AnthropicStream

  @default_version "2023-06-01"

  @impl true
  def stream(model, context, opts) do
    http_client = Provider.http_client(opts)
    api_key = Keyword.fetch!(opts, :api_key)
    base_url = Keyword.get(opts, :base_url, model.base_url)
    url = base_url <> "/v1/messages"

    headers = build_headers(api_key, opts)
    params = Transform.context_to_params(model, context, opts)
    body = Jason.encode!(params)

    signal = Keyword.get(opts, :signal)
    stream = Stream.new(signal: signal)

    spawn_link(fn ->
      sse_state = SSE.new()
      mapper_state = AnthropicStream.new(model)

      try do
        http_client.stream(url, headers, body, opts)
        |> Enum.reduce_while({sse_state, mapper_state, false}, fn chunk,
                                                                  {sse_state, mapper_state,
                                                                   finished} ->
          case chunk do
            {:status, status} when status != 200 ->
              response = AnthropicStream.response(mapper_state)

              Stream.push(
                stream,
                {:error,
                 %{response | stop_reason: :error, error_message: "HTTP status #{status}"}}
              )

              {:halt, {sse_state, mapper_state, true}}

            data when is_binary(data) ->
              handle_data_chunk(data, signal, sse_state, mapper_state, stream, finished)

            {:data, data} ->
              handle_data_chunk(data, signal, sse_state, mapper_state, stream, finished)

            _ ->
              {:cont, {sse_state, mapper_state, finished}}
          end
        end)
      rescue
        error ->
          response = AnthropicStream.response(mapper_state)

          Stream.push(
            stream,
            {:error, %{response | stop_reason: :error, error_message: Exception.message(error)}}
          )
      end

      :ok
    end)

    stream
  end

  defp handle_data_chunk(data, signal, sse_state, mapper_state, stream, finished) do
    if signal && Cue.Models.Signal.cancelled?(signal) do
      response = AnthropicStream.response(mapper_state)

      Stream.push(
        stream,
        {:error, %{response | stop_reason: :aborted, error_message: "cancelled"}}
      )

      {:halt, {sse_state, mapper_state, true}}
    else
      {events, sse_state} = SSE.feed(sse_state, data)

      {mapper_state, finished} =
        Enum.reduce(events, {mapper_state, finished}, fn event, {mapper_state, finished} ->
          {mapper_state, emitted} = AnthropicStream.handle_sse(mapper_state, event)
          finished = emit_stream_events(emitted, stream, finished)
          {mapper_state, finished}
        end)

      {:cont, {sse_state, mapper_state, finished}}
    end
  end

  defp build_headers(api_key, opts) do
    base_headers = [
      {"content-type", "application/json"},
      {"accept", "text/event-stream"},
      {"anthropic-version", @default_version},
      {"x-api-key", api_key}
    ]

    beta =
      case Keyword.get(opts, :beta) do
        nil -> []
        [] -> []
        list when is_list(list) -> [{"anthropic-beta", Enum.join(list, ",")}]
      end

    base_headers ++ beta
  end

  defp emit_stream_events(emitted, stream, finished) do
    Enum.reduce(emitted, finished, fn event, finished ->
      Stream.push(stream, event)

      case {event, finished} do
        {{:done, _response}, false} -> true
        {{:error, _error}, false} -> true
        _ -> finished
      end
    end)
  end
end
