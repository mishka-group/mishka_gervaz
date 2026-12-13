defmodule MishkaGervaz.Table.Web.ReadInProcessLiveTest do
  @moduledoc """
  A table that reads in the LiveView's own process (`read_in_process true`), driven the way a
  reader sees it (`MishkaGervaz.Test.Web.PinItem` on `MishkaGervaz.Test.Web.PinPageLive`): its rows
  are in the first render, before and after the socket connects, and in the render that answers a
  filter; `set_filter` sets one filter and keeps the rest; a mount's `filters` open the table
  with the reader's choices when the page draws it again; and a mount's `fixed_filters` keep it
  to what the page is about, whatever the reader clears.
  """
  use ExUnit.Case, async: true

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  @endpoint MishkaGervaz.Test.Web.Endpoint

  defp shown(view) do
    for pin <- MishkaGervaz.Test.Web.PinItem.pins(),
        has_element?(view, ~s|#pins [id$="-#{pin.id}"]|),
        do: pin.id
  end

  defp search(view, words),
    do: view |> element("#pins form[phx-change='filter']") |> render_change(%{"search" => words})

  test "the rows are in the render before the socket connects, with no loading state" do
    html = build_conn() |> get("/pins") |> html_response(200)

    for title <- ["Desk lamp", "Office chair", "Desk plant", "Kitchen rug"],
        do: assert(html =~ title)

    refute html =~ "data-gervaz-loading"
  end

  test "the rows are in the first connected render, with no read left to wait on" do
    {:ok, view, html} = live(build_conn(), "/pins")

    refute html =~ "data-gervaz-loading"
    assert shown(view) == ["lamp", "chair", "plant", "rug"]
  end

  test "a search answers in the render of its own event" do
    {:ok, view, _html} = live(build_conn(), "/pins")

    search(view, "desk")
    assert shown(view) == ["lamp", "plant"]
  end

  test "set_filter sets one filter and keeps the words in the search box" do
    {:ok, view, _html} = live(build_conn(), "/pins")
    search(view, "desk")

    view |> element("#board-work") |> render_click()
    assert shown(view) == ["lamp"]

    view |> element("#board-home") |> render_click()
    assert shown(view) == ["plant"]
  end

  test "a search keeps the board a set_filter chose, as its filter is not in the form" do
    {:ok, view, _html} = live(build_conn(), "/pins")
    view |> element("#board-home") |> render_click()

    search(view, "rug")
    assert shown(view) == ["rug"]

    search(view, "")
    assert shown(view) == ["plant", "rug"]
  end

  test "set_filter with an empty value clears that filter; a name with no filter changes nothing" do
    {:ok, view, _html} = live(build_conn(), "/pins")
    view |> element("#board-work") |> render_click()
    assert shown(view) == ["lamp", "chair"]

    view |> element("#board-unknown") |> render_click()
    assert shown(view) == ["lamp", "chair"]

    view |> element("#board-every") |> render_click()
    assert shown(view) == ["lamp", "chair", "plant", "rug"]
  end

  test "drawn again, the table opens with the filters its page hands it, heard from on_filter" do
    {:ok, view, _html} = live(build_conn(), "/pins")
    view |> element("#board-home") |> render_click()
    search(view, "rug")

    view |> element("#toggle") |> render_click()
    refute has_element?(view, "#pins")

    view |> element("#toggle") |> render_click()
    assert shown(view) == ["rug"]
    assert view |> element("#pins input[name='search']") |> render() =~ ~s(value="rug")
  end

  test "a mount's fixed_filters keep the table to them, are no filter of the reader's and no clear drops them" do
    {:ok, view, _html} = live(build_conn(), "/pins?fixed=work")
    assert shown(view) == ["lamp", "chair"]
    refute has_element?(view, "#pins", "Clear filters")

    search(view, "rug")
    assert shown(view) == []
    assert has_element?(view, "#pins", "No pin matches")
    assert has_element?(view, "#pins", "Clear filters")

    view
    |> element("#pins form[phx-change='filter']")
    |> render_change(%{"_target" => ["reset"]})

    assert shown(view) == ["lamp", "chair"]
    refute has_element?(view, "#pins", "Clear filters")

    view |> with_target("#pins") |> render_click("clear_filters", %{})
    assert shown(view) == ["lamp", "chair"]
  end

  test "Clear filters and the form's reset tell the page through on_filter, as a filter does" do
    {:ok, view, _html} = live(build_conn(), "/pins")
    view |> element("#board-home") |> render_click()
    search(view, "rug")
    assert view |> element("#filters") |> render() =~ "rug"

    view |> with_target("#pins") |> render_click("clear_filters", %{})
    assert shown(view) == ["lamp", "chair", "plant", "rug"]
    assert view |> element("#filters") |> render() =~ "%{}"

    search(view, "desk")
    assert view |> element("#filters") |> render() =~ "desk"

    view
    |> element("#pins form[phx-change='filter']")
    |> render_change(%{"_target" => ["reset"]})

    assert view |> element("#filters") |> render() =~ "%{}"
  end

  test "remove_filter and set_filter never change a filter the mount fixed" do
    {:ok, view, _html} = live(build_conn(), "/pins?fixed=work")

    view |> with_target("#pins") |> render_click("remove_filter", %{"name" => "board"})
    assert shown(view) == ["lamp", "chair"]

    view |> element("#board-home") |> render_click()
    assert shown(view) == ["lamp", "chair"]

    view |> element("#board-every") |> render_click()
    assert shown(view) == ["lamp", "chair"]
  end

  test "an empty table with only its fixed filters set says its message, not the filtered one" do
    {:ok, view, _html} = live(build_conn(), "/pins?fixed=garden")
    assert shown(view) == []
    assert has_element?(view, "#pins", "No pin yet")
    refute has_element?(view, "#pins", "No pin matches")
  end

  test "the mount's filters are read once: a later render keeps the reader's own choice" do
    {:ok, view, _html} = live(build_conn(), "/pins")
    view |> element("#board-work") |> render_click()

    send(view.pid, {:pins_filtered, %{board: "home"}})
    render(view)

    assert shown(view) == ["lamp", "chair"]
  end
end
