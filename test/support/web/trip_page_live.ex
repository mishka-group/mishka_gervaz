# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Web.TripPageLive do
  @moduledoc """
  A page with the form of `MishkaGervaz.Test.Web.TripItem`; opened with `?id=<id>` it edits that
  record. The test process is sent what the form's `on_validate` hook heard, `{:trip_heard, params}`,
  and the saved record, `{:trip_saved, record}`.
  """

  use Phoenix.LiveView

  @master %{id: "master-1", site_id: nil, role: :admin}

  @impl true
  def mount(params, session, socket),
    do: {:ok, assign(socket, master: @master, record_id: params["id"], test: session["test"])}

  @impl true
  def handle_info({:form_saved, _mode, record}, socket) do
    send(socket.assigns.test, {:trip_saved, record})
    {:noreply, socket}
  end

  def handle_info({:trip_heard, _params} = heard, socket) do
    send(socket.assigns.test, heard)
    {:noreply, socket}
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <.live_component
      module={MishkaGervaz.Form.Web.Live}
      id="trip"
      resource={MishkaGervaz.Test.Web.TripItem}
      current_user={@master}
      record_id={@record_id}
    />
    """
  end
end
