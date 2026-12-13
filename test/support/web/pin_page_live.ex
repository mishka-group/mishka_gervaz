defmodule MishkaGervaz.Test.Web.PinPageLive do
  @moduledoc """
  A page with one table of `MishkaGervaz.Test.Web.PinItem`, `#pins`, shown while `#toggle` has not
  taken it away. Its Work, Home and Every board buttons push the table's `set_filter` event, as a
  custom template's tabs do, and `#board-unknown` pushes it for `shelf`, a filter the table does
  not have. The page keeps the filter values the table's `on_filter` hook sends
  and hands them back as the `filters` the table opens with when `#toggle` draws it again.

  `send(view.pid, {:pins_filtered, values})` hands the page other values, as stale ones: the page
  draws again and hands them to the table it already shows.

  `/pins?fixed=work` mounts the table with the board fixed to `work` (`fixed_filters`), as a page
  about one thing keeps its table to it.
  """

  use Phoenix.LiveView

  alias Phoenix.LiveView.JS

  @master %{id: "master-1", site_id: nil, role: :admin}

  @impl true
  def mount(params, _session, socket) do
    fixed = if params["fixed"], do: %{board: params["fixed"]}, else: nil
    new_socket = assign(socket, shown?: true, filters: %{}, fixed: fixed)
    {:ok, new_socket}
  end

  @impl true
  def handle_event("toggle", _params, socket),
    do: {:noreply, update(socket, :shown?, &(not &1))}

  @impl true
  def handle_info({:pins_filtered, values}, socket),
    do: {:noreply, assign(socket, :filters, values)}

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :master, @master)

    ~H"""
    <p id="filters">{inspect(@filters)}</p>
    <button id="toggle" type="button" phx-click="toggle">Toggle</button>
    <button
      :for={
        {id, name, value} <- [
          {"work", "board", "work"},
          {"home", "board", "home"},
          {"every", "board", ""},
          {"unknown", "shelf", "top"}
        ]
      }
      id={"board-#{id}"}
      type="button"
      phx-click={JS.push("set_filter", value: %{name: name, value: value}, target: "#pins")}
    >
      {id}
    </button>
    <.live_component
      :if={@shown?}
      module={MishkaGervaz.Table.Web.Live}
      id="pins"
      resource={MishkaGervaz.Test.Web.PinItem}
      current_user={@master}
      filters={@filters}
      fixed_filters={@fixed}
    />
    """
  end
end
