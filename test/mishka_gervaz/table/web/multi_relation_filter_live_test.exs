defmodule MishkaGervaz.Table.Web.MultiRelationFilterLiveTest do
  @moduledoc """
  A `:search_multi` relation filter of a table on its page (`owners` of
  `MishkaGervaz.Test.Web.MixedItem`, on `/mixed`): a pick in the searched list brings back every
  option, as the browser empties the search box at a pick, and one with nothing searched keeps the
  list as it is.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.GatedItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @picker ~s([id^="multi-select-"][id$="-owners"])
  @option "#{@picker} [role=option]"

  setup do
    for title <- ~w(Alpha Beta Gamma), do: Ash.create!(GatedItem, %{title: title})
    on_exit(fn -> GatedItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)

    {:ok, view, _html} = live(build_conn(), "/mixed")
    render_async(view)
    %{view: view}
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
end
