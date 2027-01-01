# SPDX-FileCopyrightText: 2027 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Web.FoldPageLive do
  @moduledoc """
  A page with a table of `MishkaGervaz.Test.Web.FoldItem`, `#folds`, whose unfolded row holds the
  forms of that row, each a live component in the template the page sends as `expanded_html`:

    * `#fold-form`, always there, mounted with `notify_dirty`; what it tells the page shows in
      `#dirty`;
    * with `?second=1` a second one, `#fold-second`, drawn in a comprehension.
  """

  use Phoenix.LiveView

  alias MishkaGervaz.Form
  alias MishkaGervaz.Table
  alias MishkaGervaz.Test.Web.FoldItem

  @master %{id: "master-1", site_id: nil, role: :admin}

  @impl true
  def mount(params, _session, socket) do
    others = if params["second"] == "1", do: ["fold-second"], else: []
    {:ok, assign(socket, current_user: @master, others: others, dirty: false)}
  end

  @impl true
  def handle_info({:expand_row, id}, socket) do
    forms = socket.assigns |> Map.take([:current_user, :others]) |> Map.put(:record_id, id)
    send_update(Table.Web.Live, id: "folds", expanded_html: row_forms(forms))
    {:noreply, socket}
  end

  def handle_info({:form_dirty, "fold-form", dirty?}, socket),
    do: {:noreply, assign(socket, :dirty, dirty?)}

  defp row_forms(assigns) do
    ~H"""
    <div id="row-forms">
      <.live_component
        module={Form.Web.Live}
        id="fold-form"
        resource={FoldItem}
        current_user={@current_user}
        record_id={@record_id}
        notify_dirty
      />
      <section :for={id <- @others}>
        <.live_component
          module={Form.Web.Live}
          id={id}
          resource={FoldItem}
          current_user={@current_user}
          record_id={@record_id}
        />
      </section>
    </div>
    """
  end

  @impl true
  def render(assigns) do
    ~H"""
    <p id="dirty">{@dirty}</p>
    <.live_component
      module={Table.Web.Live}
      id="folds"
      resource={FoldItem}
      current_user={@current_user}
    />
    """
  end
end
