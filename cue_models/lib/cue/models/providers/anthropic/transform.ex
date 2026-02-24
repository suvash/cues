defmodule Cue.Models.Providers.Anthropic.Transform do
  @moduledoc """
  Transforms Cue.Models context into Anthropic request parameters.
  """

  alias Cue.Models.Context
  alias Cue.Models.Content
  alias Cue.Models.Content.ToolCall
  alias Cue.Models.Message.Assistant
  alias Cue.Models.Message.ToolResult
  alias Cue.Models.Message.User
  alias Cue.Models.Providers.Anthropic.ToolResultGroup
  alias Cue.Models.Tool
  alias Cue.Models.Model

  @spec context_to_params(Model.t(), Context.t(), keyword()) :: map()
  def context_to_params(%Model{} = model, %Context{} = context, opts) do
    params = %{
      model: model.id,
      stream: true,
      max_tokens: Keyword.get(opts, :max_output_tokens, model.max_output_tokens),
      messages: build_messages(context)
    }

    params
    |> maybe_put_tools(context.tools, opts)
    |> maybe_put_adaptive_thinking(model, opts)
    |> maybe_put_system(context)
    |> maybe_put_output_format(model, opts)
  end

  defp build_system(%Context{system_prompt: nil}), do: nil

  defp build_system(%Context{system_prompt: prompt}) when is_binary(prompt) do
    [%{type: "text", text: prompt}]
  end

  defp build_messages(%Context{messages: messages}) do
    messages
    |> group_tool_results([])
    |> Enum.flat_map(&convert_message/1)
  end

  defp group_tool_results([], acc), do: Enum.reverse(acc)

  defp group_tool_results([%ToolResult{} = first | rest], acc) do
    {group, remaining} = Enum.split_while(rest, &match?(%ToolResult{}, &1))
    group_tool_results(remaining, [%ToolResultGroup{results: [first | group]} | acc])
  end

  defp group_tool_results([message | rest], acc) do
    group_tool_results(rest, [message | acc])
  end

  defp convert_message(%User{content: content}) when is_binary(content) do
    if String.trim(content) == "" do
      []
    else
      [%{role: "user", content: content}]
    end
  end

  defp convert_message(%User{content: content}) when is_list(content) do
    blocks = Enum.flat_map(content, &convert_user_block/1)

    if blocks == [] do
      []
    else
      [%{role: "user", content: blocks}]
    end
  end

  defp convert_message(%Assistant{content: content}) when is_binary(content) do
    if String.trim(content) == "" do
      []
    else
      [%{role: "assistant", content: [%{type: "text", text: content}]}]
    end
  end

  defp convert_message(%Assistant{content: content}) when is_list(content) do
    blocks = Enum.flat_map(content, &convert_assistant_block/1)

    if blocks == [] do
      []
    else
      [%{role: "assistant", content: blocks}]
    end
  end

  defp convert_message(%ToolResultGroup{results: results}) do
    blocks =
      results
      |> Enum.flat_map(&tool_result_block/1)

    if blocks == [] do
      []
    else
      [
        %{
          role: "user",
          content: blocks
        }
      ]
    end
  end

  defp convert_message(_unknown), do: []

  defp convert_user_block(block) do
    block
    |> Content.to_user_block()
    |> wrap_block()
  end

  defp convert_assistant_block(block) do
    block
    |> Content.to_assistant_block()
    |> wrap_block()
  end

  defp convert_tool_result_block(block) do
    block
    |> Content.to_tool_result_block()
    |> wrap_block()
  end

  defp tool_result_block(%ToolResult{content: content} = result) when is_binary(content) do
    if String.trim(content) == "" do
      []
    else
      [
        %{
          type: "tool_result",
          tool_use_id: ToolCall.normalize_id(result.tool_call_id),
          content: content,
          is_error: result.is_error
        }
      ]
    end
  end

  defp tool_result_block(%ToolResult{content: content} = result) when is_list(content) do
    blocks = Enum.flat_map(content, &convert_tool_result_block/1)

    if blocks == [] do
      []
    else
      [
        %{
          type: "tool_result",
          tool_use_id: ToolCall.normalize_id(result.tool_call_id),
          content: blocks,
          is_error: result.is_error
        }
      ]
    end
  end

  defp tool_result_block(_unknown), do: []

  defp wrap_block(nil), do: []
  defp wrap_block(block), do: [block]

  defp maybe_put_tools(params, tools, opts) when is_list(tools) do
    strict_tools = Keyword.get(opts, :strict_tools, false)

    case Enum.flat_map(tools, &convert_tool(&1, strict_tools)) do
      [] -> params
      converted -> Map.put(params, :tools, converted)
    end
  end

  defp maybe_put_tools(params, _, _), do: params

  defp convert_tool(
         %Tool{name: name, description: description, input_schema: input_schema, strict: strict},
         strict_tools
       )
       when is_binary(name) and is_binary(description) and is_map(input_schema) do
    tool = %{
      name: name,
      description: description,
      input_schema: input_schema
    }

    tool =
      if strict_tools || strict do
        Map.put(tool, :strict, true)
      else
        tool
      end

    [tool]
  end

  defp convert_tool(_unknown, _strict_tools), do: []

  defp maybe_put_adaptive_thinking(params, model, opts) do
    case Keyword.get(opts, :adaptive_thinking, false) do
      true ->
        ensure_adaptive_thinking_supported!(model)

        params
        |> Map.put(:thinking, %{type: "adaptive"})
        |> maybe_put_effort(model, opts)

      _ ->
        params
    end
  end

  defp ensure_adaptive_thinking_supported!(%Model{} = model) do
    caps = model.provider_capabilities

    if is_struct(caps) and Map.get(caps, :adaptive_thinking, false) == true do
      :ok
    else
      raise ArgumentError, "adaptive thinking is not supported for #{model.name}"
    end
  end

  defp maybe_put_output_format(params, model, opts) do
    case Keyword.get(opts, :output_format) do
      nil ->
        params

      %{type: :json_schema, schema: schema} when is_map(schema) ->
        ensure_structured_outputs_supported!(model)
        merge_output_config(params, %{format: %{type: "json_schema", schema: schema}})

      %{type: "json_schema", schema: schema} when is_map(schema) ->
        ensure_structured_outputs_supported!(model)
        merge_output_config(params, %{format: %{type: "json_schema", schema: schema}})

      _ ->
        params
    end
  end

  defp ensure_structured_outputs_supported!(%Model{} = model) do
    if supports_structured_outputs?(model) do
      :ok
    else
      raise ArgumentError, "structured outputs are not supported for model #{model.id}"
    end
  end

  defp supports_structured_outputs?(%Model{provider_capabilities: caps}) do
    is_struct(caps) and Map.get(caps, :structured_outputs, false) == true
  end

  defp maybe_put_effort(params, model, opts) do
    case Keyword.get(opts, :effort) do
      nil ->
        params

      :max ->
        ensure_max_effort_supported!(model)
        merge_output_config(params, %{effort: "max"})

      effort when effort in [:low, :medium, :high] ->
        if supports_effort?(model) do
          merge_output_config(params, %{effort: Atom.to_string(effort)})
        else
          params
        end

      _ ->
        params
    end
  end

  defp supports_effort?(%Model{provider_capabilities: caps}) do
    is_struct(caps) and Map.get(caps, :effort_levels, []) != []
  end

  defp ensure_max_effort_supported!(%Model{} = model) do
    caps = model.provider_capabilities

    if is_struct(caps) and Map.get(caps, :max_effort) == :max do
      :ok
    else
      raise ArgumentError, "effort :max is not supported for #{model.name}"
    end
  end

  defp merge_output_config(params, new_config) do
    existing = Map.get(params, :output_config, %{})
    Map.put(params, :output_config, Map.merge(existing, new_config))
  end

  defp maybe_put_system(params, %Context{} = context) do
    case build_system(context) do
      nil -> params
      system -> Map.put(params, :system, system)
    end
  end
end
