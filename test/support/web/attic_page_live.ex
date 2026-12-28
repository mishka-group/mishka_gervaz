# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Web.ChipAdapter do
  @moduledoc """
  A UI adapter of an extension that draws a `:tabs` filter as chips (`filter_tabs/1`): one button
  per option, which picks it and, pressed again, takes the filter off, and a hidden input that keeps
  the filter in the table's filter form.
  """

  use MishkaGervaz.Behaviours.UIAdapter

  def filter_tabs(assigns) do
    ~H"""
    <div id={@id} role="group" aria-label={@label} data-role="chips">
      <input type="hidden" name={@name} value={@value} />
      <button
        :for={chip <- @options}
        id={chip.id}
        type="button"
        phx-click={chip.on_press}
        data-value={chip.value}
        aria-pressed={to_string(chip.picked?)}
      >
        {chip.label} {if @counting?, do: "...", else: chip.count}
      </button>
    </div>
    """
  end
end

defmodule MishkaGervaz.Test.Web.AtticPageLive do
  @moduledoc """
  A page with one table of `MishkaGervaz.Test.Web.AtticItem`, `#attic`, read by a master, or with
  `?site=<id>` by that site's admin, who may not open its archive.

    * `/attic` - the table writes its own URL.
    * `/attic/own` - the page owns its URL, with names of its own (`?scope=archived&state=done`),
      and hands the table what it says as `url_state`; the table draws its tabs with
      `MishkaGervaz.Test.Web.ChipAdapter`.

  `#tick-page` sends the table `toggle_select_page`. `#picks` shows how often the table's
  `on_select` hook ran and how many rows it named last, and `#told` the last row event the table sent
  the page. `?fixed=<status>` fixes the table's status.
  """

  use Phoenix.LiveView

  alias MishkaGervaz.Table.Web.UrlSync
  alias MishkaGervaz.Test.Web.{AtticItem, ChipAdapter}
  alias Phoenix.LiveView.JS

  @impl true
  def mount(params, _session, socket) do
    new_socket =
      assign(socket,
        current_user: %{id: "reader-1", site_id: params["site"], role: :admin},
        fixed: params["fixed"] && %{status: params["fixed"]},
        url_state: nil,
        picks: "0:0",
        told: nil,
        hooked: 0
      )

    {:ok, new_socket}
  end

  @impl true
  def handle_params(params, uri, socket) do
    url_state =
      params |> UrlSync.decode(uri, AtticItem) |> own(params, socket.assigns.live_action)

    {:noreply, assign(socket, :url_state, url_state)}
  end

  defp own(url_state, _params, :writes_url), do: url_state

  defp own(url_state, params, :owns_url) do
    filters = if params["state"], do: %{status: params["state"]}, else: %{}
    status = if params["scope"] == "archived", do: :archived, else: :active
    %{url_state | filters: filters, archive_status: status}
  end

  @impl true
  def handle_info({:attic_picks, count}, socket) do
    hooked = socket.assigns.hooked + 1
    {:noreply, assign(socket, hooked: hooked, picks: "#{hooked}:#{count}")}
  end

  def handle_info({:row_action, event, _payload}, socket),
    do: {:noreply, assign(socket, :told, event)}

  def handle_info({:expand_row, _id}, socket), do: {:noreply, assign(socket, :told, "expand_row")}

  @impl true
  def render(assigns) do
    ~H"""
    <p id="picks">{@picks}</p>
    <p id="told">{@told}</p>
    <button id="tick-page" type="button" phx-click={JS.push("toggle_select_page", target: "#attic")}>
      Tick the page
    </button>
    <.live_component
      module={MishkaGervaz.Table.Web.Live}
      id="attic"
      resource={AtticItem}
      current_user={@current_user}
      url_state={@url_state}
      url_sync={@live_action == :writes_url}
      ui_adapter={if @live_action == :owns_url, do: ChipAdapter}
      fixed_filters={@fixed}
    />
    """
  end
end
