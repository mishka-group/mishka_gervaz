defmodule MishkaGervaz.Table.Web.GroupLoadMoreLiveTest do
  @moduledoc """
  A board's lanes, each loading more of its own cards in place (`"load_more_group"`,
  `on_load_group`), and a template switcher whose press a page that owns its URL writes into the
  URL (`on_template_switch`), driven the way a reader drives them
  (`MishkaGervaz.Test.Web.LaneItem` on `MishkaGervaz.Test.Web.LanePageLive`'s `/lanes`).
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.LaneItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @await 5_000

  setup do
    on_exit(fn -> LaneItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)

    for {lane, n} <- [
          {"todo", 1},
          {"done", 2},
          {"todo", 3},
          {"todo", 4},
          {"todo", 5},
          {"todo", 6}
        ],
        do: Ash.create!(LaneItem, %{title: "Card #{n}", lane: lane, position: n})

    :ok
  end

  defp open(path) do
    {:ok, view, _html} = live(build_conn(), path)
    render_async(view, @await)
    view
  end

  defp cards(view, lane) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(~s|[data-role="lane-card"][data-lane="#{lane}"]|)
    |> Enum.map(&LazyHTML.text/1)
  end

  defp more(view, lane) do
    view
    |> element(~s|[data-role="lane-more"][data-lane="#{lane}"]|)
    |> render_click()

    render_async(view, @await)
  end

  defp switch(view, template) do
    view
    |> element(~s|#lanes [phx-click="switch_template"][phx-value-template="#{template}"]|)
    |> render_click()

    render_async(view, @await)
  end

  test "More reads the next cards of its lane, adds them under the ones shown and stops at the end" do
    view = open("/lanes?template=lane_board")

    assert cards(view, "todo") == ["Card 1"]
    assert cards(view, "done") == ["Card 2"]

    more(view, "todo")

    assert cards(view, "todo") == ["Card 1", "Card 3", "Card 4"]
    assert cards(view, "done") == ["Card 2"]
    assert has_element?(view, ~s|[data-template="lane_board"]|)

    more(view, "todo")

    assert cards(view, "todo") == ["Card 1", "Card 3", "Card 4", "Card 5", "Card 6"]
    refute has_element?(view, ~s|[data-role="lane-more"][data-lane="todo"]|)
  end

  test "a lane with nothing left says so after one read, and the other lane still loads" do
    view = open("/lanes?template=lane_board")

    more(view, "done")

    assert cards(view, "done") == ["Card 2"]
    refute has_element?(view, ~s|[data-role="lane-more"][data-lane="done"]|)
    assert has_element?(view, ~s|[data-role="lane-more"][data-lane="todo"]|)
  end

  test "a load that starts the list afresh draws the first cards again, with every lane's More" do
    view = open("/lanes?template=lane_board")

    more(view, "done")
    more(view, "todo")
    refute has_element?(view, ~s|[data-role="lane-more"][data-lane="done"]|)

    switch(view, "table")
    switch(view, "lane_board")

    assert cards(view, "todo") == ["Card 1"]
    assert has_element?(view, ~s|[data-role="lane-more"][data-lane="done"]|)
  end

  test "the switcher's press reaches the page, which writes the template into its URL" do
    view = open("/lanes")

    refute has_element?(view, ~s|[data-template="lane_board"]|)

    switch(view, "lane_board")

    assert_patch(view, "/lanes?template=lane_board")
    assert has_element?(view, ~s|[data-template="lane_board"]|)
    assert has_element?(view, "#switched", "1")
  end
end
