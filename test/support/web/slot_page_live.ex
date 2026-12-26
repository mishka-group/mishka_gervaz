# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Web.SlotPageLive do
  @moduledoc """
  A page with one `MishkaGervaz.Form.Web.Live` form of `MishkaGervaz.Test.Web.SlotItem`, mounted the
  way an admin page mounts one. Opened with `?id=<id>`, the form edits that record. Whether it holds
  changes shows in `#dirty`.
  """

  use Phoenix.LiveView

  @master %{id: "master-1", site_id: nil, role: :admin}

  @impl true
  def mount(params, _session, socket),
    do: {:ok, assign(socket, record_id: params["id"], dirty?: false)}

  @impl true
  def handle_info({:form_dirty, "slot", dirty?}, socket),
    do: {:noreply, assign(socket, :dirty?, dirty?)}

  def handle_info(_message, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :master, @master)

    ~H"""
    <p id="dirty">{to_string(@dirty?)}</p>
    <.live_component
      module={MishkaGervaz.Form.Web.Live}
      id="slot"
      resource={MishkaGervaz.Test.Web.SlotItem}
      current_user={@master}
      record_id={@record_id}
      notify_dirty={true}
    />
    """
  end
end
