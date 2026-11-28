defmodule MishkaGervaz.Test.Web.ViewsPageLive do
  @moduledoc """
  A page with three tables of `MishkaGervaz.Test.Resources.ViewedOrder`: `#orders` draws the table
  itself, `#refunds` its `:refunds` view and `#latest` its `:latest` view.
  """

  use Phoenix.LiveView

  alias MishkaGervaz.Test.Resources.ViewedOrder

  @master %{id: "master-1", site_id: nil, role: :admin}

  @impl true
  def mount(_params, _session, socket), do: {:ok, assign(socket, :current_user, @master)}

  @impl true
  def render(assigns) do
    ~H"""
    <.live_component
      module={MishkaGervaz.Table.Web.Live}
      id="orders"
      resource={ViewedOrder}
      current_user={@current_user}
    />
    <.live_component
      module={MishkaGervaz.Table.Web.Live}
      id="refunds"
      resource={ViewedOrder}
      view={:refunds}
      current_user={@current_user}
    />
    <.live_component
      module={MishkaGervaz.Table.Web.Live}
      id="latest"
      resource={ViewedOrder}
      view={:latest}
      current_user={@current_user}
    />
    """
  end
end
