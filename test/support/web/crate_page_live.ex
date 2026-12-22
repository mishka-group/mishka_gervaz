defmodule MishkaGervaz.Test.Web.CratePageLive do
  @moduledoc """
  A page with one `MishkaGervaz.Form.Web.Live` form of `MishkaGervaz.Test.Web.CrateItem`, mounted
  the way an admin page mounts one. Opened with `?id=<id>`, the form edits that record.

  On `/crates/drawer` the form sits in the Tailwind adapter's drawer, `#crate-drawer`, open as the
  page opens. The drawer's close, Escape included, sends the page `ask_close` (its
  `request_close`), as a page that asks "Discard your changes?" before it closes; the page counts
  the closes it was asked for in `#asked`. A new crate there offers one other way to create it, so
  the Save button has its caret menu of alternatives. Opened with `?list=1`, a list the drawer's
  focus goes to, `#crate-list` (`data-panel-focus`), stands above the form, and with `?focus=<field>`
  the form opens on that field.
  """

  use Phoenix.LiveView

  alias MishkaGervaz.Helpers
  alias MishkaGervaz.UIAdapters.Tailwind
  alias Phoenix.LiveView.JS

  @master %{id: "master-1", site_id: nil, role: :admin}

  @impl true
  def mount(params, _session, socket) do
    new_socket =
      assign(socket,
        record_id: params["id"],
        list?: params["list"] == "1",
        focus: params["focus"],
        asked: 0
      )

    {:ok, new_socket}
  end

  @impl true
  def handle_event("ask_close", _params, socket),
    do: {:noreply, update(socket, :asked, &(&1 + 1))}

  @impl true
  def handle_info(_message, socket), do: {:noreply, socket}

  @impl true
  def render(%{live_action: :drawer} = assigns) do
    assigns = assign(assigns, :master, @master)

    ~H"""
    <p id="asked">{@asked}</p>
    <Helpers.dynamic_component
      module={Tailwind}
      function={:drawer}
      id="crate-drawer"
      show={true}
      title="Edit crate"
      request_close={JS.push("ask_close")}
    >
      <div :if={@list?} id="crate-list" data-panel-focus><button type="button">Pick</button></div>
      <.live_component
        module={MishkaGervaz.Form.Web.Live}
        id="crate"
        resource={MishkaGervaz.Test.Web.CrateItem}
        current_user={@master}
        record_id={@record_id}
        focus_field={@focus}
        submit_alternatives={[%{id: "draft", label: "Create and open", navigate: "/crates"}]}
      />
    </Helpers.dynamic_component>
    """
  end

  def render(assigns) do
    assigns = assign(assigns, :master, @master)

    ~H"""
    <.live_component
      module={MishkaGervaz.Form.Web.Live}
      id="crate"
      resource={MishkaGervaz.Test.Web.CrateItem}
      current_user={@master}
      record_id={@record_id}
    />
    """
  end
end
