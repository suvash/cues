defmodule Cue.Models.Providers.Anthropic.Stream do
  @moduledoc """
  Maps Anthropic SSE events into internal stream events.
  """

  alias Cue.Models.Model
  alias Cue.Models.Response
  alias Cue.Models.Content.Text
  alias Cue.Models.Content.Thinking
  alias Cue.Models.Content.ToolCall

  defstruct model: nil, response: nil, blocks: %{}

  @type t :: %__MODULE__{
          model: Model.t(),
          response: Response.t(),
          blocks: map()
        }

  @known_stop_reasons %{
    "end_turn" => :end_turn,
    "max_tokens" => :max_tokens,
    "tool_use" => :tool_use,
    "stop_sequence" => :stop_sequence,
    "pause_turn" => :pause_turn,
    "refusal" => :refusal,
    "model_context_window_exceeded" => :model_context_window_exceeded
  }

  def new(%Model{} = model) do
    %__MODULE__{
      model: model,
      response: %Response{
        model: model.id,
        provider: model.provider,
        timestamp: System.system_time(:millisecond)
      },
      blocks: %{}
    }
  end

  def response(%__MODULE__{response: response}), do: response

  @spec handle_sse(t(), %{event: String.t() | nil, data: String.t()}) :: {t(), list()}
  def handle_sse(%__MODULE__{} = state, %{event: event, data: data}) do
    case decode(data) do
      {:ok, payload} ->
        handle_payload(state, event, payload)

      {:error, _reason} ->
        {state, []}
    end
  end

  defp handle_payload(state, "message_start", %{"message" => %{"usage" => usage}}) do
    response = update_usage(state.response, usage)
    {%{state | response: response}, [{:start, response}]}
  end

  defp handle_payload(state, "content_block_start", %{"index" => index, "content_block" => block}) do
    case block do
      %{"type" => "text"} ->
        blocks = Map.put(state.blocks, index, %{type: :text, content: %Text{text: ""}})
        {%{state | blocks: blocks}, [{:text_start, index, state.response}]}

      %{"type" => "thinking"} ->
        blocks =
          Map.put(state.blocks, index, %{
            type: :thinking,
            content: %Thinking{thinking: "", signature: ""}
          })

        {%{state | blocks: blocks}, [{:thinking_start, index, state.response}]}

      %{"type" => "tool_use", "id" => id, "name" => name} ->
        blocks =
          Map.put(state.blocks, index, %{
            type: :tool_call,
            partial_json: "",
            content: %ToolCall{id: id, name: name, arguments: %{}}
          })

        {%{state | blocks: blocks}, [{:toolcall_start, index, state.response}]}

      _ ->
        {state, []}
    end
  end

  defp handle_payload(state, "content_block_delta", %{
         "index" => index,
         "delta" => %{"type" => "text_delta", "text" => text}
       }) do
    blocks =
      Map.update!(state.blocks, index, fn block ->
        %{block | content: %{block.content | text: block.content.text <> text}}
      end)

    {%{state | blocks: blocks}, [{:text_delta, index, text, state.response}]}
  end

  defp handle_payload(state, "content_block_delta", %{
         "index" => index,
         "delta" => %{"type" => "thinking_delta", "thinking" => thinking}
       }) do
    blocks =
      Map.update!(state.blocks, index, fn block ->
        %{block | content: %{block.content | thinking: block.content.thinking <> thinking}}
      end)

    {%{state | blocks: blocks}, [{:thinking_delta, index, thinking, state.response}]}
  end

  defp handle_payload(state, "content_block_delta", %{
         "index" => index,
         "delta" => %{"type" => "signature_delta", "signature" => signature}
       }) do
    blocks =
      Map.update!(state.blocks, index, fn block ->
        %{
          block
          | content: %{block.content | signature: (block.content.signature || "") <> signature}
        }
      end)

    {%{state | blocks: blocks}, []}
  end

  defp handle_payload(state, "content_block_delta", %{
         "index" => index,
         "delta" => %{"type" => "input_json_delta", "partial_json" => partial_json}
       }) do
    block_state = state.blocks[index]
    new_partial = block_state.partial_json <> partial_json
    parsed = decode_partial_json(new_partial)

    blocks =
      Map.put(state.blocks, index, %{
        block_state
        | partial_json: new_partial,
          content: %{block_state.content | arguments: parsed}
      })

    {%{state | blocks: blocks}, [{:toolcall_delta, index, parsed, state.response}]}
  end

  defp handle_payload(state, "content_block_stop", %{"index" => index}) do
    case Map.get(state.blocks, index) do
      %{type: :text, content: %Text{} = content} ->
        response = %{state.response | content: state.response.content ++ [content]}
        blocks = Map.delete(state.blocks, index)

        {%{state | response: response, blocks: blocks},
         [{:text_end, index, content.text, response}]}

      %{type: :thinking, content: %Thinking{} = content} ->
        response = %{state.response | content: state.response.content ++ [content]}
        blocks = Map.delete(state.blocks, index)

        {%{state | response: response, blocks: blocks},
         [{:thinking_end, index, content.thinking, response}]}

      %{type: :tool_call, content: %ToolCall{} = content} ->
        response = %{state.response | content: state.response.content ++ [content]}
        blocks = Map.delete(state.blocks, index)

        {%{state | response: response, blocks: blocks},
         [{:toolcall_end, index, content, response}]}

      _ ->
        {state, []}
    end
  end

  defp handle_payload(state, "message_delta", %{"delta" => delta} = payload) do
    response =
      state.response
      |> update_stop_reason(delta)
      |> update_usage(Map.get(payload, "usage", %{}))

    {%{state | response: response}, []}
  end

  defp handle_payload(state, "message_stop", _payload) do
    {state, [{:done, state.response}]}
  end

  defp handle_payload(state, "error", %{"error" => %{"message" => message}}) do
    response = %{state.response | stop_reason: :error, error_message: message}
    {%{state | response: response}, [{:error, response}]}
  end

  defp handle_payload(state, "error", %{"message" => message}) do
    response = %{state.response | stop_reason: :error, error_message: message}
    {%{state | response: response}, [{:error, response}]}
  end

  defp handle_payload(state, "error", _payload) do
    response = %{state.response | stop_reason: :error, error_message: "unknown error"}
    {%{state | response: response}, [{:error, response}]}
  end

  defp handle_payload(state, _event, _payload), do: {state, []}

  defp decode(data) do
    Jason.decode(data)
  end

  defp decode_partial_json(partial_json) do
    case Jason.decode(partial_json) do
      {:ok, data} when is_map(data) -> data
      _ -> %{}
    end
  end

  defp update_stop_reason(%Response{} = response, %{"stop_reason" => reason}) do
    %{response | stop_reason: map_stop_reason(reason)}
  end

  defp update_stop_reason(response, _), do: response

  defp map_stop_reason(reason) when is_binary(reason) do
    Map.get(@known_stop_reasons, reason, :stop)
  end

  defp map_stop_reason(_), do: :stop

  defp update_usage(%Response{} = response, usage) do
    input = Map.get(usage, "input_tokens", response.usage.input)
    output = Map.get(usage, "output_tokens", response.usage.output)
    cache_read = Map.get(usage, "cache_read_input_tokens", response.usage.cache_read)
    cache_write = Map.get(usage, "cache_creation_input_tokens", response.usage.cache_write)
    total = input + output + cache_read + cache_write

    %{
      response
      | usage: %{
          input: input,
          output: output,
          cache_read: cache_read,
          cache_write: cache_write,
          total: total
        }
    }
  end
end
