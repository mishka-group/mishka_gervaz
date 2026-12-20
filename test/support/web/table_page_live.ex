defmodule MishkaGervaz.Test.Web.TablePageLive do
  @moduledoc """
  A page with one `MishkaGervaz.Table.Web.Live` table, mounted the way an admin page mounts one:
  `handle_params/3` decodes the URL into `url_state`, and the table gets it together with an
  activity rail of the page's own. The table is of `MishkaGervaz.Test.Web.FeedItem` on `/feed`, of
  `MishkaGervaz.Test.Web.KeptItem` on `/kept`, of `MishkaGervaz.Test.Web.PlainItem` on `/plain`,
  of `MishkaGervaz.Test.Web.ShelfItem` on `/shelf`, of `MishkaGervaz.Test.Web.MixedItem` on `/mixed`,
  of `MishkaGervaz.Test.Web.OffsetItem` on `/offset`, and of `MishkaGervaz.Test.Web.GatedItem`
  everywhere else.

  On `/shelf` and `/offset` the table's footer shows its counts in `#counts`, beside an Add item
  button whose click the page counts in `#activity`.

  On `/desk` the table is of `MishkaGervaz.Test.Web.DeskItem`, whose rows open in the table's
  drawer. The drawer's Copy button and its rows' Mark are counted in `#activity`, and a save of the
  form in the drawer
  closes it with `MishkaGervaz.Table.Web.Live.close_drawer/2`, the saved row put back in its place.

  On `/ledger` the table is of `MishkaGervaz.Test.Web.LedgerItem`, read by a master, or with
  `?site=<id>` by that site's admin. Its footer shows the counts, `#more` while rows are left to
  load, and an Older button that loads them with `MishkaGervaz.Table.Web.Live.load_more/2`.

  On `/tally` the table is of `MishkaGervaz.Test.Web.TallyItem`, which follows
  `MishkaGervaz.Test.Web.TallyMark` and `MishkaGervaz.Test.Web.TallyBadge` with `also`.
  `send(view.pid, {:touch, ids})` hands the ids to `MishkaGervaz.Table.Web.Live.touch/2`, and
  `send(view.pid, {:touch, ids, opts})` to `MishkaGervaz.Table.Web.Live.touch/3`.

  On `/queue` the table is of `MishkaGervaz.Test.Web.QueueItem`, whose `:tabs` filters count their
  options. Its `before_table` slot draws a tile per status from the `:pick` filter's counts, each
  a button that sends the table `set_filter` for it, in `#pick-tiles`; `send(view.pid, :recount)`
  hands the table `MishkaGervaz.Table.Web.Live.recount/1`.

  On `/pick` the table is of `MishkaGervaz.Test.Web.PickItem`, whose rows send `"pick_row"`; the
  page shows the last title it heard in `#picked`.

  Every route puts `MishkaGervaz.Table.Realtime.attach/2` on the page, with `halt: false` when the
  URL carries `?pass=1`, so the realtime broadcasts reach the tables with no forwarding of the
  page's own. The page also subscribes to `tally_page`, a topic no table follows, and counts every
  `%Phoenix.Socket.Broadcast{}` its own `handle_info/2` sees in `#heard`. With `?pass=1` that
  `handle_info/2` also forwards each broadcast by hand (`MishkaGervaz.Table.Realtime.forward/1`), and
  the page counts the notifications the `/tally` table is handed in `#handed`. `?pass=see` attaches
  with `halt: false` too, but the page's `handle_info/2` forwards nothing by hand.

  With `?fixed=<status>` the page mounts the table with its `status` fixed to that value
  (`fixed_filters`), as a page about one thing keeps its table to it.

  On `/items/bare` the page hands the table no `url_state` at all, as a page that mounts it with
  `url_sync={false}` and nothing of the URL does.

  `send(view.pid, :activity)` stands for a live event of the page, such as a PubSub broadcast: it
  redraws the rail, so the page renders the table again with the `url_state` it already holds.
  `send(view.pid, {:notify, notification})` hands an Ash notification on to the table, as a page
  does with the realtime broadcasts it receives.
  """

  use Phoenix.LiveView

  alias MishkaGervaz.Table.Web.UrlSync

  alias MishkaGervaz.Test.Web.{
    DeskItem,
    FeedItem,
    GatedItem,
    KeptItem,
    LedgerItem,
    MixedItem,
    OffsetItem,
    PickItem,
    PlainItem,
    QueueItem,
    ShelfItem,
    TallyItem
  }

  @master %{id: "master-1", site_id: nil, role: :admin}

  @impl true
  def mount(params, _session, socket) do
    if connected?(socket), do: Phoenix.PubSub.subscribe(MishkaGervaz.Test.PubSub, "tally_page")

    new_socket =
      socket
      |> assign(
        current_user: user(params),
        activity: 0,
        heard: 0,
        handed: 0,
        pass: params["pass"] == "1",
        picked: nil,
        fixed: params["fixed"] && %{status: params["fixed"]},
        url_state: nil
      )
      |> MishkaGervaz.Table.Realtime.attach(halt: params["pass"] not in ["1", "see"])

    {:ok, new_socket}
  end

  defp user(%{"site" => site_id}), do: %{id: "admin-1", site_id: site_id, role: :admin}
  defp user(_params), do: @master

  @impl true
  def handle_params(_params, _uri, %{assigns: %{live_action: :bare}} = socket),
    do: {:noreply, socket}

  def handle_params(params, uri, socket) do
    resource = resource(socket.assigns.live_action)
    {:noreply, assign(socket, :url_state, UrlSync.decode(params, uri, resource))}
  end

  @impl true
  def handle_event(event, _params, socket) when event in ["add_item", "copy_item"],
    do: {:noreply, update(socket, :activity, &(&1 + 1))}

  def handle_event("pick_row", %{"title" => title}, socket),
    do: {:noreply, assign(socket, :picked, title)}

  @impl true
  def handle_info(:activity, socket), do: {:noreply, update(socket, :activity, &(&1 + 1))}

  def handle_info({:row_action, "mark", _payload}, socket),
    do: {:noreply, update(socket, :activity, &(&1 + 1))}

  def handle_info({:form_saved, _mode, record}, socket) do
    MishkaGervaz.Table.Web.Live.close_drawer("items", record)
    {:noreply, socket}
  end

  def handle_info({:notify, notification}, socket) do
    send_update(MishkaGervaz.Table.Web.Live, id: "items", pubsub_notification: notification)
    {:noreply, socket}
  end

  def handle_info(%Phoenix.Socket.Broadcast{} = broadcast, socket) do
    if socket.assigns.pass, do: MishkaGervaz.Table.Realtime.forward(broadcast)
    {:noreply, update(socket, :heard, &(&1 + 1))}
  end

  def handle_info({:tally_realtime, _id}, socket),
    do: {:noreply, update(socket, :handed, &(&1 + 1))}

  def handle_info(:recount, socket) do
    MishkaGervaz.Table.Web.Live.recount("items")
    {:noreply, socket}
  end

  def handle_info({:touch, ids}, socket) do
    MishkaGervaz.Table.Web.Live.touch("items", ids)
    {:noreply, socket}
  end

  def handle_info({:touch, ids, opts}, socket) do
    MishkaGervaz.Table.Web.Live.touch("items", ids, opts)
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.live_component
      module={MishkaGervaz.Table.Web.Live}
      id="items"
      resource={resource(@live_action)}
      current_user={@current_user}
      url_state={@url_state}
      url_sync={@live_action not in [:keeps_url, :bare]}
      fixed_filters={@fixed}
    >
      <:rail>
        <p id="activity">{@activity}</p>
        <p id="heard">{@heard}</p>
        <p id="handed">{@handed}</p>
        <p id="picked">{@picked}</p>
      </:rail>
      <:before_table :let={table} :if={@live_action == :queue}>
        <div id="pick-tiles">
          <button
            :for={value <- ~w(open done held)}
            id={"tile-" <> value}
            type="button"
            phx-click="set_filter"
            phx-value-name="pick"
            phx-value-value={if table.state.filter_values[:pick] == value, do: "", else: value}
            phx-target={table.myself}
            aria-pressed={to_string(table.state.filter_values[:pick] == value)}
          >
            {value} {table.state.filter_counts[:pick][value] || 0}
          </button>
          <span id="tile-titles">{Enum.join(table.state.filter_counts[:pick]["titles"] || [], ",")}</span>
        </div>
      </:before_table>
      <:table_footer :let={counts} :if={@live_action in [:shelf, :offset, :ledger]}>
        <span id="counts">{counts.shown} of {counts.total}</span>
        <span :if={counts.more?} id="more">more</span>
        <button id="add-item" type="button" phx-click="add_item">Add item</button>
        <button
          :if={@live_action == :ledger}
          id="older"
          type="button"
          phx-click={MishkaGervaz.Table.Web.Live.load_more("items")}
        >
          Older
        </button>
      </:table_footer>
    </.live_component>
    """
  end

  defp resource(:feed), do: FeedItem
  defp resource(:kept), do: KeptItem
  defp resource(:mixed), do: MixedItem
  defp resource(:plain), do: PlainItem
  defp resource(:offset), do: OffsetItem
  defp resource(:shelf), do: ShelfItem
  defp resource(:desk), do: DeskItem
  defp resource(:ledger), do: LedgerItem
  defp resource(:tally), do: TallyItem
  defp resource(:queue), do: QueueItem
  defp resource(:pick), do: PickItem
  defp resource(_items), do: GatedItem
end
