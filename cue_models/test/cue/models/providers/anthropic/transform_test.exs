defmodule Cue.Models.Providers.Anthropic.TransformTest do
  use ExUnit.Case, async: true

  alias Cue.Models
  alias Cue.Models.Context
  alias Cue.Models.Message.User
  alias Cue.Models.Providers.Anthropic.Transform

  test "context_to_params/3 builds basic request payload" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      system_prompt: "You are a test system.",
      messages: [
        %User{content: "Hello!"}
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.model == "claude-sonnet-4-6"
    assert params.stream == true
    assert params.system == [%{type: "text", text: "You are a test system."}]
    assert params.messages == [%{role: "user", content: "Hello!"}]
  end

  test "context_to_params/3 drops empty user messages" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "   "}
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == []
  end

  test "context_to_params/3 omits system when not provided" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello!"}
      ]
    }

    params = Transform.context_to_params(model, context, [])

    refute Map.has_key?(params, :system)
  end

  test "context_to_params/3 preserves user message order" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "First"},
        %User{content: "Second"}
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [
             %{role: "user", content: "First"},
             %{role: "user", content: "Second"}
           ]
  end

  test "context_to_params/3 ignores unknown message types" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello!"},
        %{role: :assistant, content: "ignored"}
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [%{role: "user", content: "Hello!"}]
  end

  test "context_to_params/3 includes max_tokens when provided" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello!"}
      ]
    }

    params = Transform.context_to_params(model, context, max_output_tokens: 512)

    assert params.max_tokens == 512
  end

  test "context_to_params/3 converts assistant text messages" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello!"},
        %Cue.Models.Message.Assistant{content: "Hi there."}
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [
             %{role: "user", content: "Hello!"},
             %{role: "assistant", content: [%{type: "text", text: "Hi there."}]}
           ]
  end

  test "context_to_params/3 converts tool results" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %Cue.Models.Message.ToolResult{
          tool_call_id: "tool_123",
          tool_name: "get_weather",
          content: "Sunny",
          is_error: false
        }
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [
             %{
               role: "user",
               content: [
                 %{
                   type: "tool_result",
                   tool_use_id: "tool_123",
                   content: "Sunny",
                   is_error: false
                 }
               ]
             }
           ]
  end

  test "context_to_params/3 converts tool results with content blocks" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %Cue.Models.Message.ToolResult{
          tool_call_id: "tool_456",
          tool_name: "render_chart",
          content: [
            %Cue.Models.Content.Text{text: "Chart"},
            %Cue.Models.Content.Image{data: "BASE64", media_type: "image/png"}
          ],
          is_error: false
        }
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [
             %{
               role: "user",
               content: [
                 %{
                   type: "tool_result",
                   tool_use_id: "tool_456",
                   content: [
                     %{type: "text", text: "Chart"},
                     %{
                       type: "image",
                       source: %{
                         type: "base64",
                         media_type: "image/png",
                         data: "BASE64"
                       }
                     }
                   ],
                   is_error: false
                 }
               ]
             }
           ]
  end

  test "context_to_params/3 groups consecutive tool results into one user message" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %Cue.Models.Message.ToolResult{
          tool_call_id: "tool_1",
          tool_name: "first",
          content: "One",
          is_error: false
        },
        %Cue.Models.Message.ToolResult{
          tool_call_id: "tool_2",
          tool_name: "second",
          content: "Two",
          is_error: false
        }
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [
             %{
               role: "user",
               content: [
                 %{
                   type: "tool_result",
                   tool_use_id: "tool_1",
                   content: "One",
                   is_error: false
                 },
                 %{
                   type: "tool_result",
                   tool_use_id: "tool_2",
                   content: "Two",
                   is_error: false
                 }
               ]
             }
           ]
  end

  test "context_to_params/3 places tool results before trailing user text" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %Cue.Models.Message.ToolResult{
          tool_call_id: "tool_1",
          tool_name: "first",
          content: "One",
          is_error: false
        },
        %User{content: "After tool"}
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [
             %{
               role: "user",
               content: [
                 %{
                   type: "tool_result",
                   tool_use_id: "tool_1",
                   content: "One",
                   is_error: false
                 }
               ]
             },
             %{
               role: "user",
               content: "After tool"
             }
           ]
  end

  test "context_to_params/3 converts user content blocks" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{
          content: [
            %Cue.Models.Content.Text{text: "Hello"},
            %Cue.Models.Content.Text{text: "World"}
          ]
        }
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [
             %{
               role: "user",
               content: [
                 %{type: "text", text: "Hello"},
                 %{type: "text", text: "World"}
               ]
             }
           ]
  end

  test "context_to_params/3 converts assistant thinking blocks" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %Cue.Models.Message.Assistant{
          content: [
            %Cue.Models.Content.Thinking{thinking: "Step 1", signature: "sig"}
          ]
        }
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [
             %{
               role: "assistant",
               content: [
                 %{type: "thinking", thinking: "Step 1", signature: "sig"}
               ]
             }
           ]
  end

  test "context_to_params/3 converts user image blocks" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{
          content: [
            %Cue.Models.Content.Image{
              data: "BASE64",
              media_type: "image/png"
            }
          ]
        }
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [
             %{
               role: "user",
               content: [
                 %{
                   type: "image",
                   source: %{
                     type: "base64",
                     media_type: "image/png",
                     data: "BASE64"
                   }
                 }
               ]
             }
           ]
  end

  test "context_to_params/3 converts assistant tool call blocks" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %Cue.Models.Message.Assistant{
          content: [
            %Cue.Models.Content.ToolCall{
              id: "tool_1",
              name: "get_weather",
              arguments: %{"location" => "Paris"}
            }
          ]
        }
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [
             %{
               role: "assistant",
               content: [
                 %{
                   type: "tool_use",
                   id: "tool_1",
                   name: "get_weather",
                   input: %{"location" => "Paris"}
                 }
               ]
             }
           ]
  end

  test "context_to_params/3 normalizes tool call ids" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %Cue.Models.Message.Assistant{
          content: [
            %Cue.Models.Content.ToolCall{
              id: "tool|bad id with spaces",
              name: "get_weather",
              arguments: %{"location" => "Paris"}
            }
          ]
        },
        %Cue.Models.Message.ToolResult{
          tool_call_id: "tool|bad id with spaces",
          tool_name: "get_weather",
          content: "Sunny",
          is_error: false
        }
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.messages == [
             %{
               role: "assistant",
               content: [
                 %{
                   type: "tool_use",
                   id: "tool_bad_id_with_spaces",
                   name: "get_weather",
                   input: %{"location" => "Paris"}
                 }
               ]
             },
             %{
               role: "user",
               content: [
                 %{
                   type: "tool_result",
                   tool_use_id: "tool_bad_id_with_spaces",
                   content: "Sunny",
                   is_error: false
                 }
               ]
             }
           ]
  end

  test "context_to_params/3 converts tool definitions" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello!"}
      ],
      tools: [
        %Cue.Models.Tool{
          name: "get_weather",
          description: "Get weather",
          input_schema: %{
            "type" => "object",
            "properties" => %{"location" => %{"type" => "string"}},
            "required" => ["location"]
          }
        }
      ]
    }

    params = Transform.context_to_params(model, context, [])

    assert params.tools == [
             %{
               name: "get_weather",
               description: "Get weather",
               input_schema: %{
                 "type" => "object",
                 "properties" => %{"location" => %{"type" => "string"}},
                 "required" => ["location"]
               }
             }
           ]
  end

  test "context_to_params/3 applies strict tool use" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello!"}
      ],
      tools: [
        %Cue.Models.Tool{
          name: "get_weather",
          description: "Get weather",
          input_schema: %{
            "type" => "object",
            "properties" => %{"location" => %{"type" => "string"}},
            "required" => ["location"]
          }
        }
      ]
    }

    params = Transform.context_to_params(model, context, strict_tools: true)

    assert params.tools == [
             %{
               name: "get_weather",
               description: "Get weather",
               strict: true,
               input_schema: %{
                 "type" => "object",
                 "properties" => %{"location" => %{"type" => "string"}},
                 "required" => ["location"]
               }
             }
           ]
  end

  test "context_to_params/3 sets output_config format for structured outputs" do
    model = Models.get!(:anthropic, "claude-haiku-4-5-20251001")

    context = %Context{
      messages: [
        %User{content: "Hello!"}
      ]
    }

    schema = %{
      "type" => "object",
      "properties" => %{"answer" => %{"type" => "string"}},
      "required" => ["answer"]
    }

    params =
      Transform.context_to_params(model, context,
        output_format: %{type: :json_schema, schema: schema}
      )

    assert params.output_config == %{
             format: %{
               type: "json_schema",
               schema: schema
             }
           }
  end

  test "context_to_params/3 rejects structured outputs for unsupported models" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello!"}
      ]
    }

    schema = %{
      "type" => "object",
      "properties" => %{"answer" => %{"type" => "string"}},
      "required" => ["answer"]
    }

    assert_raise ArgumentError, ~r/structured outputs are not supported/, fn ->
      Transform.context_to_params(model, context,
        output_format: %{type: :json_schema, schema: schema}
      )
    end
  end

  test "context_to_params/3 enables adaptive thinking when requested" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello!"}
      ]
    }

    params = Transform.context_to_params(model, context, adaptive_thinking: true)

    assert params.thinking == %{type: "adaptive"}
  end

  test "context_to_params/3 includes effort when requested" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello!"}
      ]
    }

    params = Transform.context_to_params(model, context, adaptive_thinking: true, effort: :high)

    assert params.thinking == %{type: "adaptive"}
    assert params.output_config == %{effort: "high"}
  end

  test "context_to_params/3 raises when adaptive_thinking requested for unsupported model" do
    model = Models.get!(:anthropic, "claude-haiku-4-5-20251001")

    context = %Context{
      messages: [
        %User{content: "Hello!"}
      ]
    }

    assert_raise ArgumentError, ~r/adaptive thinking is not supported/, fn ->
      Transform.context_to_params(model, context, adaptive_thinking: true)
    end
  end

  # Helper to build a fake Anthropic model with custom capabilities
  defp fake_model(overrides) do
    caps =
      Keyword.get(
        overrides,
        :provider_capabilities,
        %Cue.Models.Providers.Anthropic.Capabilities{}
      )

    %Cue.Models.Model{
      provider: :anthropic,
      id: Keyword.get(overrides, :id, "claude-future-9-9"),
      name: "Claude Future 9.9",
      api: :anthropic_messages,
      base_url: "https://api.anthropic.com",
      context_window: 200_000,
      max_output_tokens: 64_000,
      capabilities: %Cue.Models.Capabilities{
        tool_calling: true,
        streaming_tool_args: true,
        reasoning: false,
        input: [:text]
      },
      provider_capabilities: caps
    }
  end

  test "context_to_params/3 uses provider_capabilities to allow structured outputs" do
    model =
      fake_model(
        provider_capabilities: %Cue.Models.Providers.Anthropic.Capabilities{
          structured_outputs: true
        }
      )

    context = %Context{messages: [%User{content: "Hello!"}]}

    schema = %{
      "type" => "object",
      "properties" => %{"answer" => %{"type" => "string"}},
      "required" => ["answer"]
    }

    params =
      Transform.context_to_params(model, context,
        output_format: %{type: :json_schema, schema: schema}
      )

    assert params.output_config.format.type == "json_schema"
  end

  test "context_to_params/3 uses provider_capabilities to reject structured outputs" do
    model =
      fake_model(
        provider_capabilities: %Cue.Models.Providers.Anthropic.Capabilities{
          structured_outputs: false
        }
      )

    context = %Context{messages: [%User{content: "Hello!"}]}

    schema = %{
      "type" => "object",
      "properties" => %{"answer" => %{"type" => "string"}},
      "required" => ["answer"]
    }

    assert_raise ArgumentError, ~r/structured outputs are not supported/, fn ->
      Transform.context_to_params(model, context,
        output_format: %{type: :json_schema, schema: schema}
      )
    end
  end

  test "context_to_params/3 uses provider_capabilities to allow effort" do
    model =
      fake_model(
        provider_capabilities: %Cue.Models.Providers.Anthropic.Capabilities{
          adaptive_thinking: true,
          effort_levels: [:low, :medium, :high],
          max_effort: :high
        }
      )

    context = %Context{messages: [%User{content: "Hello!"}]}

    params = Transform.context_to_params(model, context, adaptive_thinking: true, effort: :high)

    assert params.output_config == %{effort: "high"}
  end

  test "context_to_params/3 uses provider_capabilities to skip effort when not supported" do
    model =
      fake_model(
        provider_capabilities: %Cue.Models.Providers.Anthropic.Capabilities{
          adaptive_thinking: true,
          effort_levels: [],
          max_effort: nil
        }
      )

    context = %Context{messages: [%User{content: "Hello!"}]}

    params = Transform.context_to_params(model, context, adaptive_thinking: true, effort: :high)

    assert params.thinking == %{type: "adaptive"}
    refute Map.has_key?(params, :output_config)
  end

  test "context_to_params/3 uses provider_capabilities to allow max effort" do
    model =
      fake_model(
        provider_capabilities: %Cue.Models.Providers.Anthropic.Capabilities{
          adaptive_thinking: true,
          effort_levels: [:low, :medium, :high, :max],
          max_effort: :max
        }
      )

    context = %Context{messages: [%User{content: "Hello!"}]}

    params = Transform.context_to_params(model, context, adaptive_thinking: true, effort: :max)

    assert params.output_config == %{effort: "max"}
  end

  test "context_to_params/3 uses provider_capabilities to reject max effort" do
    model =
      fake_model(
        provider_capabilities: %Cue.Models.Providers.Anthropic.Capabilities{
          adaptive_thinking: true,
          effort_levels: [:low, :medium, :high],
          max_effort: :high
        }
      )

    context = %Context{messages: [%User{content: "Hello!"}]}

    assert_raise ArgumentError, ~r/effort :max is not supported/, fn ->
      Transform.context_to_params(model, context, adaptive_thinking: true, effort: :max)
    end
  end

  test "context_to_params/3 merges effort and output_format into output_config" do
    model = Models.get!(:anthropic, "claude-opus-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello!"}
      ]
    }

    schema = %{
      "type" => "object",
      "properties" => %{"answer" => %{"type" => "string"}},
      "required" => ["answer"]
    }

    params =
      Transform.context_to_params(model, context,
        adaptive_thinking: true,
        effort: :high,
        output_format: %{type: :json_schema, schema: schema}
      )

    assert params.output_config == %{
             effort: "high",
             format: %{type: "json_schema", schema: schema}
           }
  end

  test "context_to_params/3 raises on max effort for non opus 4.6" do
    model = Models.get!(:anthropic, "claude-sonnet-4-6")

    context = %Context{
      messages: [
        %User{content: "Hello!"}
      ]
    }

    assert_raise ArgumentError, ~r/effort :max is not supported/, fn ->
      Transform.context_to_params(model, context, adaptive_thinking: true, effort: :max)
    end
  end
end
