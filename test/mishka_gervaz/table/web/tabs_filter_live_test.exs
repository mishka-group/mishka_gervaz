defmodule MishkaGervaz.Table.Web.TabsFilterLiveTest do
  @moduledoc """
  A `:tabs` filter, driven the way a reader sees it (`MishkaGervaz.Test.Web.QueueItem` on
  `MishkaGervaz.Test.Web.TablePageLive`'s `/queue`): its options are a group of radio inputs in
  the table's filter form, an All option first, and the count of rows behind each is read after the
  rows, under the table's other filters but not its own value.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Table.Web.{DataLoader, State}
  alias MishkaGervaz.Test.Web.QueueItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @master %{id: "master-1", site_id: nil, role: :admin}

  # The first count of a VM loads Ash's aggregate code; doing it here keeps that load out of the
  # LiveView tests' wait on the table's count task.
  setup_all do
    DataLoader.load_filter_counts(State.init("queue", QueueItem, @master))
    :ok
  end

  setup do
    QueueItem.put_counts_target(self())
    on_exit(fn -> QueueItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)

    rows =
      for {title, status} <- [
            {"alpha open", :open},
            {"beta open", :open},
            {"gamma done", :done},
            {"alpha held", :held}
          ],
          do: Ash.create!(QueueItem, %{title: title, status: status})

    %{rows: rows}
  end

  defp open(path \\ "/queue") do
    {:ok, view, _html} = live(build_conn(), path)
    render_async(view)
    render_async(view)
    view
  end

  defp option(filter, value),
    do: ~s|#items-filter-#{filter} [data-role="gervaz-tabs-option"]:has(input[value="#{value}"])|

  defp count?(view, filter, value, count) do
    has_element?(
      view,
      ~s|#{option(filter, value)} [data-role="gervaz-filter-count"]|,
      ~r/^\s*#{count}\s*$/
    )
  end

  defp checked?(view, filter, value),
    do: has_element?(view, ~s|#items-filter-#{filter} input[value="#{value}"][checked]|)

  defp choose(view, params) do
    view |> element("#items form[phx-change='filter']") |> render_change(params)
    render_async(view)
    render_async(view)
  end

  defp row(record), do: ~s|#items [id$="-#{record.id}"]|

  test "draws an All option first, then each option, with All chosen" do
    view = open()

    labels =
      for {label, value} <- [{"All", ""}, {"Open", "open"}, {"Done", "done"}, {"Held", "held"}] do
        assert has_element?(view, option(:status, value), label)
        value
      end

    assert labels == ["", "open", "done", "held"]
    assert checked?(view, :status, "")
    assert has_element?(view, ~s|#items-filter-status legend|, "Status")
  end

  test "counts the rows behind each option after the rows load" do
    view = open()

    assert count?(view, :status, "", 4)
    assert count?(view, :status, "open", 2)
    assert count?(view, :status, "done", 1)
    assert count?(view, :status, "held", 1)
    refute has_element?(view, ~s|#items-filter-status[aria-busy]|)
  end

  test "choosing a tab filters the rows and leaves the counts as they were", %{rows: rows} do
    [alpha_open, _beta_open, gamma_done, _alpha_held] = rows
    view = open()

    choose(view, %{"status" => "done"})

    assert checked?(view, :status, "done")
    assert has_element?(view, row(gamma_done))
    refute has_element?(view, row(alpha_open))
    assert count?(view, :status, "", 4)
    assert count?(view, :status, "open", 2)
  end

  test "Enter in the filter form filters as a change does and keeps every filter", %{rows: rows} do
    [alpha_open, beta_open, gamma_done, alpha_held] = rows
    view = open()

    view
    |> element("#items form[phx-submit='filter']")
    |> render_submit(%{"search" => "alpha", "status" => "open"})

    render_async(view)
    render_async(view)

    assert checked?(view, :status, "open")
    assert has_element?(view, row(alpha_open))
    refute has_element?(view, row(beta_open))
    refute has_element?(view, row(gamma_done))
    refute has_element?(view, row(alpha_held))
  end

  test "the counts follow the table's other filters" do
    view = open()

    choose(view, %{"search" => "alpha"})

    assert count?(view, :status, "", 2)
    assert count?(view, :status, "open", 1)
    assert count?(view, :status, "held", 1)
    assert count?(view, :status, "done", 0)
  end

  test "a tab chosen in the URL is checked and filters the rows", %{rows: rows} do
    [alpha_open | _rest] = rows
    view = open("/queue?filter_status=held")

    assert checked?(view, :status, "held")
    refute has_element?(view, row(alpha_open))
  end

  test "a row that arrives over realtime counts again" do
    view = open()
    arrived = Ash.create!(QueueItem, %{title: "delta done", status: :done})

    send(
      view.pid,
      {:notify,
       %Ash.Notifier.Notification{
         resource: QueueItem,
         action: Ash.Resource.Info.action(QueueItem, :create),
         data: arrived
       }}
    )

    render(view)
    render(view)
    render_async(view)
    render_async(view)

    assert count?(view, :status, "", 5)
    assert count?(view, :status, "done", 2)
  end

  test "a counts function counts the options from the table's read query" do
    view = open()

    assert_received {:lane_counts, %Ash.Query{resource: QueueItem}}
    assert count?(view, :lane, "", 9)
    assert count?(view, :lane, "north", 7)
    refute has_element?(view, ~s|#{option(:lane, "south")} [data-role="gervaz-filter-count"]|)
    assert has_element?(view, option(:lane, ""), "Every lane")
    assert has_element?(view, ~s|#items-filter-lane[data-style="segments"]|)
  end

  test "a tab is no active filter chip" do
    view = open("/queue?filter_status=held")
    refute has_element?(view, ~s|[phx-click="remove_filter"][phx-value-name="status"]|)
  end

  describe "a :select filter with a counts function" do
    defp tile?(view, value, count),
      do: has_element?(view, "#tile-#{value}", ~r/^\s*#{value} #{count}\s*$/)

    test "is counted after the rows load, with the context an apply function gets" do
      view = open()

      assert_received {:pick_counts, %Ash.Query{resource: QueueItem}, context}
      assert context.current_user == @master
      assert context.filter_values == %{}
      assert tile?(view, "open", 2)
      assert tile?(view, "done", 1)
      assert tile?(view, "held", 1)
    end

    test "keeps the other facts the function hands back beside the counts" do
      view = open()

      assert has_element?(view, "#tile-titles", "alpha held,alpha open,beta open,gamma done")
    end

    test "a tile press filters the rows and keeps every tile's count", %{rows: rows} do
      [alpha_open, _beta_open, gamma_done, _alpha_held] = rows
      view = open()

      view |> element("#tile-done") |> render_click()
      render_async(view)
      render_async(view)

      assert has_element?(view, "#tile-done[aria-pressed=true]")
      assert has_element?(view, row(gamma_done))
      refute has_element?(view, row(alpha_open))
      assert tile?(view, "open", 2)
      assert tile?(view, "done", 1)

      view |> element("#tile-done") |> render_click()
      render_async(view)
      render_async(view)

      assert has_element?(view, "#tile-done[aria-pressed=false]")
      assert has_element?(view, row(alpha_open))
    end

    test "recount/1 counts again without reading the rows" do
      view = open()
      assert_received {:pick_counts, _query, _context}

      {_row, _unsent} =
        Ash.create!(QueueItem, %{title: "delta done", status: :done}, return_notifications?: true)

      render(view)
      refute tile?(view, "done", 2)

      send(view.pid, :recount)
      render(view)
      render_async(view)

      assert_received {:pick_counts, _query, _context}
      assert tile?(view, "done", 2)
    end

    test "its counts follow the table's other filters, not its own value" do
      view = open()

      choose(view, %{"search" => "alpha", "pick" => "held"})

      assert_receive {:pick_counts, _query, %{filter_values: values}}
      refute Map.has_key?(values, :pick)
      assert tile?(view, "open", 1)
      assert tile?(view, "held", 1)
      assert tile?(view, "done", 0)
    end
  end

  describe "DataLoader.load_filter_counts/1" do
    test "counts every counted :tabs filter, without its own value" do
      state =
        "queue"
        |> State.init(QueueItem, @master)
        |> State.update(filter_values: %{status: "done"})

      assert %{status: status, lane: lane, pick: pick} = DataLoader.load_filter_counts(state)
      assert status == %{"" => 4, "open" => 2, "done" => 1, "held" => 1}
      assert lane == %{"" => 9, "north" => 7}
      assert %{"" => 1, "done" => 1} = pick
    end

    test "a :select filter with no counts function is not counted" do
      state = State.init("queue", QueueItem, @master)

      filters =
        Enum.map(state.static.filters, fn
          %{name: :pick} = filter -> Map.put(filter, :counts, true)
          filter -> filter
        end)

      state = %{state | static: %{state.static | filters: filters}}

      refute Map.has_key?(DataLoader.load_filter_counts(state), :pick)
    end

    test "a filter with counts false is not counted" do
      state = State.init("queue", QueueItem, @master)
      filters = Enum.map(state.static.filters, &Map.put(&1, :counts, false))
      state = %{state | static: %{state.static | filters: filters}}

      assert DataLoader.load_filter_counts(state) == %{}
    end
  end
end
