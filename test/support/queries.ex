defmodule MishkaGervaz.Test.Queries do
  @moduledoc """
  Counts the queries Ash runs while a function runs: every read, a relationship load included,
  and every aggregate, such as `Ash.count/2` and `Ash.exists/2`, of the test resources' domains.

  Ash reports each through telemetry from the process that runs it, so the work of a task or a
  LiveView counts as well, as long as the function waits for it to end. Use it from a test module
  with `async: false`, so no other test's queries are counted.

      {socket, queries} = Queries.count(fn -> Live.update(assigns, socket) end)
      assert queries == 1
  """

  @events for kind <- [:read, :aggregate], do: [:ash, :domain, kind, :start]
  @aggregate {Ash.DataLayer.Ets, :run_aggregate_query, 3}

  @doc "Runs `fun` and returns its result with the number of queries Ash ran meanwhile."
  @spec count((-> result)) :: {result, non_neg_integer()} when result: term()
  def count(fun) do
    counter = :counters.new(1, [])
    id = {__MODULE__, make_ref()}
    :ok = :telemetry.attach_many(id, @events, &__MODULE__.handle_event/4, counter)

    try do
      result = fun.()
      {result, :counters.get(counter, 1)}
    after
      :telemetry.detach(id)
    end
  end

  @doc """
  Runs `fun` and returns its result with the number of aggregate queries the ETS data layer ran
  for `resource` meanwhile, in any process.

  It counts what `count/1` cannot see: the count a page read with `count: true` runs inside
  `Ash.read/2`, which sends no telemetry of its own. `Ash.count/2` and `Ash.exists/2` count here
  too. A process of its own traces the calls in a trace session of its own, so the calls of the
  test's own process are seen and other tracers are left alone.

      {page, counts} = Queries.aggregates(Post, fn -> Ash.read!(query, page: [count: true]) end)
      assert counts == 1
  """
  @spec aggregates(Ash.Resource.t(), (-> result)) :: {result, non_neg_integer()}
        when result: term()
  def aggregates(resource, fun) do
    tracer = spawn_link(fn -> traced_aggregates(resource, 0) end)
    session = :trace.session_create(__MODULE__, tracer, [])
    _matched = :trace.function(session, @aggregate, true, [:global])
    _traced = :trace.process(session, :all, true, [:call])

    try do
      result = fun.()
      ref = :trace.delivered(session, :all)

      receive do
        {:trace_delivered, :all, ^ref} -> send(tracer, {:aggregates, self()})
      end

      receive do
        {^tracer, count} -> {result, count}
      end
    after
      :trace.session_destroy(session)
    end
  end

  @doc false
  def traced_aggregates(resource, count) do
    receive do
      {:trace, _pid, :call, {_data_layer, _fun, [_query, _aggregates, ^resource]}} ->
        traced_aggregates(resource, count + 1)

      {:trace, _pid, :call, _other_resource} ->
        traced_aggregates(resource, count)

      {:aggregates, caller} ->
        send(caller, {self(), count})
    end
  end

  @doc false
  def handle_event(_event, _measurements, _metadata, counter), do: :counters.add(counter, 1, 1)
end
