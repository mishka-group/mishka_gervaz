defmodule MishkaGervaz.Table.Web.FilterBarLiveTest do
  @moduledoc """
  A table's filters drawn without the table (`MishkaGervaz.Table.Web.FilterBar`), for a page that
  lists its rows itself (`MishkaGervaz.Test.Web.FilterPageLive` on `/lines`, rows keyed by `seq`):
  the filter bar shows the values the page hands it, tells the page each change the reader makes
  and nothing else, keeps a master-only filter from a site's admin, and leaves out the filters that
  read rows of their own.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  @endpoint MishkaGervaz.Test.Web.Endpoint

  defp open(path) do
    {:ok, view, _html} = live(build_conn(), path)
    view
  end

  defp chosen(view),
    do: view |> element("#chosen") |> render() |> LazyHTML.from_fragment() |> LazyHTML.text()

  test "draws the values the page hands it, and the page's own actions beside them" do
    view = open("/lines?q=disk&by=person")

    assert has_element?(view, ~s(#lines-filters input[name="q"][value="disk"]))

    assert has_element?(
             view,
             ~s(#lines-filters select[name="by"] option[value="person"][selected])
           )

    assert has_element?(view, "#lines-filters #filter-action", "Export")
  end

  test "tells the page what the reader typed and chose, and the page's values come back" do
    view = open("/lines")

    view |> form("#lines-filters form", %{"q" => "disk", "by" => "engine"}) |> render_change()

    assert_patch(view, "/lines?by=engine&q=disk")
    assert chosen(view) =~ ~s({"by", "engine"})
    assert chosen(view) =~ ~s({"q", "disk"})
    assert has_element?(view, ~s(#lines-filters input[name="q"][value="disk"]))
    assert view |> element("#heard") |> render() =~ "1"
  end

  test "a push that changes nothing tells the page nothing" do
    view = open("/lines?q=disk")

    view |> form("#lines-filters form", %{"q" => "disk"}) |> render_change()

    assert view |> element("#heard") |> render() =~ "0"
  end

  test "set_filter sets one filter and keeps the rest; clear_filters clears them all" do
    view = open("/lines?q=disk")

    bar = with_target(view, "#lines-filters")

    render_click(bar, "set_filter", %{"name" => "level", "value" => "error"})
    assert_patch(view, "/lines?level=error&q=disk")

    render_click(bar, "set_filter", %{"name" => "nothing", "value" => "x"})
    assert view |> element("#heard") |> render() =~ "1"

    render_click(bar, "clear_filters", %{})
    assert_patch(view, "/lines?")
    assert chosen(view) == "[]"
  end

  test "a master sees and sets the master-only filter; a site's admin neither sees nor sets it" do
    master = open("/lines")
    assert has_element?(master, ~s(#lines-filters select[name="site"]))

    master |> form("#lines-filters form", %{"site" => "blog"}) |> render_change()
    assert_patch(master, "/lines?site=blog")

    admin = open("/lines?as=shop")
    refute has_element?(admin, ~s(#lines-filters select[name="site"]))

    admin
    |> with_target("#lines-filters")
    |> render_change("filter", %{"q" => "disk", "site" => "blog"})

    assert_patch(admin, "/lines?as=shop&q=disk")
  end

  test "leaves out a relation filter and a tabs filter that counts its options" do
    view = open("/lines")

    refute has_element?(view, ~s(#lines-filters [name="owner"]))
    refute has_element?(view, ~s(#lines-filters [name="kind"]))
    assert has_element?(view, ~s(#lines-filters [name="level"]))
  end
end
