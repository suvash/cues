defmodule Cue.Models.Stream do
  @moduledoc """
  Simple push-based stream with a final result.
  """

  defstruct pid: nil, signal: nil

  @type t :: %__MODULE__{pid: pid()}

  def new(opts \\ []) do
    parent = self()
    signal = Keyword.get(opts, :signal)

    pid =
      spawn_link(fn ->
        loop(parent, :queue.new(), false, nil, [], [])
      end)

    %__MODULE__{pid: pid, signal: signal}
  end

  def push(%__MODULE__{pid: pid}, event) do
    send(pid, {:push, event})
    :ok
  end

  def cancel(%__MODULE__{pid: pid, signal: signal}, reason \\ :cancelled) do
    if signal, do: Cue.Models.Signal.cancel(signal)
    send(pid, {:cancel, normalize_cancel(reason)})
    :ok
  end

  def result(%__MODULE__{pid: pid}, timeout \\ 5_000) do
    ref = make_ref()
    send(pid, {:result, self(), ref})

    receive do
      {:result, ^ref, value} -> value
    after
      timeout ->
        raise RuntimeError, "stream result timed out after #{timeout}ms"
    end
  end

  def response(%__MODULE__{} = stream) do
    result(stream)
  end

  def error(%__MODULE__{} = stream) do
    case result(stream) do
      %Cue.Models.Response{} = response when response.stop_reason in [:error, :aborted] ->
        Cue.Models.Error.from_response(response)

      _ ->
        nil
    end
  end

  @doc """
  Collects all text deltas from the stream and joins them into a single string.

  **This function consumes (enumerates) the stream.** It must be called instead
  of, not after, `Enum.to_list/1` or `result/1`. If you have already enumerated
  the stream, use `Response.text/1` on the result instead:

      stream |> Stream.result() |> Response.text()
  """
  def text(%__MODULE__{} = stream) do
    stream
    |> Enum.reduce([], fn
      {:text_delta, _index, delta, _response}, acc when is_binary(delta) -> [delta | acc]
      _, acc -> acc
    end)
    |> Enum.reverse()
    |> Enum.join()
  end

  defp loop(parent, queue, done, final, next_waiters, result_waiters) do
    receive do
      {:push, event} ->
        {queue, done, final, next_waiters, result_waiters} =
          handle_push(event, queue, done, final, next_waiters, result_waiters)

        loop(parent, queue, done, final, next_waiters, result_waiters)

      {:next, from, ref} ->
        case :queue.out(queue) do
          {{:value, event}, rest} ->
            send(from, {:next, ref, {:ok, event}})
            loop(parent, rest, done, final, next_waiters, result_waiters)

          {:empty, _} ->
            if done do
              send(from, {:next, ref, :done})
              loop(parent, queue, done, final, next_waiters, result_waiters)
            else
              loop(parent, queue, done, final, [{from, ref} | next_waiters], result_waiters)
            end
        end

      {:result, from, ref} ->
        if done do
          send(from, {:result, ref, final})
          loop(parent, queue, done, final, next_waiters, result_waiters)
        else
          loop(parent, queue, done, final, next_waiters, [{from, ref} | result_waiters])
        end

      {:cancel, reason} ->
        {queue, done, final, next_waiters, result_waiters} =
          handle_push({:error, reason}, queue, done, final, next_waiters, result_waiters)

        loop(parent, queue, done, final, next_waiters, result_waiters)
    end
  end

  defp normalize_cancel(%Cue.Models.Response{} = response), do: response

  defp normalize_cancel(reason) when is_binary(reason),
    do: %Cue.Models.Response{stop_reason: :aborted, error_message: reason}

  defp normalize_cancel(reason),
    do: %Cue.Models.Response{stop_reason: :aborted, error_message: to_string(reason)}

  defp handle_push(event, queue, done, final, next_waiters, result_waiters) do
    if done do
      {queue, done, final, next_waiters, result_waiters}
    else
      {done, final} =
        case event do
          {:done, value} -> {true, value}
          {:error, value} -> {true, value}
          _ -> {false, final}
        end

      queue = :queue.in(event, queue)

      {queue, next_waiters} =
        case next_waiters do
          [] ->
            {queue, next_waiters}

          [{from, ref} | rest] ->
            {{:value, event}, new_queue} = :queue.out(queue)
            send(from, {:next, ref, {:ok, event}})
            {new_queue, rest}
        end

      if done do
        Enum.each(result_waiters, fn {from, ref} -> send(from, {:result, ref, final}) end)
        Enum.each(next_waiters, fn {from, ref} -> send(from, {:next, ref, :done}) end)
        {queue, done, final, [], []}
      else
        {queue, done, final, next_waiters, result_waiters}
      end
    end
  end

  defimpl Enumerable do
    def reduce(stream, acc, fun) do
      do_reduce(stream, acc, fun)
    end

    def count(_stream), do: {:error, __MODULE__}
    def member?(_stream, _value), do: {:error, __MODULE__}
    def slice(_stream), do: {:error, __MODULE__}

    defp do_reduce(_stream, {:halt, acc}, _fun), do: {:halted, acc}

    defp do_reduce(stream, {:suspend, acc}, fun),
      do: {:suspended, acc, &do_reduce(stream, &1, fun)}

    defp do_reduce(stream, {:cont, acc}, fun) do
      ref = make_ref()
      send(stream.pid, {:next, self(), ref})

      receive do
        {:next, ^ref, {:ok, event}} ->
          do_reduce(stream, fun.(event, acc), fun)

        {:next, ^ref, :done} ->
          {:done, acc}
      end
    end
  end
end
