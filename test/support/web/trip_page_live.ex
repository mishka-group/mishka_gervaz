# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Web.TripPageLive do
  @moduledoc """
  A page with the form of `MishkaGervaz.Test.Web.TripItem`; opened with `?id=<id>` it edits that
  record. With `?follow=1` it keeps the title and the project the form heard and passes them back as
  the form's `defaults`, as a page that holds a form's answers over a reload does. A `{:put, values}`
  it is sent puts them into the form. The test process is sent what the form's `on_validate` hook
  heard, `{:trip_heard, params}`, and the saved record, `{:trip_saved, record}`.
  """

  use Phoenix.LiveView

  @master %{id: "master-1", site_id: nil, role: :admin}

  @impl true
  def mount(params, session, socket) do
    new_socket =
      assign(socket,
        master: @master,
        record_id: params["id"],
        test: session["test"],
        follow?: params["follow"] == "1",
        defaults: %{}
      )

    {:ok, new_socket}
  end

  @impl true
  def handle_info({:form_saved, _mode, record}, socket) do
    send(socket.assigns.test, {:trip_saved, record})
    {:noreply, socket}
  end

  def handle_info({:trip_heard, params} = heard, socket) do
    send(socket.assigns.test, heard)
    {:noreply, follow(socket, params)}
  end

  def handle_info({:put, values}, socket) do
    MishkaGervaz.Form.Web.Live.put_values("trip", values)
    {:noreply, socket}
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp follow(%{assigns: %{follow?: true}} = socket, %{"form" => form}) do
    kept = %{title: form["title"], project: form["project"]}
    assign(socket, :defaults, Map.reject(kept, fn {_name, value} -> value in [nil, ""] end))
  end

  defp follow(socket, _params), do: socket

  @impl true
  def render(assigns) do
    ~H"""
    <.live_component
      module={MishkaGervaz.Form.Web.Live}
      id="trip"
      resource={MishkaGervaz.Test.Web.TripItem}
      current_user={@master}
      record_id={@record_id}
      defaults={@defaults}
    />
    """
  end
end
