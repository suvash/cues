# Anthropic Provider

Anthropic is the only supported provider today. This module implements:

- SSE parsing (`SSE`)
- Event mapping to internal stream events (`Stream`)
- Request payload conversion (`Transform`)
- `stream/3` in `Cue.Models.Providers.Anthropic`

## Models

The registry includes:
- `claude-opus-4-6`
- `claude-sonnet-4-6`
- `claude-haiku-4-5-20251001`

Use:

```elixir
model = Cue.Models.get!(:anthropic, "claude-sonnet-4-6")
```

## Authentication

Pass `api_key:` when calling:

```elixir
Cue.Models.stream(model, context, api_key: System.fetch_env!("ANTHROPIC_API_KEY"))
```

Options are validated with NimbleOptions and will raise
`NimbleOptions.ValidationError` if options are missing or invalid.

## Adaptive Thinking Only

This provider only supports adaptive thinking:

```elixir
Cue.Models.stream(model, context,
  api_key: "...",
  adaptive_thinking: true
)
```

Legacy/budgeted thinking options are intentionally unsupported.

Adaptive thinking effort can be set for Opus 4.6 and Sonnet 4.6:

```elixir
Cue.Models.stream(model, context,
  api_key: "...",
  adaptive_thinking: true,
  effort: :high
)
```

`effort: :max` is only supported for Opus 4.6. On other models it raises.

## Structured Outputs

Structured outputs are enabled via `output_format`:

```elixir
schema = %{
  "type" => "object",
  "properties" => %{"answer" => %{"type" => "string"}},
  "required" => ["answer"],
  "additionalProperties" => false
}

Cue.Models.stream(model, context,
  api_key: "...",
  output_format: %{type: :json_schema, schema: schema}
)
```

Structured outputs are supported for Opus 4.6 and the 4.5 model family.
Unsupported models raise.

Tool strict mode can be enabled with `strict_tools: true`.

## Tool Use

Define tools on the `Context`:

```elixir
%Cue.Models.Tool{
  name: "get_weather",
  description: "Get weather",
  input_schema: %{
    "type" => "object",
    "properties" => %{"location" => %{"type" => "string"}},
    "required" => ["location"]
  }
}
```

Tool calls and tool results are represented with content blocks:

```elixir
%Cue.Models.Content.ToolCall{
  id: "tool_1",
  name: "get_weather",
  arguments: %{"location" => "Paris"}
}
```

Content blocks implement the `Cue.Models.Content` protocol for provider conversion.

Tool results can include text and images:

```elixir
%Cue.Models.Message.ToolResult{
  tool_call_id: "tool_1",
  tool_name: "get_weather",
  content: [
    %Cue.Models.Content.Text{text: "Chart"},
    %Cue.Models.Content.Image{data: "BASE64", media_type: "image/png"}
  ],
  is_error: false
}
```

Consecutive tool results are grouped into a single user message with multiple
`tool_result` blocks to match Anthropic's ordering requirements.

Tool call IDs are normalized to match Anthropic constraints (alphanumeric, `_`, `-`, max 64 chars).

Capabilities are exposed as structs:

```elixir
model = Cue.Models.get!(:anthropic, "claude-opus-4-6")
model.capabilities.tool_calling
model.provider_capabilities.adaptive_thinking
```

## Streaming Events

Internal events are emitted in the following shape:

- `{:start, response}`
- `{:text_start, index, response}`
- `{:text_delta, index, delta, response}`
- `{:text_end, index, text, response}`
- `{:thinking_start, index, response}`
- `{:thinking_delta, index, delta, response}`
- `{:thinking_end, index, text, response}`
- `{:toolcall_start, index, response}`
- `{:toolcall_delta, index, parsed_args, response}`
- `{:toolcall_end, index, tool_call, response}`
- `{:done, response}`
- `{:error, response}`

Streams can be cancelled:

```elixir
Cue.Models.Stream.cancel(stream, :cancelled)
```

You can also pass a cancellation signal to the HTTP adapter:

```elixir
signal = Cue.Models.Signal.new()
stream = Cue.Models.stream(model, context, api_key: "...", signal: signal)
Cue.Models.Signal.cancel(signal)
```

If you want a single cancellation path, use `Stream.cancel/2`:

```elixir
signal = Cue.Models.Signal.new()
stream = Cue.Models.stream(model, context, api_key: "...", signal: signal)
Cue.Models.Stream.cancel(stream, :cancelled)
```

Streaming will stop as soon as the signal is cancelled.

Cancellation emits an `{:error, response}` event with `stop_reason: :aborted`.

You can convert a failed stream into a structured error:

```elixir
error = Cue.Models.Stream.error(stream)
```

Stop reasons map directly to Anthropic stop_reason strings as atoms:
`:end_turn`, `:max_tokens`, `:tool_use`, `:stop_sequence`, `:pause_turn`, `:refusal`,
`:model_context_window_exceeded`, plus `:error` and `:aborted` for failures.

## HTTP Client

The default HTTP client is `Cue.Models.HTTPClient.Finch`. Override via config:

```elixir
config :cue_models, http_client: MyHTTPClient
```

Custom HTTP clients may return either raw binary chunks or `{:data, binary}` tuples.
Both are supported by the streaming implementation.

## Integration Tests

Integration tests are tagged and excluded by default. Enable them with:

```bash
TESTING_INTEGRATION=1 mix test --only integration
```

To see logs:

```bash
TESTING_INTEGRATION=1 TESTING_CAPTURE_LOGS=false mix test --only integration
```

Run only Anthropic integration tests:

```bash
TESTING_INTEGRATION=1 mix test --only integration --only anthropic
```

To see logs:

```bash
TESTING_INTEGRATION=1 TESTING_CAPTURE_LOGS=false mix test --only integration --only anthropic
```
