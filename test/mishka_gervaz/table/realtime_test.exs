defmodule MishkaGervaz.Table.RealtimeTest do
  @moduledoc """
  `MishkaGervaz.Table.Realtime`: the forwarder a page attaches once, so the realtime broadcasts of
  its tables reach them with no `handle_info/2` of the page's own, driven the way a reader sees it
  (`MishkaGervaz.Test.Web.TallyItem` on `MishkaGervaz.Test.Web.TablePageLive`'s `/tally`, which
  follows `MishkaGervaz.Test.Web.TallyMark`, whose changes Ash publishes through the endpoint).
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Table.Realtime
  alias MishkaGervaz.Test.Web.{Endpoint, TallyItem, TallyMark}

  @endpoint Endpoint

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

  defp row(item), do: ~s|#items [id$="-#{item.id}"]|

  defp created(record) do
    %Ash.Notifier.Notification{
      resource: TallyItem,
      action: Ash.Resource.Info.action(TallyItem, :create),
      data: record
    }
  end

  defp heard?(view, count), do: has_element?(view, "#heard", ~r/^\s*#{count}\s*$/)

  test "a followed resource's change Ash publishes reads its row again, with no page forwarding" do
    item = Ash.create!(TallyItem, %{title: "a first"})
    view = open()

    Ash.update!(item, %{title: "a marked"})
    Ash.create!(TallyMark, %{item_id: item.id})
    settle(view)

    assert has_element?(view, row(item), "a marked")
    assert heard?(view, 0)
  end

  test "a broadcast of the table's own resource places its row" do
    Ash.create!(TallyItem, %{title: "a first"})
    view = open()

    arrived = Ash.create!(TallyItem, %{title: "b arrived"})
    Endpoint.broadcast("tally_item:created", "created", created(arrived))
    settle(view)

    assert has_element?(view, row(arrived), "b arrived")
    assert heard?(view, 0)
  end

  test "a broadcast no table follows goes on to the page" do
    view = open()

    Endpoint.broadcast("tally_page", "tick", %{})
    settle(view)

    assert heard?(view, 1)
  end

  test "with halt: false the page sees a forwarded broadcast too, and the row is drawn once" do
    Ash.create!(TallyItem, %{title: "a first"})
    view = open("/tally?pass=1")

    arrived = Ash.create!(TallyItem, %{title: "b arrived"})
    Endpoint.broadcast("tally_item:created", "created", created(arrived))
    settle(view)

    assert heard?(view, 1)

    assert view |> render() |> String.split(~s|id="items_tally_items-#{arrived.id}"|) |> length() ==
             2
  end

  test "with halt: false a page that also forwards by hand hands its table each broadcast once" do
    view = open("/tally?pass=1")

    arrived = Ash.create!(TallyItem, %{title: "b arrived"})
    Endpoint.broadcast("tally_item:created", "created", created(arrived))
    settle(view)

    assert heard?(view, 1)
    assert has_element?(view, "#handed", ~r/^\s*1\s*$/)
  end

  test "with halt: false and no forwarding by hand, the same broadcast heard twice is handed twice" do
    view = open("/tally?pass=see")

    arrived = Ash.create!(TallyItem, %{title: "b arrived"})

    message = %Phoenix.Socket.Broadcast{
      topic: "tally_item:created",
      event: "created",
      payload: created(arrived)
    }

    send(view.pid, message)
    send(view.pid, message)
    settle(view)

    assert heard?(view, 2)
    assert has_element?(view, "#handed", ~r/^\s*2\s*$/)
  end

  test "a page's own topic that starts with a table's prefix goes to the page, not the table" do
    view = open()
    Phoenix.PubSub.subscribe(MishkaGervaz.Test.PubSub, "tally_item:one-run")

    arrived = Ash.create!(TallyItem, %{title: "b arrived"})

    send(view.pid, %Phoenix.Socket.Broadcast{
      topic: "tally_item:one-run",
      payload: created(arrived)
    })

    settle(view)

    assert heard?(view, 1)
    assert has_element?(view, "#handed", ~r/^\s*0\s*$/)
  end

  test "a table subscribes to its own event names too, and a broadcast on one reads its row" do
    item = Ash.create!(TallyItem, %{title: "a first"})
    view = open()

    changed = Ash.Seed.update!(item, %{title: "a changed elsewhere"})

    Endpoint.broadcast("tally_item:changed", "changed", %Ash.Notifier.Notification{
      resource: TallyItem,
      action: Ash.Resource.Info.action(TallyItem, :update),
      data: changed
    })

    settle(view)

    assert has_element?(view, row(item), "a changed elsewhere")
    assert heard?(view, 0)
  end

  describe "topics/3" do
    test "a prefix's topics are its events, for every site and the user's own" do
      assert Realtime.topics("automation:wait", %{site_id: "site-1"}, ["changed"]) ==
               ["automation:wait:changed", "automation:wait:site-1:changed"]

      assert Realtime.topics("post", nil) ==
               ["post:created", "post:updated", "post:destroyed"]
    end
  end

  describe "forward/1" do
    setup do
      :ok = Realtime.follow("items", MishkaGervaz.Test.PubSub, ["tally_item"], [TallyItem], nil)
    end

    test "hands a broadcast to the tables that subscribed to its topic" do
      notification = created(%TallyItem{id: Ash.UUID.generate()})

      assert Realtime.forward(%Phoenix.Socket.Broadcast{
               topic: "tally_item:site-1:created",
               payload: notification
             }) == []

      :ok =
        Realtime.follow("site", MishkaGervaz.Test.PubSub, ["tally_item"], [TallyItem], %{
          site_id: "site-1"
        })

      assert Realtime.forward(%Phoenix.Socket.Broadcast{
               topic: "tally_item:site-1:created",
               payload: notification
             }) == ["site"]

      assert Realtime.forward(%Phoenix.Socket.Broadcast{
               topic: "tally_item:#{notification.data.id}",
               payload: notification
             }) == []

      assert %{topic: "tally_item:updated", event: "updated", payload: notification}
             |> Realtime.forward()
             |> Enum.sort() == ["items", "site"]

      assert Realtime.forward(%Phoenix.Socket.Broadcast{
               topic: "tally_items:created",
               payload: notification
             }) == []
    end

    test "hands a bare notification to the tables that follow its resource" do
      assert Realtime.forward(created(%TallyItem{id: Ash.UUID.generate()})) == ["items"]

      assert Realtime.forward(%Ash.Notifier.Notification{resource: TallyMark, data: %TallyMark{}}) ==
               []
    end

    test "leaves anything else alone" do
      assert Realtime.forward({:something, "else"}) == []

      assert Realtime.forward(%Phoenix.Socket.Broadcast{
               topic: "tally_item:created",
               payload: %{}
             }) == []
    end
  end

  test "topics/2 adds a site's own topics for a user with a site" do
    assert Realtime.topics("p", nil) == ["p:created", "p:updated", "p:destroyed"]

    assert Realtime.topics("p", %{site_id: "s"}) ==
             [
               "p:created",
               "p:updated",
               "p:destroyed",
               "p:s:created",
               "p:s:updated",
               "p:s:destroyed"
             ]
  end
end
