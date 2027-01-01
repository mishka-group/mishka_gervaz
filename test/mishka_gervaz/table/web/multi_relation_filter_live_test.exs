defmodule MishkaGervaz.Table.Web.MultiRelationFilterLiveTest do
  @moduledoc """
  A `:search_multi` relation filter of a table on its page (`owners` of
  `MishkaGervaz.Test.Web.MixedItem`, on `/mixed`): a pick in the searched list brings back every
  option, as the browser empties the search box at a pick, and one with nothing searched keeps the
  list as it is. The shut box says what is picked, and the one of a `:search` filter (`owner`) can be
  erased to clear it.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.GatedItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @picker ~s([id^="multi-select-"][id$="-owners"])
  @option "#{@picker} [role=option]"

  setup do
    ids =
      Map.new(~w(Alpha Beta Gamma), &{&1, Ash.create!(GatedItem, %{title: &1}).id})

    on_exit(fn -> GatedItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)

    {:ok, view, _html} = live(build_conn(), "/mixed")
    render_async(view)
    %{view: view, ids: ids}
  end

  defp options(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(@option)
    |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))
    |> Enum.sort()
  end

  defp searched(view, words) do
    view |> element(@picker) |> render_hook("relation_focus", %{"filter" => "owners"})

    view
    |> element(@picker)
    |> render_hook("relation_search", %{"filter" => "owners", "value" => words})

    view
  end

  test "a pick in the searched list brings back every option", %{view: view} do
    assert view |> searched("Bet") |> options() == ["Beta"]

    view |> element(@option, "Beta") |> render_click()
    render_async(view)

    assert options(view) == ~w(Alpha Beta Gamma)
    assert has_element?(view, "#{@option}[aria-selected=true]", "Beta")
  end

  test "a pick with nothing searched keeps the list as it is", %{view: view} do
    assert view |> searched("") |> options() == ~w(Alpha Beta Gamma)

    view |> element(@option, "Gamma") |> render_click()
    render_async(view)

    assert options(view) == ~w(Alpha Beta Gamma)
  end

  defp said(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#{@picker} input[role=combobox]")
    |> LazyHTML.attribute("placeholder")
  end

  defp shut(view),
    do:
      view
      |> element(@picker)
      |> render_hook("relation_close_dropdown", %{"filter" => "owners"})

  test "the shut box names one pick and counts more, and not while it is open", %{
    view: view
  } do
    assert said(view) == []

    view |> searched("") |> element(@option, "Gamma") |> render_click()
    assert said(view) == []

    shut(view)
    assert said(view) == ["Gamma"]

    view |> searched("") |> element(@option, "Beta") |> render_click()
    shut(view)
    assert said(view) == ["2 selected"]
  end

  test "a pick the address names is in the shut box", %{ids: ids} do
    {:ok, view, _html} = live(build_conn(), "/mixed?mixed_filter_owners=#{ids["Beta"]}")
    render_async(view)

    assert said(view) == ["Beta"]
  end

  test "an erased single search clears its filter", %{ids: ids} do
    {:ok, view, _html} = live(build_conn(), "/mixed?mixed_filter_owner=#{ids["Beta"]}")
    render_async(view)

    box = ~s([id^="search-select-"][id$="-owner"])
    assert has_element?(view, "#{box}[data-clear*=relation_clear] input[data-label=Beta]")

    view |> element(box) |> render_hook("relation_clear", %{"filter" => "owner"})
    render_async(view)

    refute has_element?(view, "#{box}[data-clear]")
    assert has_element?(view, ~s(#{box} input[data-label=""]))
  end
end
