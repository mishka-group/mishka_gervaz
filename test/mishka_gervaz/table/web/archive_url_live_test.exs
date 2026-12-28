# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Table.Web.ArchiveUrlLiveTest do
  @moduledoc """
  The archived view of a table kept in the URL (`:archive_status` in its `url_sync` params), driven
  the way a reader drives it on `MishkaGervaz.Test.Web.AtticPageLive`.

  The toggle writes the archived view into the URL, and a URL that says it opens it with the filters
  it names, so a reload and Back show the same rows. Any other value, and a reader who may not open
  the archive, get the active view. Opening or switching a view reads no more than any other load.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Table.Web.{DataLoader, State}
  alias MishkaGervaz.Test.Queries
  alias MishkaGervaz.Test.Web.AtticItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @await 5_000
  @archived "attic_archive_status=archived"

  setup_all do
    DataLoader.load_filter_counts(State.init("attic", AtticItem, %{id: "m", site_id: nil}))
    :ok
  end

  setup do
    on_exit(fn -> MishkaGervaz.Test.Ets.stop(AtticItem) end)

    for {title, status} <- [{"lamp", :open}, {"rug", :done}],
        do: Ash.create!(AtticItem, %{title: title, status: status})

    for {title, status} <- [{"old chair", :open}, {"old plant", :done}],
        do: AtticItem |> Ash.create!(%{title: title, status: status}) |> Ash.destroy!()

    :ok
  end

  defp open(path) do
    {:ok, view, _html} = live(build_conn(), path)
    settle(view)
  end

  defp settle(view) do
    render_async(view, @await)
    render_async(view, @await)
    view
  end

  defp shown(view) do
    html = render(view)
    for title <- ["lamp", "rug", "old chair", "old plant"], html =~ title, do: title
  end

  defp toggle(view, status) do
    view
    |> element(~s|#attic [phx-click="archive_filter"][phx-value-status="#{status}"]|)
    |> render_click()

    settle(view)
  end

  defp go(view, path) do
    render_patch(view, path)
    settle(view)
  end

  describe "a table that writes its URL" do
    test "writes the archived view, and that URL opens it again" do
      view = open("/attic")
      assert shown(view) == ["lamp", "rug"]

      toggle(view, "archived")

      assert shown(view) == ["old chair", "old plant"]
      assert_patch(view, "/attic?" <> @archived)
      assert shown(open("/attic?" <> @archived)) == ["old chair", "old plant"]
    end

    test "the active view leaves the URL as it was without an archive" do
      view = open("/attic?" <> @archived)

      toggle(view, "active")

      assert shown(view) == ["lamp", "rug"]
      assert_patch(view, "/attic?attic_sort=title%3Aasc")
    end

    test "Back to the URL of the view shown before shows it again" do
      view = open("/attic?attic_sort=title:asc")
      go(view, "/attic?" <> @archived)
      assert shown(view) == ["old chair", "old plant"]

      go(view, "/attic?attic_sort=title:asc")
      assert shown(view) == ["lamp", "rug"]
    end

    test "opens the archive with the filters the URL names" do
      view = open("/attic?#{@archived}&attic_filter_status=done")

      assert shown(view) == ["old plant"]
      assert shown(open("/attic?#{@archived}&attic_search=chair")) == ["old chair"]
    end

    test "any other value opens the active view" do
      for value <- [
            "attic_archive_status=deleted",
            "attic_archive_status=",
            "attic_archive_status[]=archived"
          ],
          do: assert(shown(open("/attic?" <> value)) == ["lamp", "rug"])
    end

    test "a reader who may not open the archive gets the active view and a clean URL" do
      view = open("/attic?site=s-1&" <> @archived)

      assert shown(view) == ["lamp", "rug"]
      refute has_element?(view, ~s|#attic [phx-click="archive_filter"]|)
      assert_patch(view, "/attic?attic_sort=title%3Aasc&site=s-1")
    end

    test "the picks of one view are not those of the other" do
      view = open("/attic")
      lamp = AtticItem |> Ash.read!() |> Enum.find(&(&1.title == "lamp"))

      view
      |> element(~s|#attic [phx-click="toggle_select"][phx-value-id="#{lamp.id}"]|)
      |> render_click()

      assert has_element?(view, ~s|#attic [phx-click*="clear_selection"]|)

      go(view, "/attic?" <> @archived)

      refute has_element?(view, ~s|#attic [phx-click*="clear_selection"]|)
    end

    test "what the page fixed holds in both views, whichever the URL opened" do
      view = open("/attic?fixed=done&" <> @archived)
      assert shown(view) == ["old plant"]

      toggle(view, "active")
      assert shown(view) == ["rug"]

      toggle(view, "archived")
      assert shown(view) == ["old plant"]
    end
  end

  describe "a page that owns its URL" do
    test "opens the view by handing it in the url_state, with its filters" do
      assert shown(open("/attic/own?scope=archived")) == ["old chair", "old plant"]
      assert shown(open("/attic/own?scope=archived&state=open")) == ["old chair"]
      assert shown(open("/attic/own?scope=archived&site=s-1")) == ["lamp", "rug"]
    end

    test "switches the view with a patch of its own, both ways" do
      view = open("/attic/own")

      go(view, "/attic/own?scope=archived&state=done")
      assert shown(view) == ["old plant"]

      go(view, "/attic/own?state=done")
      assert shown(view) == ["rug"]
    end
  end

  describe "reads" do
    defp reads(fun), do: fun |> Queries.count() |> elem(1)

    test "opening the archive from the URL reads as often as opening the active view" do
      assert reads(fn -> open("/attic?" <> @archived) end) == reads(fn -> open("/attic") end)
    end

    test "a switch, by the toggle or by the URL, reads as often as a filter does" do
      view = open("/attic")
      own = open("/attic/own")
      filter = reads(fn -> go(own, "/attic/own?state=done") end)

      assert reads(fn -> toggle(view, "archived") end) == filter
      assert reads(fn -> go(own, "/attic/own?scope=archived") end) == filter
    end
  end
end
