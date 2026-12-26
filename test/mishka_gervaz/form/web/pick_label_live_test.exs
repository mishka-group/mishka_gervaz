# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Form.Web.PickLabelLiveTest do
  @moduledoc """
  The name a searched box shows for its pick, on the form of `MishkaGervaz.Test.Web.TripItem` and the
  filter bar of `MishkaGervaz.Test.Web.FilterPageLive`: it stays while a search finds other options, it
  is found for a value that came with the form or from the page instead of from the list, and it is
  never an id, while a word that left the list still shows as itself. And a page that passes back what
  the form told it does not start the form over.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.{CrateTag, GatedItem, TripItem}

  @endpoint MishkaGervaz.Test.Web.Endpoint

  setup do
    on_exit(fn ->
      for resource <- [TripItem, CrateTag, GatedItem],
          do: resource |> Ash.read!() |> Enum.each(&Ash.destroy!/1)
    end)

    %{
      north: Ash.create!(CrateTag, %{name: "North"}),
      south: Ash.create!(CrateTag, %{name: "South"})
    }
  end

  defp open(path) do
    conn = init_test_session(build_conn(), %{"test" => self()})
    {:ok, view, _html} = live(conn, path)
    render_async(view)
    {view, with_target(view, "#trip-form-wrapper")}
  end

  defp label(view, name), do: attribute(view, name, "data-label")

  defp attribute(view, name, attribute) do
    [value] =
      view
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query(~s(input[role=combobox][name="_search_#{name}"]))
      |> LazyHTML.attribute(attribute)

    value
  end

  defp type(form, target, values),
    do: render_change(form, "validate", Map.put(values, "_target", target))

  defp search(form, name, words),
    do: type(form, ["_search_#{name}"], %{"_search_#{name}" => words, "form" => %{}})

  defp pick(form, name, id, label),
    do: render_click(form, "relation_select", %{"filter" => name, "id" => id, "label" => label})

  describe "a search that does not find the pick" do
    test "leaves a select its name, picked in the list or come with the form" do
      {view, form} = open("/trips")
      pick(form, "project", "blog", "Blog")
      search(form, "project", "sh")
      assert {label(view, "project"), attribute(view, "project", "value")} == {"Blog", "sh"}

      type(form, ["form", "project"], %{"form" => %{"project" => "shop"}})
      assert label(view, "project") == "Shop"
      search(form, "project", "bl")
      assert label(view, "project") == "Shop"
    end

    test "leaves a relation its name, picked in the list or put by the page", ctx do
      {view, form} = open("/trips")
      pick(form, "guide_id", ctx.north.id, "North")
      search(form, "guide_id", "Sou")
      assert label(view, "guide_id") == "North"

      send(view.pid, {:put, %{guide_id: ctx.south.id}})
      assert label(view, "guide_id") == "South"
      search(form, "guide_id", "Nor")
      assert label(view, "guide_id") == "South"
    end

    test "leaves a relation of several the names of its picks", ctx do
      {view, form} = open("/trips")
      send(view.pid, {:put, %{tag_ids: [ctx.north.id, ctx.south.id]}})
      search(form, "tag_ids", "Sou")

      chips = view |> element("[data-role=gervaz-multi-selected]") |> render()
      assert chips =~ "North"
      assert chips =~ "South"
    end

    test "leaves a relation filter its name" do
      [alpha, beta] = for title <- ~w(Alpha Beta), do: Ash.create!(GatedItem, %{title: title})
      {:ok, view, _html} = live(build_conn(), "/lines?item=#{alpha.id}")
      bar = with_target(view, "#lines-filters")

      for %{id: id, title: title} <- [alpha, beta] do
        if title == "Beta",
          do:
            render_click(bar, "relation_select", %{
              "filter" => "item",
              "id" => id,
              "label" => title
            })

        render_keyup(bar, "relation_search", %{"filter" => "item", "value" => "zz"})
        assert label(view, "item") == title
      end
    end
  end

  test "a value no option names is shown when it is a word, and leaves the box empty when it is an id" do
    {view, form} = open("/trips")

    # The second one has 16 letters, as the raw bytes of a UUID have.
    for {value, shown} <- [
          {"gone", "gone"},
          {"nomic-embed-text", "nomic-embed-text"},
          {Ash.UUID.generate(), ""}
        ] do
      type(form, ["form", "project"], %{"form" => %{"project" => value}})
      assert label(view, "project") == shown
      search(form, "project", "sh")
      assert label(view, "project") == shown
    end
  end

  test "a pick of several that no record names reads a dash, never its id", ctx do
    {view, _form} = open("/trips")
    gone = Ash.UUID.generate()
    send(view.pid, {:put, %{tag_ids: [ctx.north.id, gone]}})
    chips = view |> element("[data-role=gervaz-multi-selected]") |> render()
    assert LazyHTML.text(LazyHTML.from_fragment(chips)) =~ ~r/North\s+—/
    refute chips =~ ~s(aria-label="Remove #{gone}")
  end

  test "a pick after a search that was left draws the same box, so what is typed next stays" do
    {view, form} = open("/trips")
    search(form, "project", "bl")
    render_click(form, "relation_close_dropdown", %{"filter" => "project"})
    box = attribute(view, "project", "id")
    left = view |> render() |> boxes()

    pick(form, "project", "blog", "Blog")
    assert attribute(view, "project", "id") == box
    assert view |> render() |> boxes() == left
  end

  # The ids of the drawn boxes: one that changes is drawn anew, with what was typed in it gone.
  defp boxes(html),
    do:
      html
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("[id*='-box-']")
      |> LazyHTML.attribute("id")

  describe "a page that passes back what the form told it" do
    # A form that starts over counts it.
    defp started(view) do
      [drawn] =
        view
        |> render()
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("[data-drawn]")
        |> LazyHTML.attribute("data-drawn")

      drawn
    end

    test "keeps the form through two picks, the second one the value it opened with" do
      {view, form} = open("/trips?follow=1")
      start = started(view)

      for {id, name} <- [{"blog", "Blog"}, {"shop", "Shop"}] do
        pick(form, "project", id, name)
        assert_receive {:trip_heard, %{"form" => %{"project" => ^id}}}
        assert label(view, "project") == name
        search(form, "project", "zz")
        assert {label(view, "project"), attribute(view, "project", "value")} == {name, "zz"}
        assert started(view) == start
      end
    end

    test "keeps the form as the last letter of a title is taken out" do
      {view, form} = open("/trips?follow=1")
      start = started(view)

      for title <- ["a", ""] do
        type(form, ["form", "title"], %{"form" => %{"title" => title, "project" => "shop"}})
        assert_receive {:trip_heard, %{"form" => %{"title" => ^title}}}
        assert label(view, "project") == "Shop"
        assert started(view) == start
      end
    end
  end
end
