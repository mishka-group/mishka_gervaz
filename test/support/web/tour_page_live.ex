defmodule MishkaGervaz.Test.Web.TourPageLive do
  @moduledoc """
  A page with the form of `MishkaGervaz.Test.Web.TourItem`, free tabs that draw Next.

  On `/tours` the form draws its own submit row. On `/tours/window` it sits in the Tailwind
  adapter's window, `#tour-window`, mounted with `submit={:external}` and `notify_step`, and the
  page draws one bar in the window's footer: a note, Cancel, Next (`#tour-next`, while
  `MishkaGervaz.Form.Web.Live.step_after/2` names a tab) and Create (`#tour-create`), which submits
  the form by its `form` attribute. A saved record's title shows in `#saved`, the tab the form told
  the page it is on in `#step`.
  """

  use Phoenix.LiveView

  alias MishkaGervaz.Form.Web.Live
  alias MishkaGervaz.Test.Web.TourItem
  alias MishkaGervaz.UIAdapters.Tailwind

  @master %{id: "master-1", site_id: nil, role: :admin}

  @impl true
  def mount(_params, _session, socket),
    do: {:ok, assign(socket, saved: nil, step: nil, master: @master)}

  @impl true
  def handle_info({:form_saved, _mode, record}, socket),
    do: {:noreply, assign(socket, :saved, record.title)}

  def handle_info({:form_step, "tour", step}, socket),
    do: {:noreply, assign(socket, :step, step)}

  @impl true
  def render(%{live_action: :window} = assigns) do
    ~H"""
    <p id="saved">{@saved}</p>
    <p id="step">{@step}</p>
    <Tailwind.window id="tour-window" show={true} title="New tour">
      <.live_component
        module={Live}
        id="tour"
        resource={TourItem}
        current_user={@master}
        submit={:external}
        notify_step={true}
      />
      <:footer>
        <p class="me-auto">Nothing is published yet.</p>
        <button id="tour-cancel" type="button">Cancel</button>
        <button
          :if={Live.step_after(TourItem, @step)}
          id="tour-next"
          type="button"
          phx-click={Live.next_step("tour")}
        >
          Next
        </button>
        <button id="tour-create" type="submit" form="tour-form">Create</button>
      </:footer>
    </Tailwind.window>
    """
  end

  def render(assigns) do
    ~H"""
    <p id="saved">{@saved}</p>
    <.live_component module={Live} id="tour" resource={TourItem} current_user={@master} />
    """
  end
end
