# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Table.Web.ActionRunsLiveTest do
  @moduledoc """
  Who and which view a row action, a dropdown's item and a bulk action run for, on
  `MishkaGervaz.Test.Web.AtticPageLive`: `restricted true` is a master's and a fixed view is that
  view's, on every event that runs an action, while any other `visible` only decides what is drawn.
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
  @question "#attic-question-dialog"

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

  defp pick(view, row), do: event(view, "toggle_select", %{"id" => row.id})
  defp told(view), do: view |> element("#told") |> render()

  defp status(%{id: id}), do: Ash.get!(AtticItem, id).status
  defp active, do: AtticItem |> Ash.read!() |> Enum.map(& &1.title)
  defp archived, do: AtticItem |> Ash.read!(action: :archived) |> Enum.map(& &1.title)

  describe "restricted true" do
    for name <- ["close", "reopen"] do
      test "the update of #{name} is a master's", %{lamp: lamp} do
        params = %{"event" => unquote(name), "id" => lamp.id}

        event(open(@site_admin), "row_action", params)
        assert status(lamp) == :open

        event(open(@master), "row_action", params)
        assert status(lamp) == :done
      end
    end

    for name <- ["row_action", "custom_event"] do
      test "a page hears an event action by #{name} from a master alone", %{lamp: lamp} do
        params = %{"event" => "call", "id" => lamp.id, "values" => "{}"}

        refute @site_admin |> open() |> event(unquote(name), params) |> told() =~ "call"
        assert @master |> open() |> event(unquote(name), params) |> told() =~ "call"
      end
    end

    test "a page's own event, of no action, reaches it from everyone", %{lamp: lamp} do
      params = %{"event" => "ring", "id" => lamp.id, "values" => "{}"}
      assert @site_admin |> open() |> event("custom_event", params) |> told() =~ "ring"
    end

    test "a drawer opens for a master", %{lamp: lamp} do
      params = %{"action" => "look", "id" => lamp.id}

      refute @site_admin |> open() |> event("open_drawer", params) |> render() =~ "Look at lamp"
      assert @master |> open() |> event("open_drawer", params) |> render() =~ "Look at lamp"
    end

    test "a row opens for a master", %{lamp: lamp} do
      params = %{"id" => lamp.id}

      refute @site_admin |> open() |> event("expand_row", params) |> told() =~ "expand_row"
      assert @master |> open() |> event("expand_row", params) |> told() =~ "expand_row"
    end

    test "a dropdown item's question is asked and answered by a master", %{lamp: lamp} do
      params = %{
        "ask" => "row_action",
        "question" => "reopen",
        "record" => lamp.id,
        "event" => "reopen",
        "id" => lamp.id
      }

      refute @site_admin |> open() |> event("ask", params) |> has_element?(@question)

      master = @master |> open() |> event("ask", params)
      master |> element(@question) |> render_submit()
      settle(master)
      assert status(lamp) == :done
    end

    test "an answered question runs what its reader may run", %{lamp: lamp} do
      params = %{
        "ask" => "bulk_action",
        "question" => "hidden",
        "record" => lamp.id,
        "action" => "wipe_all"
      }

      view = @site_admin |> open() |> pick(lamp) |> event("ask", params)
      view |> element(@question) |> render_submit()
      settle(view)
      assert active() == ["lamp"]
    end

    test "a bulk action and its question are a master's", %{lamp: lamp} do
      question = %{
        "ask" => "bulk_action",
        "question" => "wipe_all",
        "scope" => "bulk",
        "action" => "wipe_all"
      }

      site_admin = @site_admin |> open() |> pick(lamp)
      refute site_admin |> event("ask", question) |> has_element?(@question)
      event(site_admin, "bulk_action", %{"action" => "wipe_all"})
      assert active() == ["lamp"]

      master = @master |> open() |> pick(lamp) |> event("ask", question)
      master |> element(@question) |> render_submit()
      settle(master)
      assert active() == []
    end
  end

  describe "a fixed view" do
    test "a bulk action runs in the view it names", %{lamp: lamp, old: old} do
      @master |> open() |> pick(lamp) |> event("bulk_action", %{"action" => "shred"})
      assert active() == ["lamp"]

      @master |> open_archive() |> pick(old) |> event("bulk_action", %{"action" => "shred"})
      assert archived() == []
    end

    test "a row action runs in the view it names", %{lamp: lamp, old: old} do
      event(open(@master), "permanent_destroy", %{"id" => old.id})
      event(open(@master), "unarchive", %{"id" => old.id})
      assert archived() == ["old chair"]

      event(open(@master), "row_action", %{"event" => "finish_active", "id" => lamp.id})
      assert status(lamp) == :done
    end

    test "an active view's update leaves an archived row as it is", %{old: old} do
      params = %{"event" => "finish_active", "id" => old.id}
      event(open_archive(@master), "row_action", params)

      assert Ash.get!(AtticItem, old.id, action: :archived).status == :open
    end
  end

  for name <- ["hidden", "drawn_elsewhere"] do
    test "#{name}, which the table does not draw, runs when a template sends it", %{lamp: lamp} do
      view = open(@site_admin)
      refute has_element?(view, ~s|#attic [phx-value-event="#{unquote(name)}"]|)

      event(view, "row_action", %{"event" => unquote(name), "id" => lamp.id})
      assert status(lamp) == :done
    end
  end

  test "a delete of a row the table can no longer read does nothing", %{lamp: lamp, old: old} do
    view = open(@site_admin)

    event(view, "delete", %{"id" => old.id})
    event(view, "delete", %{"id" => Ash.UUID.generate()})

    assert has_element?(view, "#attic", lamp.title)
    assert active() == ["lamp"]
    assert archived() == ["old chair"]
  end
end
