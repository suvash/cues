defmodule Cue.Models.HTTPClient.Finch do
  @moduledoc """
  Finch-backed HTTP client adapter.
  """

  @behaviour Cue.Models.HTTPClient

  @impl true
  def stream(url, headers, body, opts) do
    finch = Keyword.get(opts, :finch, Cue.Models.Finch)
    signal = Keyword.get(opts, :signal)
    request = Finch.build(:post, url, headers, body)

    Stream.resource(
      fn ->
        caller = self()
        ref = make_ref()

        pid =
          spawn_link(fn ->
            Finch.stream(request, finch, nil, fn
              {:status, status}, acc ->
                send(caller, {ref, {:status, status}})
                acc

              {:headers, headers}, acc ->
                send(caller, {ref, {:headers, headers}})
                acc

              {:data, data}, acc ->
                send(caller, {ref, {:data, data}})
                acc

              _other, acc ->
                acc
            end)

            send(caller, {ref, :done})
          end)

        {ref, pid}
      end,
      fn {ref, pid} ->
        cond do
          signal && Cue.Models.Signal.cancelled?(signal) ->
            Process.exit(pid, :kill)
            {:halt, {ref, pid}}

          true ->
            receive do
              {^ref, {:status, status}} -> {[{:status, status}], {ref, pid}}
              {^ref, {:headers, headers}} -> {[{:headers, headers}], {ref, pid}}
              {^ref, {:data, data}} -> {[{:data, data}], {ref, pid}}
              {^ref, :done} -> {:halt, {ref, pid}}
            after
              100 ->
                {[], {ref, pid}}
            end
        end
      end,
      fn {_ref, pid} ->
        if Process.alive?(pid) do
          Process.exit(pid, :kill)
        end
      end
    )
  end
end
