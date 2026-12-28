# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Table.Web.SelectPageLiveTest do
  @moduledoc """
  `toggle_select_page`, pressed on `MishkaGervaz.Test.Web.AtticPageLive`: the rows the page shows
  are ticked, or unticked when all of them are, with one read of those rows and one run of the
  `on_select` hook, and the picks of other pages stay.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Queries
  alias MishkaGervaz.Test.Web.AtticItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @await 5_000

  setup do
    on_exit(fn -> MishkaGervaz.Test.Ets.stop(AtticItem) end)
    %{items: Enum.map(~w(a b c d), &Ash.create!(AtticItem, %{title: &1}))}
  end

  defp open(path) do
    {:ok, view, _html} = live(build_conn(), path)
    settle(view)
  end

  defp settle(view) do
    render_async(view, @await)
    render_async(view, @await)
    view
  end

  defp tick_page(view), do: view |> element("#tick-page") |> render_click()

  defp box(item), do: ~s|#attic [phx-click="toggle_select"][phx-value-id="#{item.id}"]|
  defp pick(view, item), do: view |> element(box(item)) |> render_click()

  defp ticked(view, items),
    do: for(item <- items, has_element?(view, box(item) <> "[checked]"), do: item.title)

  defp event(view, name), do: view |> with_target("#attic") |> render_click(name, %{})

  test "ticks the rows of the page and no other, and unticks them again", %{items: items} do
    view = open("/attic")

    tick_page(view)
    assert ticked(view, items) == ~w(a b c)
    assert has_element?(view, "#picks", "1:3")

    tick_page(view)
    assert ticked(view, items) == []
    assert has_element?(view, "#picks", "2:0")
  end

  test "ticks the rest of a page with some rows ticked", %{items: [a | _] = items} do
    view = open("/attic")
    pick(view, a)

    tick_page(view)

    assert ticked(view, items) == ~w(a b c)
  end

  test "keeps the picks of another page", %{items: items} do
    view = open("/attic")
    tick_page(view)
    settle(render_patch_to(view, "/attic?attic_page=2"))

    tick_page(view)
    assert ticked(view, items) == ~w(d)
    assert has_element?(view, "#picks", "2:4")

    tick_page(view)
    assert has_element?(view, "#picks", "3:3")
  end

  test "with every row picked, takes the page's rows out and puts them back", %{items: items} do
    view = open("/attic")
    event(view, "toggle_select_all")

    tick_page(view)
    assert ticked(view, items) == []

    tick_page(view)
    assert ticked(view, items) == ~w(a b c)
  end

  test "reads the page's rows once, however many they are" do
    view = open("/attic")

    assert {_html, 1} = Queries.count(fn -> tick_page(view) end)
    assert {_html, 1} = Queries.count(fn -> tick_page(view) end)
  end

  test "an empty page has nothing to tick and reads nothing" do
    view = open("/attic?attic_search=nothing")

    assert {_html, 0} = Queries.count(fn -> tick_page(view) end)
    assert has_element?(view, "#picks", "1:0")
  end

  defp render_patch_to(view, path) do
    render_patch(view, path)
    view
  end
end
