defmodule MishkaGervaz.Table.Realtime do
  @moduledoc """
  Hands a page's realtime broadcasts to its tables, so a page with `realtime` tables writes no
  `handle_info/2` for them.

  Each `MishkaGervaz.Table.Web.Live` with `realtime` subscribes the page's process to its topics
  (`prefix:created|updated|destroyed`, or the `events` it names, and `prefix:<site_id>:...` for a
  user with a site), its own
  and those of the resources it follows with `also`, and notes itself in the process. A page puts
  the forwarder on its socket once:

      def mount(_params, _session, socket), do: {:ok, MishkaGervaz.Table.Realtime.attach(socket)}

  The forwarder is an `attach_hook/4` on `:handle_info`, as `MishkaGervaz.Toast.attach/1` is. A
  broadcast that carries an Ash notification goes to every table of the page that follows its
  topic: a `%Phoenix.Socket.Broadcast{}` (an endpoint, or `broadcast_type :phoenix_broadcast`) or a
  `%{topic: _, payload: _}` map (`broadcast_type :broadcast`) by its topic's prefix, and a bare
  `%Ash.Notifier.Notification{}` (`broadcast_type :notification` through `Phoenix.PubSub`) by its
  resource. A message no table follows goes on to the page's own `handle_info/2`, so the page still
  hears its own topics, such as the ones its counts follow.

  ## Pages that forward by hand

  The forwarder stops each broadcast it hands to a table, so a page's own `handle_info/2` that
  forwards the same broadcasts with `send_update(MishkaGervaz.Table.Web.Live, ..., pubsub_notification: n)`
  is never called for them and can be deleted. A page that needs those broadcasts itself as well,
  for a count beside the table say, attaches with `halt: false`: its `handle_info/2` then sees
  every broadcast after the forwarder has handed it on, and must no longer send it to the tables
  itself. A row handed twice in one burst is read and drawn once, but the table's `on_realtime`
  hook would run twice and the work is done for nothing. A page that keeps its hand forwarding
  does not attach at all, and may call `forward/1` from its `handle_info/2` instead of naming each
  table.
  """

  alias MishkaGervaz.Table.Web.Live

  @tables :mishka_gervaz_realtime_tables
  @topics :mishka_gervaz_topics
  @events ["created", "updated", "destroyed"]

  @doc "The event names a table subscribes to unless its `realtime` names its own `events`."
  @spec events() :: [String.t()]
  def events, do: @events

  @typedoc "What a table follows: its topic prefixes and the resources of its notifications."
  @type followed :: %{prefixes: [String.t()], resources: [module()]}

  @doc """
  Puts the forwarder on the page's socket. Run it once, in the page's `mount/3`.

  ## Options
    * `:halt` - stop a broadcast handed to a table, so the page's `handle_info/2` does not see it
      (default `true`); `false` lets the page see it too
  """
  @spec attach(Phoenix.LiveView.Socket.t(), keyword()) :: Phoenix.LiveView.Socket.t()
  def attach(socket, opts \\ []) do
    halt? = Keyword.get(opts, :halt, true)

    Phoenix.LiveView.attach_hook(socket, :gervaz_realtime, :handle_info, fn message, socket ->
      heard(message, socket, halt?)
    end)
  end

  @doc """
  Hands a broadcast, or a bare notification, to every table of the page that follows it, as the
  forwarder of `attach/2` does. Returns the ids of the tables it was handed to, `[]` when no table
  follows it. For a page that forwards from its own `handle_info/2`:

      def handle_info(%Phoenix.Socket.Broadcast{} = broadcast, socket) do
        MishkaGervaz.Table.Realtime.forward(broadcast)
        {:noreply, socket}
      end
  """
  @spec forward(term()) :: [String.t()]
  def forward(message) do
    case notification(message) do
      {match, %Ash.Notifier.Notification{} = notification} ->
        ids = for {id, followed} <- tables(), follows?(followed, match), do: id

        Enum.each(
          ids,
          &Phoenix.LiveView.send_update(Live, id: &1, pubsub_notification: notification)
        )

        ids

      :none ->
        []
    end
  end

  @doc """
  Subscribes the page's process to the topics of `prefixes` for `user`, each topic once however
  many tables follow it, and notes the table `table_id` as following them and `resources`, for
  `forward/1`. A prefix is a string, whose topics are `events/0`'s, or `{prefix, events}`. The
  table calls it as it first connects.
  """
  @spec follow(
          String.t(),
          module(),
          [String.t() | {String.t(), [String.t()]}],
          [module()],
          map() | nil
        ) ::
          :ok
  def follow(table_id, pubsub, prefixes, resources, user) do
    prefixes
    |> Enum.flat_map(fn
      {prefix, events} -> topics(prefix, user, events)
      prefix -> topics(prefix, user)
    end)
    |> Enum.each(&subscribe_once(pubsub, &1))

    names =
      Enum.map(prefixes, fn
        {prefix, _events} -> prefix
        prefix -> prefix
      end)

    followed = %{prefixes: Enum.uniq(names), resources: Enum.uniq(resources)}
    Process.put(@tables, Map.put(tables(), table_id, followed))
    :ok
  end

  @doc """
  The tables of the page's process that follow realtime topics, by id, with what each follows.
  """
  @spec tables() :: %{String.t() => followed()}
  def tables, do: Process.get(@tables, %{})

  @doc """
  The topics a table with `prefix` subscribes to for `user`: `prefix:<event>` for each of `events`
  (`created`, `updated` and `destroyed` unless given), and with them `prefix:<site_id>:<event>`
  for a user with a site.
  """
  @spec topics(String.t(), map() | nil, [String.t()]) :: [String.t()]
  def topics(prefix, user, events \\ @events) do
    scopes =
      case MishkaGervaz.Helpers.user_tenant(user) do
        site_id when is_binary(site_id) -> [prefix, "#{prefix}:#{site_id}"]
        _no_site -> [prefix]
      end

    for scope <- scopes, event <- events, do: "#{scope}:#{event}"
  end

  defp heard(message, socket, halt?) do
    case forward(message) do
      [_ | _] when halt? -> {:halt, socket}
      _not_stopped -> {:cont, socket}
    end
  end

  defp notification(%{topic: topic, payload: %Ash.Notifier.Notification{} = notification})
       when is_binary(topic),
       do: {{:topic, topic}, notification}

  defp notification(%Ash.Notifier.Notification{resource: resource} = notification),
    do: {{:resource, resource}, notification}

  defp notification(_other), do: :none

  defp follows?(%{prefixes: prefixes}, {:topic, topic}),
    do: Enum.any?(prefixes, &String.starts_with?(topic, &1 <> ":"))

  defp follows?(%{resources: resources}, {:resource, resource}), do: resource in resources

  defp subscribe_once(pubsub, topic) do
    subscribed = Process.get(@topics, MapSet.new())

    if not MapSet.member?(subscribed, {pubsub, topic}) do
      Phoenix.PubSub.subscribe(pubsub, topic)
      Process.put(@topics, MapSet.put(subscribed, {pubsub, topic}))
    end
  end
end
