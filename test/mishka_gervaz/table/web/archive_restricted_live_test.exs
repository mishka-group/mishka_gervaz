# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Table.Web.ArchiveRestrictedLiveTest do
  @moduledoc """
  The archive of a table with `restricted true`, on `MishkaGervaz.Test.Web.AtticPageLive`: its view and
  its rows' own actions are a master's, whichever way they are asked for, and a table answers a site
  admin's with what it shows.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Table.Web.{DataLoader, State}
  alias MishkaGervaz.Test.Web.AtticItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @await 5_000
  @master "/attic"
  @site_admin "/attic?site=s-1"

  setup_all do
    DataLoader.load_filter_counts(State.init("attic", AtticItem, %{id: "m", site_id: nil}))
    :ok
  end

  setup do
    on_exit(fn -> MishkaGervaz.Test.Ets.stop(AtticItem) end)
    old = AtticItem |> Ash.create!(%{title: "old chair"}) |> Ash.destroy!(return_destroyed?: true)
    %{lamp: Ash.create!(AtticItem, %{title: "lamp"}), old: old}
  end

  defp open(path) do
    {:ok, view, _html} = live(build_conn(), path)
    settle(view)
  end

  defp open_archive(path),
    do: path |> open() |> event("archive_filter", %{"status" => "archived"})

  defp settle(view) do
    render_async(view, @await)
    render_async(view, @await)
    view
  end

  defp event(view, name, params) do
    view |> with_target("#attic") |> render_click(name, params)
    settle(view)
  end

  defp shown(view) do
    html = render(view)
    for title <- ["lamp", "old chair"], html =~ title, do: title
  end

  defp archived, do: AtticItem |> Ash.read!(action: :archived) |> Enum.map(& &1.title)

  test "the toggle's event opens the archive for a master, the active view for a site admin" do
    assert @master |> open() |> event("archive_filter", %{"status" => "archived"}) |> shown() ==
             ["old chair"]

    assert @site_admin |> open() |> event("archive_filter", %{"status" => "archived"}) |> shown() ==
             ["lamp"]
  end

  test "archiving the last active row opens the archive for a master alone", %{lamp: lamp} do
    site_admin = open(@site_admin)
    master = open(@master)

    event(site_admin, "delete", %{"id" => lamp.id})
    assert shown(site_admin) == []

    AtticItem |> Ash.get!(lamp.id, action: :archived) |> Ash.update!(%{}, action: :unarchive)
    event(master, "delete", %{"id" => lamp.id})
    assert shown(master) == ["lamp", "old chair"]
  end

  for name <- ["unarchive", "permanent_destroy"] do
    test "#{name} of a row is a master's", %{old: old} do
      event(open(@site_admin), unquote(name), %{"id" => old.id})
      assert archived() == ["old chair"]

      event(open_archive(@master), unquote(name), %{"id" => old.id})
      assert archived() == []
    end

    test "#{name} sent as a row action is a master's", %{old: old} do
      params = %{"event" => unquote(name), "values" => JSON.encode!(%{"id" => old.id})}
      event(open(@site_admin), "row_action", Map.put(params, "id", old.id))
      assert archived() == ["old chair"]

      event(open_archive(@master), "row_action", Map.put(params, "id", old.id))
      assert archived() == []
    end
  end
end
