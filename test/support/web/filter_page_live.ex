defmodule MishkaGervaz.Test.Web.FilterPageLive do
  @moduledoc """
  A page that lists `MishkaGervaz.Test.Web.LineItem` itself and draws its table's filters with a
  `MishkaGervaz.Table.Web.FilterBar`, as a page with its own stream does: the values live in the
  URL, the filter bar's `{:gervaz_filter, id, values}` patches it, and the page hands the values
  back. `#chosen` shows the values the page holds and `#heard` how many changes it heard. A master
  opens it; `?as=<id>` opens it as that site's admin.
  """

  use Phoenix.LiveView

  @names ~w(q by site level kind owner item)

  @impl true
  def mount(params, _session, socket) do
    user =
      case params do
        %{"as" => site_id} -> %{id: "admin-1", site_id: site_id, role: :admin}
        _master -> %{id: "master-1", site_id: nil, role: :admin}
      end

    {:ok, assign(socket, current_user: user, values: %{}, heard: 0, as: nil)}
  end

  @impl true
  def handle_params(params, _uri, socket),
    do: {:noreply, assign(socket, values: Map.take(params, @names), as: params["as"])}

  @impl true
  def handle_info({:gervaz_filter, "lines-filters", values}, socket) do
    query = Map.new(values, fn {name, value} -> {to_string(name), value} end)

    new_socket =
      socket
      |> update(:heard, &(&1 + 1))
      |> push_patch(to: "/lines?" <> URI.encode_query(as(query, socket.assigns.as)))

    {:noreply, new_socket}
  end

  defp as(query, nil), do: query
  defp as(query, site_id), do: Map.put(query, "as", site_id)

  @impl true
  def render(assigns) do
    ~H"""
    <.live_component
      module={MishkaGervaz.Table.Web.FilterBar}
      id="lines-filters"
      resource={MishkaGervaz.Test.Web.LineItem}
      current_user={@current_user}
      values={@values}
    >
      <:filter_actions>
        <span id="filter-action">Export</span>
      </:filter_actions>
    </.live_component>
    <p id="chosen">{@values |> Enum.sort() |> inspect()}</p>
    <p id="heard">{@heard}</p>
    """
  end
end
