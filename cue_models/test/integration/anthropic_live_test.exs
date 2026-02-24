defmodule Cue.Models.Integration.AnthropicLiveTest do
  use ExUnit.Case, async: false
  require Logger

  @moduletag :integration
  @moduletag :anthropic

  alias Cue.Models
  alias Cue.Models.Context
  alias Cue.Models.Message.User
  alias Cue.Models.Response

  defp with_retry(attempts, fun, backoff_ms \\ 500)
  defp with_retry(0, fun, _backoff_ms), do: fun.()

  defp with_retry(attempts, fun, backoff_ms) do
    try do
      fun.()
    rescue
      _e in RuntimeError ->
        Process.sleep(backoff_ms)
        with_retry(attempts - 1, fun, backoff_ms * 2)
    end
  end

  test "live anthropic streaming round trip" do
    api_key = System.fetch_env!("ANTHROPIC_API_KEY")
    start_supervised!({Finch, name: Cue.Models.Finch})
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    Logger.info("starting streaming round trip with #{model.id}")

    context = %Context{
      system_prompt: "You are a concise assistant.",
      messages: [
        %User{content: "Say 'ok' and nothing else."}
      ]
    }

    Logger.info("user prompt: #{hd(context.messages).content}")

    stream = Models.stream(model, context, api_key: api_key)
    events = Enum.to_list(stream)
    response = Cue.Models.Stream.result(stream)

    Logger.info("model response: #{Response.text(response)}")

    assert Enum.any?(events, fn event -> match?({:text_delta, _, _, _}, event) end)
    assert Enum.any?(events, fn event -> match?({:done, _}, event) end)
  end

  @tag timeout: 120_000
  test "live anthropic stream cancellation" do
    api_key = System.fetch_env!("ANTHROPIC_API_KEY")
    start_supervised!({Finch, name: Cue.Models.Finch})
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    Logger.info("starting stream cancellation with #{model.id}")

    context = %Context{
      system_prompt: "Stream a long response.",
      messages: [
        %User{content: "Write a long story."}
      ]
    }

    Logger.info("user prompt: #{hd(context.messages).content}")

    signal = Cue.Models.Signal.new()
    stream = Models.stream(model, context, api_key: api_key, signal: signal)

    Task.start(fn ->
      Process.sleep(500)
      Logger.info("cancelling stream")
      Cue.Models.Stream.cancel(stream, :cancelled)
    end)

    events = Enum.to_list(stream)

    assert Enum.any?(events, fn event -> match?({:error, _}, event) end)

    error_response =
      Enum.find_value(events, fn
        {:error, %{} = response} -> response
        _ -> nil
      end)

    assert error_response.stop_reason == :aborted
    assert error_response.error_message == "cancelled"
  end

  @tag timeout: 120_000
  test "live anthropic tool call round trip with bash tool" do
    api_key = System.fetch_env!("ANTHROPIC_API_KEY")
    start_supervised!({Finch, name: Cue.Models.Finch})
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    Logger.info("starting tool call round trip with #{model.id}")

    context = %Context{
      system_prompt: "Always call the bash tool with command 'date -u +%Y-%m-%dT%H:%M:%SZ'.",
      messages: [
        %User{content: "Run the tool now."}
      ],
      tools: [
        %Cue.Models.Tool{
          name: "bash",
          description: "Run a shell command",
          input_schema: %{
            "type" => "object",
            "properties" => %{"command" => %{"type" => "string"}},
            "required" => ["command"]
          }
        }
      ]
    }

    stream = Models.stream(model, context, api_key: api_key)
    events = Enum.to_list(stream)

    tool_call =
      Enum.find_value(events, fn
        {:toolcall_end, _index, call, _response} -> call
        _ -> nil
      end)

    assert tool_call != nil
    assert tool_call.name == "bash"

    command = tool_call.arguments["command"]
    assert is_binary(command)
    assert String.contains?(command, "date -u")

    Logger.info("tool command: #{command}")

    {output, 0} = System.cmd("bash", ["-lc", command])
    output = String.trim(output)

    Logger.info("tool output: #{output}")

    followup = %Context{
      system_prompt: context.system_prompt,
      tools: context.tools,
      messages:
        context.messages ++
          [
            %Cue.Models.Message.Assistant{
              content: [
                %Cue.Models.Content.ToolCall{
                  id: tool_call.id,
                  name: tool_call.name,
                  arguments: tool_call.arguments
                }
              ]
            },
            %Cue.Models.Message.ToolResult{
              tool_call_id: tool_call.id,
              tool_name: tool_call.name,
              content: output,
              is_error: false
            }
          ]
    }

    response =
      model
      |> Models.stream(followup, api_key: api_key)
      |> Cue.Models.Stream.result()

    Logger.info("followup response stop_reason=#{response.stop_reason}")

    assert String.contains?(Response.text(response), output)
  end

  @tag timeout: 120_000
  test "live anthropic adaptive thinking stream" do
    api_key = System.fetch_env!("ANTHROPIC_API_KEY")
    start_supervised!({Finch, name: Cue.Models.Finch})
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    Logger.info("starting adaptive thinking stream with #{model.id}")

    context = %Context{
      system_prompt: "Use adaptive thinking and show your thinking.",
      messages: [
        %User{content: "Compute 27 * 43 and explain briefly."}
      ]
    }

    Logger.info("user prompt: #{hd(context.messages).content}")

    stream =
      Models.stream(model, context,
        api_key: api_key,
        adaptive_thinking: true,
        effort: :high
      )

    events = Enum.to_list(stream)
    response = Cue.Models.Stream.result(stream)

    Logger.info("thinking: #{inspect(Response.thinking(response))}")
    Logger.info("model response: #{Response.text(response)}")

    assert Response.thinking(response) != []
    assert Response.text(response) != ""
    assert Enum.any?(events, fn event -> match?({:thinking_delta, _, _, _}, event) end)
    assert Enum.any?(events, fn event -> match?({:thinking_end, _, _, _}, event) end)
    assert Enum.any?(events, fn event -> match?({:done, _}, event) end)
  end

  @tag timeout: 120_000
  test "live anthropic structured outputs streaming" do
    api_key = System.fetch_env!("ANTHROPIC_API_KEY")
    start_supervised!({Finch, name: Cue.Models.Finch})
    model = Models.get!(:anthropic, "claude-opus-4-6")

    Logger.info("starting structured output streaming with #{model.id}")

    schema = %{
      "type" => "object",
      "properties" => %{
        "name" => %{"type" => "string"},
        "email" => %{"type" => "string"},
        "plan_interest" => %{"type" => "string"},
        "demo_requested" => %{"type" => "boolean"}
      },
      "required" => ["name", "email", "plan_interest", "demo_requested"],
      "additionalProperties" => false
    }

    context = %Context{
      messages: [
        %User{
          content:
            "Extract the key information from this email: John Smith (john@example.com) is interested in our Enterprise plan and wants to schedule a demo for next Tuesday at 2pm."
        }
      ]
    }

    Logger.info("user prompt: #{hd(context.messages).content}")

    response =
      with_retry(3, fn ->
        stream =
          Models.stream(model, context,
            api_key: api_key,
            output_format: %{type: :json_schema, schema: schema}
          )

        Enum.to_list(stream)
        Cue.Models.Stream.result(stream)
      end)

    text = Response.text(response)

    assert text != ""
    assert {:ok, result} = Jason.decode(text)
    Logger.info("parsed output: #{inspect(result)}")
    assert result["name"] == "John Smith"
    assert result["email"] == "john@example.com"
    assert result["plan_interest"] == "Enterprise"
    assert result["demo_requested"] == true
  end
end
