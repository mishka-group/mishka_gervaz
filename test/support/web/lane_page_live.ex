defmodule MishkaGervaz.Test.Web.LanePageLive do
  @moduledoc """
  A page that owns its address, with the table of `MishkaGervaz.Test.Web.LaneItem`: it decodes
  the URL into `url_state` (`?template=lane_board`), and the template switcher's press,
  handed to it as `{:lane_template, name}` by the table's `on_template_switch` hook, is written into
  the URL with its other parameters kept. `#switched` counts those presses.
  """

  use Phoenix.LiveView

  alias MishkaGervaz.Table.Web.UrlSync
  alias MishkaGervaz.Test.Web.LaneItem

  @master %{id: "master-1", site_id: nil, role: :admin}

  @impl true
  def mount(_params, _session, socket),
    do: {:ok, assign(socket, current_user: @master, url_state: nil, params: %{}, switched: 0)}

  @impl true
  def handle_params(params, uri, socket) do
    new_socket =
      socket
      |> assign(:params, params)
      |> assign(:url_state, UrlSync.decode(params, uri, LaneItem))

    {:noreply, new_socket}
  end

  @impl true
  def handle_info({:lane_template, name}, socket) do
    query = socket.assigns.params |> Map.put("template", to_string(name)) |> URI.encode_query()

    new_socket =
      socket
      |> update(:switched, &(&1 + 1))
      |> push_patch(to: "/lanes?" <> query)

    {:noreply, new_socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <p id="switched">{@switched}</p>
    <.live_component
      module={MishkaGervaz.Table.Web.Live}
      id="lanes"
      resource={LaneItem}
      current_user={@current_user}
      url_state={@url_state}
    />
    """
  end
end
