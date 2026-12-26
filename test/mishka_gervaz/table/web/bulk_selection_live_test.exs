defmodule MishkaGervaz.Table.Web.BulkSelectionLiveTest do
  @moduledoc """
  The bulk bar's count of picked rows, driven the way a reader drives it, while a search hides some
  of them.

  A bulk action reaches only the rows the table's read finds, so the bar counts the picked rows the
  read still finds and names how many the filters hide. A load that starts the list afresh while
  rows are picked reads which of them it still finds, in one read of their ids; a load with no
  picked rows reads nothing more. A picked row realtime moves out of the view, or back, follows
  with no read of its own, and one archived or destroyed elsewhere is picked no more. A list with no
  row has nothing to select.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Table.Templates.MediaGallery
  alias MishkaGervaz.Table.Web.State
  alias MishkaGervaz.Test.Queries
  alias MishkaGervaz.Test.Web.PlainItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @await 5_000
  @select_all "#items [id$='-select-all-checkbox']"

  setup do
    on_exit(fn -> PlainItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)

    %{items: Enum.map(~w(a b c), &Ash.create!(PlainItem, %{title: &1}))}
  end

  defp open(path) do
    {:ok, view, _html} = live(build_conn(), path)
    render_async(view, @await)
    view
  end

  defp pick(view, item) do
    view
    |> element(~s|#items [phx-click="toggle_select"][phx-value-id="#{item.id}"]|)
    |> render_click()
  end

  defp search(view, text) do
    view |> element("#items_plain_items-filter") |> render_change(%{"search" => text})
    render_async(view, @await)
  end

  defp wipe(view) do
    view
    |> element(~s|#items [phx-click="bulk_action"][phx-value-action="wipe"]|)
    |> render_click()

    render_async(view, @await)
  end

  defp notify(view, action_name, record) do
    notification = %Ash.Notifier.Notification{
      resource: PlainItem,
      action: Ash.Resource.Info.action(PlainItem, action_name),
      data: record
    }

    send(view.pid, {:notify, notification})
    render(view)
    render(view)
    render_async(view, @await)
  end

  defp clear(view),
    do: view |> element(~s|#items [phx-click*="clear_selection"]|) |> render_click()

  defp select_all(view), do: view |> element(@select_all) |> render_click()

  defp picked_all?(view), do: has_element?(view, @select_all <> "[checked]")

  defp send_event(view, event, params \\ %{}) do
    view |> with_target("#items") |> render_click(event, params)
    render_async(view, @await)
  end

  defp row(item), do: ~s|#items [id$="-#{item.id}"]|

  defp bar(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(~s|#items [phx-click*="clear_selection"]|)
    |> Enum.empty?()
    |> case do
      true -> nil
      false -> view |> render() |> label()
    end
  end

  defp label(html) do
    [label] = Regex.run(~r/\d+ selected(, \d+ hidden by the filters)?/, html, capture: :first)
    label
  end

  test "counts only the picked rows the search shows, and names the ones it hides", %{
    items: [a, b, _c]
  } do
    view = open("/plain")
    pick(view, a)
    assert bar(view) == "1 selected"

    search(view, "b")
    pick(view, b)
    assert bar(view) == "1 selected, 1 hidden by the filters"

    search(view, "")
    assert bar(view) == "2 selected"
  end

  test "the bulk action reaches the rows the bar counts", %{items: [a, b, _c]} do
    view = open("/plain")
    pick(view, a)
    search(view, "b")
    pick(view, b)
    assert bar(view) == "1 selected, 1 hidden by the filters"

    wipe(view)

    assert PlainItem |> Ash.read!() |> Enum.map(& &1.title) |> Enum.sort() == ~w(a c)
  end

  test "a picked row edited elsewhere out of the search leaves the count, and back into it returns",
       %{items: [a | _]} do
    view = open("/plain")
    search(view, "a")
    pick(view, a)

    a = Ash.update!(a, %{title: "z"})
    notify(view, :update, a)
    assert bar(view) == "0 selected, 1 hidden by the filters"

    a = Ash.update!(a, %{title: "a2"})
    notify(view, :update, a)
    assert bar(view) == "1 selected"
  end

  test "a picked row archived or destroyed elsewhere leaves the picks with the list", %{
    items: [a, b, _c]
  } do
    view = open("/plain")
    pick(view, a)
    pick(view, b)
    assert bar(view) == "2 selected"

    notify(view, :update, Map.put(a, :archived_at, DateTime.utc_now()))
    refute has_element?(view, row(a))
    assert bar(view) == "1 selected"

    Ash.destroy!(b)
    notify(view, :destroy, b)
    refute has_element?(view, row(b))
    assert bar(view) == nil
  end

  test "clearing the picks leaves out a picked row realtime moved out of the view, and redraws the rest",
       %{items: [a | _]} do
    ab = Ash.create!(PlainItem, %{title: "ab"})
    view = open("/plain")
    search(view, "a")
    pick(view, a)
    pick(view, ab)

    a = Ash.update!(a, %{title: "z"})
    notify(view, :update, a)
    refute has_element?(view, row(a))

    {_view, reads} = Queries.count(fn -> clear(view) end)

    assert reads == 1
    refute has_element?(view, row(a))
    assert has_element?(view, row(ab))
    assert bar(view) == nil
  end

  test "clearing the picks deletes a shown picked row the view no longer finds", %{
    items: [a | _]
  } do
    ab = Ash.create!(PlainItem, %{title: "ab"})
    view = open("/plain")
    search(view, "a")
    pick(view, a)
    pick(view, ab)

    Ash.update!(a, %{title: "z"})
    clear(view)

    refute has_element?(view, row(a))
    assert has_element?(view, row(ab))
  end

  test "a search reads the picked rows once while rows are picked, and nothing more otherwise", %{
    items: [a | _]
  } do
    view = open("/plain")
    {_view, without_picks} = Queries.count(fn -> search(view, "b") end)
    search(view, "")

    pick(view, a)
    {_view, with_picks} = Queries.count(fn -> search(view, "b") end)

    assert with_picks == without_picks + 1
  end

  test "a row unpicked after every row was is left out of the count only while the search finds it",
       %{items: [a | _]} do
    view = open("/plain")
    select_all(view)
    pick(view, a)
    assert bar(view) == "2 selected"

    search(view, "b")
    assert bar(view) == "1 selected"
    wipe(view)

    assert PlainItem |> Ash.read!() |> Enum.map(& &1.title) |> Enum.sort() == ~w(a c)
  end

  describe "\"Select all\" of a list with no row" do
    test "goes off when a search finds none, and picks nothing that comes back" do
      view = open("/plain")
      select_all(view)
      assert picked_all?(view)
      assert bar(view) == "3 selected"

      search(view, "no such title")
      refute has_element?(view, @select_all)
      assert bar(view) == nil

      search(view, "")
      assert has_element?(view, @select_all <> ":not([disabled])")
      refute picked_all?(view)
      assert bar(view) == nil
    end

    test "picks nothing when the press comes all the same, and a bulk action then keeps the rows" do
      view = open("/plain")
      search(view, "no such title")
      send_event(view, "toggle_select_all")
      assert bar(view) == nil

      search(view, "")
      send_event(view, "bulk_action", %{"action" => "wipe"})
      assert length(Ash.read!(PlainItem)) == 3
    end

    test "is off once the last row leaves while every row is picked", %{items: [a | _]} do
      view = open("/plain")
      search(view, "a")
      select_all(view)
      assert picked_all?(view)

      Ash.destroy!(a)
      notify(view, :destroy, a)
      refute picked_all?(view)
      assert bar(view) == nil

      a2 = Ash.create!(PlainItem, %{title: "a2"})
      notify(view, :create, a2)
      assert has_element?(view, row(a2))
      assert bar(view) == nil
    end

    test "is shut in the gallery, which draws it over an empty list" do
      state = State.init("gallery", PlainItem, %{id: "u-1", site_id: nil})

      for {rows, shut?} <- [{0, true}, {3, false}] do
        html =
          render_component(&MediaGallery.render/1,
            static: state.static,
            state: %{state | loading: :loaded, total_count: rows, has_more?: false},
            stream: [],
            myself: nil,
            empty?: rows == 0,
            failed?: false
          )

        box = html |> LazyHTML.from_fragment() |> LazyHTML.query("#gallery-gallery-select-all")
        assert Enum.count(box) == 1
        assert LazyHTML.attribute(box, "disabled") != [] == shut?
      end
    end
  end
end
