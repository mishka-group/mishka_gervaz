defmodule MishkaGervaz.Form.Web.AltMenuEscapeLiveTest do
  @moduledoc """
  The caret menu of other ways to create (`submit_alternatives`) in a form inside a drawer
  (`/crates/drawer`): while it is shown, its colocated hook takes Escape on the window in the
  capture phase, before LiveView's window bindings, so the drawer around the form does not close or
  ask to on the same key. LiveViewTest runs no hook, so the hook is proven by its markup and its
  JavaScript; the menu keeps its own window binding (a client-only hide), and the drawer's Escape
  stays a push a test can press.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @menu "#crate-submit-alternatives"

  test "the menu runs the hook that takes its Escape ahead of the drawer, and keeps its own binding" do
    {:ok, view, _html} = live(build_conn(), "/crates/drawer")
    render_async(view)

    assert has_element?(view, "#crate-drawer-panel " <> @menu)

    assert view |> element(@menu) |> render() =~
             ~s(phx-hook="MishkaGervaz.Form.Templates.Standard.AltMenu")

    assert view |> element(@menu) |> render() =~ ~s(phx-window-keydown=)
    assert view |> element("#asked") |> render() =~ ">0<"

    view |> element("#crate-drawer-panel") |> render_keydown(%{"key" => "Escape"})
    assert view |> element("#asked") |> render() =~ ">1<"
  end

  test "the hook listens on the window in the capture phase and acts only while the menu is shown" do
    [js] =
      [
        Mix.Project.build_path(),
        "phoenix-colocated/mishka_gervaz/MishkaGervaz.Form.Templates.Standard/*.js"
      ]
      |> Path.join()
      |> Path.wildcard()
      |> Enum.map(&File.read!/1)
      |> Enum.filter(&(&1 =~ "-toggle"))

    assert js =~ ~s|window.addEventListener("keydown", this.escape, true)|
    assert js =~ ~s|window.removeEventListener("keydown", this.escape, true)|
    assert js =~ "stopImmediatePropagation"
    assert js =~ "getClientRects().length === 0"
  end
end
