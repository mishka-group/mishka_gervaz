defmodule MishkaGervaz.Test.Web.HookPageLive do
  @moduledoc """
  A page with the form of `MishkaGervaz.Test.Web.HookItem`, a top-level `:key_map`. A saved record's
  title shows in `#saved`, and the test process is sent `{:hook_saved, record}`.
  """

  use Phoenix.LiveView

  @master %{id: "master-1", site_id: nil, role: :admin}

  @impl true
  def mount(_params, session, socket),
    do: {:ok, assign(socket, saved: nil, master: @master, test: session["test"])}

  @impl true
  def handle_info({:form_saved, _mode, record}, socket) do
    socket.assigns.test && send(socket.assigns.test, {:hook_saved, record})
    {:noreply, assign(socket, :saved, record.title)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <p id="saved">{@saved}</p>
    <.live_component
      module={MishkaGervaz.Form.Web.Live}
      id="hook"
      resource={MishkaGervaz.Test.Web.HookItem}
      current_user={@master}
    />
    """
  end
end
