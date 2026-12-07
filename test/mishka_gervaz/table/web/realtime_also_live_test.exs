defmodule MishkaGervaz.Table.Web.RealtimeAlsoLiveTest do
  @moduledoc """
  A table that reads some of its rows again for another resource's changes: with `also` in its
  `realtime` section, or when its page calls `MishkaGervaz.Table.Web.Live.touch/2`, driven the way
  a reader sees it (`MishkaGervaz.Test.Web.TallyItem` on `MishkaGervaz.Test.Web.TablePageLive`'s
  `/tally`, following `MishkaGervaz.Test.Web.TallyMark`).

  A row named is read again through the table's read and filters: one still in the view is drawn
  again in its place, one the read no longer returns leaves, and an id of a row not shown draws
  nothing. With `slide_in` (`MishkaGervaz.Test.Web.TallyBadge`, or `touch/3` with
  `slide_in: true`) an id of a row not shown is read too: a row the read returns slides in first
  with the highlight of a created row, and one it does not return stays out.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.{TallyBadge, TallyItem, TallyMark}

  @endpoint MishkaGervaz.Test.Web.Endpoint

  setup do
    on_exit(fn ->
      for resource <- [TallyItem, TallyMark, TallyBadge],
          do: resource |> Ash.read!() |> Enum.each(&Ash.destroy!/1)
    end)

    :ok
  end

  defp open(path \\ "/tally") do
    {:ok, view, _html} = live(build_conn(), path)
    render_async(view)
    view
  end

  defp settle(view) do
    render(view)
    render(view)
    render_async(view)
  end

  defp mark_for(item) do
    notification = %Ash.Notifier.Notification{
      resource: TallyMark,
      action: Ash.Resource.Info.action(TallyMark, :create),
      data: %TallyMark{id: Ash.UUID.generate(), item_id: item.id}
    }

    {:notify, notification}
  end

  defp badge_for(item, site_id \\ nil) do
    notification = %Ash.Notifier.Notification{
      resource: TallyBadge,
      action: Ash.Resource.Info.action(TallyBadge, :create),
      data: %TallyBadge{id: Ash.UUID.generate(), item_id: item.id, site_id: site_id}
    }

    {:notify, notification}
  end

  defp row(item), do: ~s|#items [id$="-#{item.id}"]|

  defp arrived(item), do: row(item) <> ~s| [data-role="gervaz-row-arrived"]|

  defp first_row?(view, item) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(~s|#items [phx-update="stream"] > [id]|)
    |> LazyHTML.attribute("id")
    |> List.first()
    |> String.ends_with?(item.id)
  end

  defp rename!(item, title), do: Ash.update!(item, %{title: title})

  test "a mark of a followed resource draws the row it names again, in its place" do
    first = Ash.create!(TallyItem, %{title: "a first"})
    second = Ash.create!(TallyItem, %{title: "b second"})
    view = open()

    rename!(first, "a renamed")
    send(view.pid, mark_for(first))
    settle(view)

    assert has_element?(view, row(first), "a renamed")
    assert has_element?(view, row(second), "b second")
  end

  test "a mark naming a row the table does not show draws nothing" do
    kept = Ash.create!(TallyItem, %{title: "keep one"})
    other = Ash.create!(TallyItem, %{title: "other"})
    view = open("/tally?search=keep")
    refute has_element?(view, row(other))

    rename!(other, "keep now")
    send(view.pid, mark_for(other))
    send(view.pid, mark_for(%{id: Ash.UUID.generate()}))
    settle(view)

    refute has_element?(view, row(other))
    assert has_element?(view, row(kept), "keep one")
  end

  test "touch/2 leaves a row the table does not show alone" do
    Ash.create!(TallyItem, %{title: "keep one"})
    other = Ash.create!(TallyItem, %{title: "other"})
    view = open("/tally?search=keep")

    rename!(other, "keep now")
    send(view.pid, {:touch, [other.id]})
    settle(view)

    refute has_element?(view, row(other))
  end

  describe "slide_in" do
    test "a badge on a row the table does not show slides the row in first, highlighted" do
      kept = Ash.create!(TallyItem, %{title: "keep a"})
      other = Ash.create!(TallyItem, %{title: "other"})
      view = open("/tally?search=keep")
      refute has_element?(view, row(other))

      rename!(other, "keep z")
      send(view.pid, badge_for(other))
      settle(view)

      assert has_element?(view, arrived(other))
      assert has_element?(view, row(other), "keep z")
      assert first_row?(view, other)
      assert has_element?(view, row(kept), "keep a")
      refute has_element?(view, arrived(kept))
    end

    test "a row the table's read does not return stays out" do
      kept = Ash.create!(TallyItem, %{title: "keep one"})
      other = Ash.create!(TallyItem, %{title: "other"})
      view = open("/tally?search=keep")

      send(view.pid, badge_for(other))
      send(view.pid, badge_for(%{id: Ash.UUID.generate()}))
      settle(view)

      refute has_element?(view, row(other))
      assert has_element?(view, row(kept), "keep one")
    end

    test "a badge on a row shown draws it again in its place, as a mark does" do
      first = Ash.create!(TallyItem, %{title: "a first"})
      second = Ash.create!(TallyItem, %{title: "b second"})
      view = open()

      rename!(second, "b renamed")
      send(view.pid, badge_for(second))
      settle(view)

      assert has_element?(view, row(second), "b renamed")
      assert has_element?(view, row(first), "a first")
    end

    test "a site user's table reads nothing for another site's badge, and slides in its own" do
      Ash.create!(TallyItem, %{title: "keep one"})
      foreign = Ash.create!(TallyItem, %{title: "keep foreign"})
      own = Ash.create!(TallyItem, %{title: "keep own"})
      view = open("/tally?search=one&site=site-a")

      rename!(foreign, "one foreign")
      rename!(own, "one own")
      send(view.pid, badge_for(foreign, "site-b"))
      send(view.pid, badge_for(own, "site-a"))
      settle(view)

      refute has_element?(view, row(foreign))
      assert has_element?(view, arrived(own))
    end

    test "a master's table follows every site's badges" do
      Ash.create!(TallyItem, %{title: "keep one"})
      other = Ash.create!(TallyItem, %{title: "other"})
      view = open("/tally?search=keep")

      rename!(other, "keep other")
      send(view.pid, badge_for(other, "site-b"))
      settle(view)

      assert has_element?(view, arrived(other))
    end

    test "the rows of a burst slide in together, those the read returns only" do
      Ash.create!(TallyItem, %{title: "keep one"})
      second = Ash.create!(TallyItem, %{title: "second"})
      third = Ash.create!(TallyItem, %{title: "third"})
      out = Ash.create!(TallyItem, %{title: "out"})
      view = open("/tally?search=keep")

      rename!(second, "keep second")
      rename!(third, "keep third")
      for item <- [second, third, out], do: send(view.pid, badge_for(item))
      settle(view)

      assert has_element?(view, arrived(second))
      assert has_element?(view, arrived(third))
      refute has_element?(view, row(out))
    end

    test "touch/3 with slide_in: true slides in a row the table does not show" do
      Ash.create!(TallyItem, %{title: "keep one"})
      other = Ash.create!(TallyItem, %{title: "other"})
      left_out = Ash.create!(TallyItem, %{title: "left out"})
      view = open("/tally?search=keep")

      rename!(other, "keep now")
      send(view.pid, {:touch, [other, left_out.id], slide_in: true})
      settle(view)

      assert has_element?(view, arrived(other))
      assert first_row?(view, other)
      refute has_element?(view, row(left_out))
    end
  end

  test "a row the table's filters no longer read leaves the list" do
    leaving = Ash.create!(TallyItem, %{title: "keep leaving"})
    staying = Ash.create!(TallyItem, %{title: "keep staying"})
    view = open("/tally?search=keep")
    assert has_element?(view, row(leaving))

    rename!(leaving, "gone")
    send(view.pid, mark_for(leaving))
    settle(view)

    refute has_element?(view, row(leaving))
    assert has_element?(view, row(staying))
  end

  test "touch/2 reads the rows of ids or records again" do
    first = Ash.create!(TallyItem, %{title: "a first"})
    second = Ash.create!(TallyItem, %{title: "b second"})
    view = open()

    rename!(first, "a touched")
    rename!(second, "b touched")
    send(view.pid, {:touch, [first.id, second]})
    settle(view)

    assert has_element?(view, row(first), "a touched")
    assert has_element?(view, row(second), "b touched")
  end

  test "a notification of the table's own resource is placed as before" do
    Ash.create!(TallyItem, %{title: "a first"})
    view = open()

    arrived = Ash.create!(TallyItem, %{title: "b arrived"})

    send(
      view.pid,
      {:notify,
       %Ash.Notifier.Notification{
         resource: TallyItem,
         action: Ash.Resource.Info.action(TallyItem, :create),
         data: arrived
       }}
    )

    settle(view)

    assert has_element?(view, row(arrived), "b arrived")
  end

  test "the page subscribes once to its own topics and the followed resource's" do
    view = open()

    for topic <- [
          "tally_item:created",
          "tally_item:changed",
          "tally_mark:created",
          "tally_mark:destroyed",
          "tally_badge:updated",
          "tally_badge:changed"
        ] do
      assert [{pid, _meta}] = Registry.lookup(MishkaGervaz.Test.PubSub, topic)
      assert pid == view.pid
    end
  end
end
