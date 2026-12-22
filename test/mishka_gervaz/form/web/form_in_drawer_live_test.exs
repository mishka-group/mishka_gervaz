defmodule MishkaGervaz.Form.Web.FormInDrawerLiveTest do
  @moduledoc """
  A form in the Tailwind adapter's drawer, on a page that keeps the form's `{:form_dirty, …}`
  (`MishkaGervaz.Test.Web.PlanPageLive` on `/plans/drawer`).

  The drawer's close button and backdrop ask "Discard your changes?" only while the form holds
  changes, and Escape closes it only while it holds none. Its close runs the page's `close_drawer`,
  which takes it away. Its tabs and its submit row stay in view while its fields scroll. A form that
  starts over in it draws a new `<form>`, which takes the focus the drawer's open gave the old one,
  unless the drawer marks another element as the one to focus, or the page names the form's field.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.PlanItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @close ~s|#plan-drawer [data-role="gervaz-panel-close"]|
  @question "Discard your changes?"

  setup do
    on_exit(fn -> PlanItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)
  end

  defp open do
    {:ok, view, _html} = live(build_conn(), "/plans/drawer")
    render_async(view)
    view
  end

  # The elements the drawer's open runs `focus_first` on, found in the page as the browser finds them.
  defp focused_on_open(view, drawer \\ "#plan-drawer") do
    doc = view |> render() |> LazyHTML.from_fragment()
    [mounted] = doc |> LazyHTML.query(drawer) |> LazyHTML.attribute("phx-mounted")

    [selector] =
      for ["focus_first", %{"to" => to}] <- Jason.decode!(mounted), do: to

    doc |> LazyHTML.query(selector) |> LazyHTML.attribute("id")
  end

  # The elements the form's `<form>` runs `focus_first` on as it is drawn.
  defp focused_on_draw(view, form \\ "form#plan-form") do
    doc = view |> render() |> LazyHTML.from_fragment()
    [mounted] = doc |> LazyHTML.query(form) |> LazyHTML.attribute("phx-mounted")

    [selector] =
      for ["focus_first", %{"to" => to}] <- Jason.decode!(mounted), do: to

    doc |> LazyHTML.query(selector) |> LazyHTML.attribute("id")
  end

  defp push_reset(view) do
    view |> with_target("#plan-form-wrapper") |> render_hook("reset", %{})
    render(view)
  end

  test "the form stands in the drawer's panel" do
    view = open()

    assert has_element?(view, "#plan-drawer-panel[role=dialog] #plan-form")
    assert has_element?(view, "#plan-drawer-title", "Edit plan")
  end

  test "keeps its tabs at the top of the drawer's body and its submit row at the bottom" do
    view = open()
    doc = view |> render() |> LazyHTML.from_fragment()
    body = ~s|#plan-drawer-body[data-role="gervaz-panel-body"]|

    # The body is the scroll box, so it takes the panel's rounded bottom corners and clips the
    # strip under the sticky submit row to them.
    [body_class] = doc |> LazyHTML.query(body) |> LazyHTML.attribute("class")
    assert body_class =~ "[border-bottom-left-radius:inherit]"
    assert body_class =~ "[border-bottom-right-radius:inherit]"

    # A field focused as a refused save moves the reader to it is scrolled clear of the sticky tabs
    # and submit row, with its label and its error in view.
    assert body_class =~ "scroll-pt-24"
    assert body_class =~ "scroll-pb-28"

    for {piece, inside, edge} <- [
          {"gervaz-form-steps", ~s|[role="tablist"]|, "top-0"},
          {"gervaz-form-submit", ~s|button[type="submit"]|, "bottom-0"}
        ] do
      selector = ~s|#{body} [data-role="#{piece}"]|
      assert has_element?(view, "#{selector} #{inside}")
      [class] = doc |> LazyHTML.query(selector) |> LazyHTML.attribute("class")
      assert class =~ "in-data-[role=gervaz-panel-body]:sticky"
      assert class =~ "in-data-[role=gervaz-panel-body]:#{edge} "
    end
  end

  test "opening it focuses the first field of the current tab, not the tab buttons above it" do
    view = open()

    assert focused_on_open(view) == ["plan-step-basics"]
    assert has_element?(view, "#plan-step-basics input")

    view |> element(~s|#plan-tab-publishing|) |> render_click()

    assert focused_on_open(view) == ["plan-step-publishing"]
  end

  test "a reset an opener pushes draws a new form that focuses what the drawer's open focused" do
    view = open()
    view |> form("#plan-form", %{"form" => %{"title" => "Half typed"}}) |> render_change()
    view |> element(~s|#plan-tab-publishing|) |> render_click()

    push_reset(view)

    assert has_element?(view, "form#plan-form")
    refute has_element?(view, ~s|#plan-form input[value="Half typed"]|)
    assert focused_on_draw(view) == ["plan-step-basics"]
    assert focused_on_draw(view) == focused_on_open(view)
  end

  test "a mark elsewhere in the panel keeps the focus: the form below it takes none as it is drawn" do
    {:ok, view, _html} = live(build_conn(), "/crates/drawer?list=1")
    render_async(view)

    assert focused_on_open(view, "#crate-drawer") == ["crate-list"]
    assert has_element?(view, "#crate-drawer-body form#crate-form")
    assert focused_on_draw(view, "form#crate-form") == []

    {:ok, view, _html} = live(build_conn(), "/crates/drawer")
    render_async(view)

    assert focused_on_draw(view, "form#crate-form") == ["crate-form"]
  end

  test "a page that names the field to open on has the drawer and the drawn form focus it" do
    {:ok, view, _html} = live(build_conn(), "/crates/drawer?focus=weight")
    render_async(view)

    assert focused_on_open(view, "#crate-drawer") == ["crate-field-weight"]
    assert focused_on_draw(view, "form#crate-form") == ["crate-field-weight"]
    assert has_element?(view, "#crate-field-weight input[name='form[weight]']")
  end

  test "a field to open on of another tab gives way to the tab that is open, until its own opens" do
    {:ok, view, _html} = live(build_conn(), "/plans/drawer?focus=discount")
    render_async(view)

    assert "plan-step-basics" in focused_on_open(view)

    view |> element(~s|#plan-tab-pricing|) |> render_click()

    assert focused_on_open(view) == ["plan-field-discount"]
  end

  test "a field to open on the form does not draw leaves the focus on its first one" do
    {:ok, view, _html} = live(build_conn(), "/crates/drawer?focus=gone")
    render_async(view)

    assert focused_on_draw(view, "form#crate-form") == ["crate-form"]
  end

  test "outside a panel the drawn form focuses nothing" do
    {:ok, view, _html} = live(build_conn(), "/plans")
    render_async(view)

    assert has_element?(view, "form#plan-form")
    assert focused_on_draw(view) == []
  end

  test "asks before it closes only while the form holds changes" do
    view = open()
    refute has_element?(view, "#{@close}[data-confirm]")
    assert has_element?(view, "#plan-drawer-panel[phx-window-keydown]")

    view |> form("#plan-form", %{"form" => %{"title" => "Kit"}}) |> render_change()

    assert has_element?(view, ~s|#{@close}[data-confirm="#{@question}"]|)
    assert has_element?(view, ~s|#plan-drawer-backdrop[data-confirm="#{@question}"]|)
    refute has_element?(view, "#plan-drawer-panel[phx-window-keydown]")
  end

  test "its close runs the page's close_drawer, which takes it away" do
    view = open()

    view |> element(@close) |> render_click()

    refute has_element?(view, "#plan-drawer")
  end
end
