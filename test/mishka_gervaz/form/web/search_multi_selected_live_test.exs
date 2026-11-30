defmodule MishkaGervaz.Form.Web.SearchMultiSelectedLiveTest do
  @moduledoc """
  The chips of a `:search_multi` relation on an edit form (`MishkaGervaz.Test.Web.CrateItem` on
  `MishkaGervaz.Test.Web.CratePageLive`): each picked record shows by its label, a record the
  field's `load` leaves out of the options included. Its open list closes on Escape, wherever the
  focus is, and the focus goes back to its search input. Its search input is a combobox over a
  multi-select listbox. In a drawer (`/crates/drawer`), Escape on the open list closes the list and
  not the drawer.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.{CrateItem, CrateTag}

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @chips ~s|#crate-form [data-role="gervaz-multi-selected"] > span|

  setup do
    on_exit(fn ->
      for resource <- [CrateItem, CrateTag],
          do: resource |> Ash.read!() |> Enum.each(&Ash.destroy!/1)
    end)
  end

  defp edit(crate) do
    {:ok, view, _html} = live(build_conn(), "/crates?id=#{crate.id}")
    render_async(view)
    view
  end

  defp chips(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(@chips)
    |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))
  end

  test "a picked record the field's load leaves out shows by its label" do
    fragile = Ash.create!(CrateTag, %{name: "Fragile", active: false})
    view = edit(Ash.create!(CrateItem, %{title: "Glass", tag_ids: [fragile.id]}))

    assert chips(view) == ["Fragile"]
  end

  test "picked records in and out of the load each show by their label" do
    heavy = Ash.create!(CrateTag, %{name: "Heavy"})
    fragile = Ash.create!(CrateTag, %{name: "Fragile", active: false})
    view = edit(Ash.create!(CrateItem, %{title: "Glass", tag_ids: [heavy.id, fragile.id]}))

    assert Enum.sort(chips(view)) == ["Fragile", "Heavy"]
  end

  test "a save that leaves the field keeps the picked records" do
    fragile = Ash.create!(CrateTag, %{name: "Fragile", active: false})
    crate = Ash.create!(CrateItem, %{title: "Glass", tag_ids: [fragile.id]})
    view = edit(crate)

    view |> form("#crate-form", %{"form" => %{"title" => "Thin glass"}}) |> render_submit()

    assert %{title: "Thin glass", tag_ids: [id]} = Ash.get!(CrateItem, crate.id)
    assert id == fragile.id
  end

  describe "the open list" do
    @list ~s|#crate-form [data-role="gervaz-relation-list"]|

    defp opened(view) do
      view
      |> element(~s|#crate-form [id^="multi-select-"][id$="-tag_ids"]|)
      |> render_hook("relation_focus", %{"filter" => "tag_ids"})

      view
    end

    test "reads the field's empty_text when it holds no option" do
      view = edit(Ash.create!(CrateItem, %{title: "Glass"})) |> opened()
      render_async(view)

      assert view |> element(@list) |> render() =~ "No tags yet"
      refute view |> element(@list) |> render() =~ "No records found"
    end

    test "closes on Escape pressed anywhere on the page" do
      Ash.create!(CrateTag, %{name: "Heavy"})
      view = edit(Ash.create!(CrateItem, %{title: "Glass"})) |> opened()
      assert has_element?(view, @list)

      view |> element(@list) |> render_keydown(%{"key" => "Escape"})

      refute has_element?(view, @list)
    end

    test "gives the focus back to its search input as it closes" do
      Ash.create!(CrateTag, %{name: "Heavy"})
      view = edit(Ash.create!(CrateItem, %{title: "Glass"})) |> opened()

      [input_id] =
        view
        |> render()
        |> LazyHTML.from_fragment()
        |> LazyHTML.query(~s|#crate-form input[name="_search_tag_ids"]|)
        |> LazyHTML.attribute("id")

      [keydown] =
        view
        |> render()
        |> LazyHTML.from_fragment()
        |> LazyHTML.query(@list)
        |> LazyHTML.attribute("phx-window-keydown")

      assert ["focus", %{"to" => "#" <> ^input_id}] =
               keydown |> JSON.decode!() |> Enum.find(&match?(["focus", _], &1))
    end

    test "its search input is a combobox that names the list and says whether it is open" do
      Ash.create!(CrateTag, %{name: "Heavy"})
      view = edit(Ash.create!(CrateItem, %{title: "Glass"}))
      input = ~s|#crate-form input[name="_search_tag_ids"]|

      assert attribute(view, input, "role") == ["combobox"]
      assert attribute(view, input, "aria-expanded") == ["false"]
      [list_id] = attribute(view, input, "aria-controls")

      opened(view)

      assert attribute(view, input, "aria-expanded") == ["true"]
      assert attribute(view, "##{list_id}", "role") == ["listbox"]
      assert attribute(view, "##{list_id}", "aria-multiselectable") == ["true"]
      assert attribute(view, "##{list_id} [role=option]", "aria-selected") == ["false"]
    end
  end

  describe "the open list in a drawer" do
    # The panel the drawer's Escape runs its close on, found in the page as the browser finds it.
    defp escape_closes(view) do
      [keydown] = attribute(view, "#crate-drawer-panel", "phx-window-keydown")
      [["exec", %{"attr" => "data-esc", "to" => to}]] = JSON.decode!(keydown)
      attribute(view, to, "id")
    end

    test "Escape closes only the list, and the drawer once the list is shut" do
      Ash.create!(CrateTag, %{name: "Heavy"})
      {:ok, view, _html} = live(build_conn(), "/crates/drawer")
      render_async(view)

      assert [close] = attribute(view, "#crate-drawer-panel", "data-esc")
      assert close =~ "ask_close"
      assert escape_closes(view) == ["crate-drawer-panel"]

      opened(view)
      assert has_element?(view, @list)
      assert escape_closes(view) == []

      view |> element(@list) |> render_keydown(%{"key" => "Escape"})

      refute has_element?(view, @list)
      assert escape_closes(view) == ["crate-drawer-panel"]
      assert view |> element("#asked") |> render() =~ ">0<"
    end
  end

  defp attribute(view, selector, name) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(selector)
    |> LazyHTML.attribute(name)
  end
end
