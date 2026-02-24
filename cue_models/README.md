# CueModels

Minimal, Anthropic-first model library for Cue. This is the foundation for a multi-provider API,
but currently only Anthropic is implemented. The design favors explicit structs, testable
transformers, and streaming through SSE.

## Features
- Model registry for Anthropic (Opus, Sonnet, Haiku)
- Streaming-only API with push-based `Cue.Models.Stream`
- Anthropic SSE parsing and event mapping
- Tool definitions + tool call blocks
- Adaptive thinking only (no legacy/budgeted thinking)
- Default HTTP client adapter using Finch

## Installation

Add the dependency to `cue_models/mix.exs`:

```elixir
def deps do
  [
    {:cue_models, "~> 0.1.0"},
    {:finch, "~> 0.19"},
    {:jason, "~> 1.4"},
    {:nimble_options, "~> 1.0"}
  ]
end
```

## Quick Start

```elixir
alias Cue.Models
alias Cue.Models.Context
alias Cue.Models.Message.User

model = Models.get!(:anthropic, "claude-sonnet-4-6")

context = %Context{
  system_prompt: "You are a helpful assistant.",
  messages: [
    %User{content: "Hello!"}
  ]
}

stream =
  Models.stream(
    model,
    context,
    api_key: System.fetch_env!("ANTHROPIC_API_KEY")
  )

for event <- stream do
  case event do
    {:text_delta, _index, text, _response} -> IO.write(text)
    {:done, response} -> IO.inspect(response, label: "final")
    _ -> :ok
  end
end
```

## Option Validation

Public API options are validated with NimbleOptions and will raise
`NimbleOptions.ValidationError` if options are missing or have the wrong type.
Unknown options raise `ArgumentError`.

## Streaming Events

Events are emitted as tuples. The final response is available via `Cue.Models.Stream.result/1`.
Helper functions are available for common cases:

```elixir
text = Cue.Models.Stream.text(stream)
response = Cue.Models.Stream.response(stream)
error = Cue.Models.Stream.error(stream)
```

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

Cancellation emits an `{:error, response}` event with `stop_reason: :aborted`.

Stop reasons map directly to Anthropic stop_reason strings as atoms:
`:end_turn`, `:max_tokens`, `:tool_use`, `:stop_sequence`, `:pause_turn`, `:refusal`,
`:model_context_window_exceeded`, plus `:error` and `:aborted` for failures.

You can also pass a cancellation signal to the HTTP adapter:

```elixir
signal = Cue.Models.Signal.new()
stream = Models.stream(model, context, api_key: "...", signal: signal)
Cue.Models.Signal.cancel(signal)
```

If you want a single cancellation path, pass a signal into the stream and use
`Stream.cancel/2` (it will cancel the signal too):

```elixir
signal = Cue.Models.Signal.new()
stream = Models.stream(model, context, api_key: "...", signal: signal)
Cue.Models.Stream.cancel(stream, :cancelled)
```

Streaming will stop as soon as the signal is cancelled.

## Content Blocks

User and assistant messages can be strings or lists of content blocks:

```elixir
alias Cue.Models.Content.Text
alias Cue.Models.Content.Image
alias Cue.Models.Content.Thinking
alias Cue.Models.Content.ToolCall
```

Content blocks implement the `Cue.Models.Content` protocol for provider conversion.

Tool results can include text and image blocks (images are inputs, not model outputs).

Tool call IDs are normalized to match Anthropic constraints (alphanumeric, `_`, `-`, max 64 chars).

Consecutive tool results are grouped into a single user message with multiple
`tool_result` blocks to match Anthropic's ordering requirements.

Capabilities are exposed as structs:

```elixir
model = Cue.Models.get!(:anthropic, "claude-opus-4-6")
model.capabilities.tool_calling
model.provider_capabilities.adaptive_thinking
```

## Adaptive Thinking

Only adaptive thinking is supported:

```elixir
Models.stream(model, context,
  api_key: "...",
  adaptive_thinking: true
)
```

Adaptive thinking effort can be set for Opus 4.6 and Sonnet 4.6:

```elixir
Models.stream(model, context,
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

Models.stream(model, context,
  api_key: "...",
  output_format: %{type: :json_schema, schema: schema}
)
```

Structured outputs are supported for Opus 4.6 and the 4.5 model family.
Unsupported models raise.

Tool strict mode can be enabled with `strict_tools: true`.

## HTTP Client

The provider uses an HTTP client behaviour:

- Default: `Cue.Models.HTTPClient.Finch`
- Override via `Application` config:

```elixir
config :cue_models, http_client: MyHTTPClient
```

- Or pass `http_client:` in call options.

Custom HTTP clients may return either raw binary chunks or `{:data, binary}` tuples.

Providers can `use Cue.Models.Provider` to declare the behaviour and access the
shared `http_client/1` helper.
Both are supported by the Anthropic streaming implementation.

## Provider Docs

See `cue_models/lib/cue/models/providers/anthropic/README.md` for Anthropic-specific details.

## Development

```elixir
mix test
```

## Integration Tests

Integration tests are tagged and excluded by default. Enable them with:

```bash
TESTING_INTEGRATION=1 mix test --only integration
```

To see logs from integration tests:

```bash
TESTING_INTEGRATION=1 TESTING_CAPTURE_LOGS=false mix test --only integration
```

If you want to run only Anthropic integration tests:

```bash
TESTING_INTEGRATION=1 mix test --only integration --only anthropic
```

To see logs:

```bash
TESTING_INTEGRATION=1 TESTING_CAPTURE_LOGS=false mix test --only integration --only anthropic
```
