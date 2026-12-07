defmodule MishkaGervaz.Table.Web.MountUIAdapterLiveTest do
  @moduledoc """
  A table mounted with `ui_adapter` draws with that adapter, while another mount of the same
  resource keeps the resource's own (`MishkaGervaz.Test.Web.PlainItem`, Tailwind).
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.PlainItem

  @endpoint MishkaGervaz.Test.Web.Endpoint

  defmodule MarkedAdapter do
    use MishkaGervaz.Behaviours.UIAdapter

    def cell_text(assigns) do
      ~H"""
      <span data-adapter="mount">{@text}</span>
      """
    end
  end

  defmodule TwoMounts do
    use Phoenix.LiveView

    def mount(_params, _session, socket), do: {:ok, socket}

    def render(assigns) do
      ~H"""
      <div id="own">
        <.live_component
          module={MishkaGervaz.Table.Web.Live}
          id="own-items"
          resource={PlainItem}
          url_sync={false}
        />
      </div>
      <div id="marked">
        <.live_component
          module={MishkaGervaz.Table.Web.Live}
          id="marked-items"
          resource={PlainItem}
          ui_adapter={MarkedAdapter}
          url_sync={false}
        />
      </div>
      """
    end
  end

  setup do
    on_exit(fn -> PlainItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)
    Ash.create!(PlainItem, %{title: "apple"})
    :ok
  end

  test "the mount that names an adapter draws with it; the other keeps the resource's" do
    {:ok, view, _html} = live_isolated(build_conn(), TwoMounts)
    render_async(view)

    assert has_element?(view, ~s|#marked [data-adapter="mount"]|, "apple")
    refute has_element?(view, ~s|#own [data-adapter="mount"]|)
    assert render(view) =~ ~r/id="own".*apple/s
  end
end
