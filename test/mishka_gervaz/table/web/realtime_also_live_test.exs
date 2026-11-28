defmodule MishkaGervaz.Table.Web.RealtimeAlsoLiveTest do
  @moduledoc """
  A table that reads some of its rows again for another resource's changes: with `also` in its
  `realtime` section, or when its page calls `MishkaGervaz.Table.Web.Live.touch/2`, driven the way
  a reader sees it (`MishkaGervaz.Test.Web.TallyItem` on `MishkaGervaz.Test.Web.TablePageLive`'s
  `/tally`, following `MishkaGervaz.Test.Web.TallyMark`).

  A row named is read again through the table's read and filters: one still in the view is drawn
  again in its place, one the read no longer returns leaves, and an id of a row not shown draws
  nothing.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.{TallyItem, TallyMark}

  @endpoint MishkaGervaz.Test.Web.Endpoint

  setup do
    on_exit(fn ->
      for resource <- [TallyItem, TallyMark],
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

  defp row(item), do: ~s|#items [id$="-#{item.id}"]|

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

    for topic <- ["tally_item:created", "tally_mark:created", "tally_mark:destroyed"] do
      assert [{pid, _meta}] = Registry.lookup(MishkaGervaz.Test.PubSub, topic)
      assert pid == view.pid
    end
  end
end
