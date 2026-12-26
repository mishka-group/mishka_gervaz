# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Form.Web.LatePickLiveTest do
  @moduledoc """
  A pick and a change that follows it at once, on the form of `MishkaGervaz.Test.Web.TripItem`. Over a
  link with some delay the browser posts the change with the hidden inputs as they were before the pick,
  for the page has not drawn the pick yet: the pick stays, in every kind of picker, and the form's
  hook hears it.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.LatePicks
  alias MishkaGervaz.Test.Web.{CrateTag, TripItem}

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @form "#trip-form"

  setup do
    on_exit(fn ->
      for resource <- [TripItem, CrateTag],
          do: resource |> Ash.read!() |> Enum.each(&Ash.destroy!/1)
    end)

    %{
      north: Ash.create!(CrateTag, %{name: "North"}),
      south: Ash.create!(CrateTag, %{name: "South"})
    }
  end

  defp trips(attrs \\ nil) do
    path = if attrs, do: "/trips?id=#{Ash.create!(TripItem, attrs).id}", else: "/trips"
    conn = init_test_session(build_conn(), %{"test" => self()})
    {:ok, view, _html} = live(conn, path)
    render_async(view)
    view
  end

  # What the browser would post now: the form's inputs as they are drawn.
  defp posted(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#{@form} input[name], #{@form} textarea[name], #{@form} select[name]")
    |> LazyHTML.attributes()
    |> Enum.map(&Map.new/1)
    |> Enum.reject(&(&1["type"] in ["file", "checkbox", "radio", "submit"]))
    |> Enum.map_join("&", &URI.encode_query([{&1["name"], &1["value"] || ""}]))
    |> Plug.Conn.Query.decode()
  end

  defp pick(view, event, value), do: to_form(view, :click, event, value)

  # A typed change of `path` with the rest of the form as it was `before`.
  defp type(view, before, path, value) do
    change = before |> put_in(path, value) |> Map.put("_target", path)
    to_form(view, :change, "validate", change)
  end

  defp to_form(view, kind, event, value) do
    target = with_target(view, "#trip-form-wrapper")

    case kind do
      :click -> render_click(target, event, value)
      :change -> render_change(target, event, value)
      :submit -> render_submit(target, event, value)
    end
  end

  defp heard(path) do
    receive do
      {:trip_heard, params} -> heard(path) || get_in(params, path)
    after
      0 -> nil
    end
  end

  defp save(view) do
    to_form(view, :submit, "save", posted(view))
    assert_receive {:trip_saved, trip}
    trip
  end

  @title ["form", "title"]

  describe "a pick, and the title typed before it is drawn" do
    test "in a searched select", _ctx do
      view = trips()
      before = posted(view)
      assert before["form"]["project"] == "shop"

      pick(view, "relation_select", %{"filter" => "project", "id" => "blog", "label" => "Blog"})
      type(view, before, @title, "Spring")

      assert heard(["form", "project"]) == "blog"
      assert %{"project" => "blog", "title" => "Spring"} = posted(view)["form"]
      assert %{project: "blog", title: "Spring"} = save(view)
    end

    test "in a searched relation, picked and cleared", ctx do
      view = trips()
      before = posted(view)
      option = %{"filter" => "guide_id", "id" => ctx.north.id, "label" => "North"}
      pick(view, "relation_select", option)
      type(view, before, @title, "Spring")
      assert posted(view)["guide_id"] == ctx.north.id

      before = posted(view)
      pick(view, "relation_clear", %{"filter" => "guide_id"})
      type(view, before, @title, "Summer")
      assert posted(view)["guide_id"] == ""
      assert %{guide_id: nil, title: "Summer"} = save(view)
    end

    test "in a relation of several, one more and one less", %{north: north, south: south} do
      view = trips(%{tag_ids: [north.id]})
      before = posted(view)
      assert before["tag_ids"] == [north.id]

      toggle = &%{"filter" => "tag_ids", "id" => &1.id, "label" => &1.name}
      pick(view, "relation_toggle", toggle.(south))
      type(view, before, @title, "Spring")
      assert Enum.sort(posted(view)["tag_ids"]) == Enum.sort([north.id, south.id])

      before = posted(view)
      pick(view, "relation_toggle", toggle.(north))
      pick(view, "relation_toggle", toggle.(south))
      type(view, before, @title, "Summer")
      refute is_map_key(posted(view), "tag_ids")
      assert %{tag_ids: [], title: "Summer"} = save(view)
    end

    test "in a combobox, which also empties the field that waits for it", ctx do
      view = trips(%{language: "en", tag_id: ctx.north.id})
      before = posted(view)
      assert before["tag_id"] == ctx.north.id

      pick(view, "combobox_select", %{"field" => "language", "value" => "ar"})
      type(view, before, @title, "Spring")
      assert heard(["form", "language"]) == "ar"
      assert %{"tag_id" => "", "form" => %{"language" => "ar"}} = posted(view)
      assert %{language: "ar", tag_id: nil} = save(view)
    end

    test "in a calendar", _ctx do
      view = trips(%{day: ~D[2026-12-01]})
      before = posted(view)
      pick(view, "picker_day", %{"field" => "day", "date" => "2026-12-24"})
      type(view, before, @title, "Spring")
      assert heard(["form", "day"]) == "2026-12-24"
      assert %{day: ~D[2026-12-24]} = save(view)
    end

    test "in a key map, whose other keys keep what was typed", _ctx do
      view = trips(%{setup: %{"account" => "main"}})
      before = posted(view)
      pick(view, "relation_select", %{"filter" => "setup.account", "id" => "spare"})
      type(view, before, ["form", "setup", "note"], "By train")
      assert heard(["form", "setup"]) == %{"account" => "spare", "note" => "By train"}
      assert %{setup: %{"account" => "spare", "note" => "By train"}} = save(view)
    end

    test "in a row of a key list, whose other keys keep what was typed", _ctx do
      view = trips(%{legs: [%{"account" => "main"}, %{"account" => "main"}]})
      before = posted(view)
      pick(view, "relation_select", %{"filter" => "legs.1.account", "id" => "spare"})
      type(view, before, ["form", "legs", "0", "note"], "By train")

      assert %{legs: [%{"account" => "main", "note" => "By train"}, %{"account" => "spare"}]} =
               save(view)
    end
  end

  test "a save posted before the pick is drawn saves the pick" do
    view = trips()
    before = posted(view)
    pick(view, "relation_select", %{"filter" => "project", "id" => "blog", "label" => "Blog"})
    to_form(view, :submit, "save", before)
    assert_receive {:trip_saved, %{project: "blog"}}
  end

  test "two picks in a row are both kept, and the last one of a field stands" do
    view = trips()
    before = posted(view)
    pick(view, "relation_select", %{"filter" => "project", "id" => "blog", "label" => "Blog"})
    between = posted(view)
    pick(view, "relation_select", %{"filter" => "project", "id" => "shop", "label" => "Shop"})
    pick(view, "picker_day", %{"field" => "day", "date" => "2026-12-24"})

    for posted <- [before, between] do
      type(view, posted, @title, "Spring")
      assert %{"project" => "shop", "day" => "2026-12-24"} = posted(view)["form"]
    end
  end

  test "a text typed into the combobox after the pick stands over the pick" do
    view = trips(%{language: "en"})
    before = posted(view)
    pick(view, "combobox_select", %{"field" => "language", "value" => "ar"})
    type(view, before, ["form", "language"], "Hebrew")
    assert posted(view)["form"]["language"] == "Hebrew"

    type(view, put_in(before, ["form", "language"], "Hebrew"), @title, "Spring")
    assert %{language: "Hebrew", title: "Spring"} = save(view)
  end

  test "a field the server emptied stays empty when the title is typed before that is drawn" do
    view = trips(%{language: "en", room: "attic"})
    before = posted(view)
    assert before["form"]["room"] == "attic"

    type(view, before, ["form", "language"], "Hebrew")
    type(view, put_in(before, ["form", "language"], "Hebrew"), @title, "Spring")
    assert posted(view)["form"]["room"] == ""
    assert %{language: "Hebrew", room: nil, title: "Spring"} = save(view)
  end

  test "a change posted once the pick is drawn is taken as it is" do
    view = trips()
    pick(view, "relation_select", %{"filter" => "project", "id" => "blog", "label" => "Blog"})
    type(view, posted(view), ["form", "project"], "shop")
    type(view, posted(view), @title, "Spring")
    assert %{project: "shop"} = save(view)
  end

  test "the form that starts over takes what is posted, with no pick of the one before" do
    view = trips()
    before = posted(view)
    pick(view, "relation_select", %{"filter" => "project", "id" => "blog", "label" => "Blog"})
    assert %{project: "blog"} = save(view)

    type(view, before, @title, "Spring")
    assert posted(view)["form"]["project"] == "shop"
  end

  test "the hook hears nothing of the form's own mark" do
    view = trips()
    type(view, posted(view), @title, "Spring")
    assert_receive {:trip_heard, params}
    refute is_map_key(params, LatePicks.name())
  end
end
