defmodule MishkaGervaz.Table.Web.UrlSyncLiveTest do
  @moduledoc """
  A table on a page that hands it `url_state`, driven the way a reader drives it.

  The page renders the table again whenever something of its own changes, handing it the same
  `url_state` each time. A URL the table has already taken changes nothing, so a filter the reader
  picked stays, whether its load is still running or the table never writes the URL. A URL the
  reader goes to — a patch, the Back button — is followed: its load starts once the running one has
  answered, that answer is not drawn, and neither is a Load more pressed meanwhile.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.{GatedItem, LoadGate}

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @await 5_000

  setup do
    start_supervised!(LoadGate)

    on_exit(fn -> GatedItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)

    %{
      draft: Ash.create!(GatedItem, %{title: "A draft", status: "draft"}),
      published: Ash.create!(GatedItem, %{title: "A published one", status: "published"})
    }
  end

  defp open(path) do
    {:ok, view, _html} = live(build_conn(), path)
    render_async(view, @await)
    view
  end

  defp pick(view, status) do
    view
    |> element("#items_gated_items-filter")
    |> render_change(%{"status" => status})
  end

  defp redraw_page(view) do
    send(view.pid, :activity)
    render(view)
  end

  defp shown(view) do
    render_async(view, @await)
    rows(view)
  end

  defp rows(view) do
    rows = for item <- Ash.read!(GatedItem), row?(view, item), do: item.status
    Enum.sort(rows)
  end

  defp row?(view, item), do: has_element?(view, "#items_gated_items-#{item.id}")

  defp in_order(view) do
    render_async(view, @await)
    html = render(view)

    GatedItem
    |> Ash.read!()
    |> Enum.filter(&row?(view, &1))
    |> Enum.sort_by(fn item -> :binary.match(html, "items_gated_items-#{item.id}") end)
    |> Enum.map(& &1.status)
  end

  describe "the page re-renders while a pick loads" do
    test "the pick stays, and its URL is written" do
      view = open("/items")
      assert shown(view) == ["draft", "published"]

      LoadGate.close()
      pick(view, "draft")
      redraw_page(view)
      LoadGate.open()

      assert shown(view) == ["draft"]
      assert_patch(view, "/items?filter_status=draft")
    end
  end

  describe "a table that does not write the URL" do
    test "keeps a pick when the page re-renders" do
      view = open("/items/fixed")

      pick(view, "draft")
      assert shown(view) == ["draft"]

      redraw_page(view)
      assert shown(view) == ["draft"]
    end
  end

  describe "a page that hands the table no URL" do
    # The table's own state, as it is between two of the page's messages.
    defp loading?(view) do
      {components, _ids, _cids} = :sys.get_state(view.pid).components

      Enum.any?(components, fn {_cid, {_module, id, assigns, _private, _prints}} ->
        id == "items" and match?(%{table_state: %{loading: :loading}}, assigns)
      end)
    end

    test "renders it again without reading its rows again, so the rows shown stay" do
      view = open("/items/bare")
      assert shown(view) == ["draft", "published"]

      LoadGate.close()
      redraw_page(view)
      refute loading?(view)
      LoadGate.open()

      assert shown(view) == ["draft", "published"]
    end

    test "keeps a pick when the page re-renders" do
      view = open("/items/bare")

      pick(view, "draft")
      assert shown(view) == ["draft"]

      redraw_page(view)
      assert shown(view) == ["draft"]
    end
  end

  describe "a Load more asked for while a pick loads" do
    test "is dropped, and the pick's own rows are drawn" do
      for n <- 1..19, do: Ash.create!(GatedItem, %{title: "More #{n}", status: "published"})
      view = open("/items")
      assert length(shown(view)) == 20

      LoadGate.close()
      pick(view, "draft")
      view |> with_target("#items") |> render_click("load_more", %{})
      LoadGate.open()

      assert shown(view) == ["draft"]
      assert_patch(view, "/items?filter_status=draft")
    end
  end

  describe "a URL the reader goes to" do
    # `pick`'s load answers while the load `ask` started after it still waits, then that one does.
    defp ask_while_loading(view, status, ask) do
      LoadGate.close()
      pick(view, status)
      LoadGate.await_held()
      ask.(view)
      LoadGate.let_held()
      LoadGate.await_held()
    end

    test "is followed while a pick loads, and the pick's rows are not drawn" do
      view = open("/items?filter_status=published")

      ask_while_loading(view, "draft", &render_patch(&1, "/items"))
      assert rows(view) == ["published"]

      LoadGate.open()
      assert shown(view) == ["draft", "published"]
    end

    test "is followed while a pick loads, whatever it filters, searches, sorts or pages" do
      for {url, statuses} <- [
            {"/items?filter_status=published", ["published"]},
            {"/items?search=published", ["published"]},
            {"/items?sort=title:desc", ["published", "draft"]},
            {"/items?page=2", []}
          ] do
        view = open("/items")

        ask_while_loading(view, "draft", &render_patch(&1, url))
        LoadGate.open()

        assert in_order(view) == statuses
      end
    end

    test "with a page past what the database can read opens the first page" do
      for page <- ["9223372036854775807", "99999999999999999999999"] do
        view = open("/items?page=#{page}")

        assert shown(view) == ["draft", "published"]
        assert_patch(view, "/items")
      end
    end

    test "with the last page the database can read opens that page, past the rows" do
      page = div(9_223_372_036_854_775_807, 20) + 1
      view = open("/items?page=#{page}")

      assert shown(view) == []
      assert has_element?(view, "#items button", "Go to page 1")
    end

    test "with a sort by a field the table does not sort by opens with its own sort" do
      for sort <- ["name:desc", "status:asc", "title:sideways"] do
        view = open("/items?sort=#{sort}")

        assert shown(view) == ["draft", "published"]
        assert has_element?(view, "[data-role=gervaz-table-frame]")
        assert_patch(view, "/items")
      end
    end

    test "with a sort by a column the table sorts by opens in that order" do
      assert "/items?sort=title:desc" |> open() |> in_order() == ["published", "draft"]
      assert "/items?sort=title:asc" |> open() |> in_order() == ["draft", "published"]
    end

    test "that names no sort, as Back to the first one, opens the table's own sort" do
      view = open("/items")
      own_order = in_order(view)
      other = if own_order == ["draft", "published"], do: "desc", else: "asc"

      render_patch(view, "/items?sort=title:#{other}")
      assert in_order(view) == Enum.reverse(own_order)

      render_patch(view, "/items")
      assert in_order(view) == own_order
    end

    test "that keeps the filter and drops the search shows the filter's rows" do
      view = open("/items?filter_status=draft&search=zz-no-such")
      assert shown(view) == []

      render_patch(view, "/items?filter_status=draft")
      assert shown(view) == ["draft"]

      pick(view, "published")
      assert shown(view) == ["published"]
      assert_patch(view, "/items?filter_status=published")
    end

    test "keeps the filter the page fixed, whatever the URL filters or searches" do
      view = open("/items?fixed=draft")
      assert shown(view) == ["draft"]

      render_patch(view, "/items?fixed=draft&search=A")
      assert shown(view) == ["draft"]

      render_patch(view, "/items?fixed=draft&filter_status=published")
      assert shown(view) == ["draft"]

      render_patch(view, "/items?fixed=draft")
      assert shown(view) == ["draft"]
    end

    test "is followed after the table wrote its own" do
      view = open("/items")

      pick(view, "draft")
      assert shown(view) == ["draft"]
      assert_patch(view, "/items?filter_status=draft")

      render_patch(view, "/items")
      assert shown(view) == ["draft", "published"]
    end
  end
end
