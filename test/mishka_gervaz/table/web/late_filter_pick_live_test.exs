# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Table.Web.LateFilterPickLiveTest do
  @moduledoc """
  A pick in a table's searched relation filter, and a word typed in the search before the pick is
  drawn: the browser posts the filter form with the hidden input as it was, and the pick stays. On
  the table of `MishkaGervaz.Test.Web.MixedItem` (`/mixed`) and on the filter bar of
  `MishkaGervaz.Test.Web.FilterPageLive` (`/lines`).
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.GatedItem

  @endpoint MishkaGervaz.Test.Web.Endpoint

  setup do
    on_exit(fn -> GatedItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)
    [alpha, beta] = for title <- ~w(Alpha Beta), do: Ash.create!(GatedItem, %{title: title})
    %{alpha: alpha, beta: beta}
  end

  defp open(path, component) do
    {:ok, view, _html} = live(build_conn(), path)
    render_async(view)
    {view, with_target(view, component)}
  end

  defp posted(view, form) do
    view
    |> element(form)
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("input[type=hidden]")
    |> LazyHTML.attributes()
    |> Enum.map(&Map.new/1)
    |> Enum.map_join("&", &URI.encode_query([{&1["name"], &1["value"]}]))
    |> Plug.Conn.Query.decode()
  end

  defp type(bar, view, before, name, words) do
    render_change(bar, "filter", Map.merge(before, %{name => words, "_target" => [name]}))
    render_async(view)
  end

  defp option(filter, item), do: %{"filter" => filter, "id" => item.id, "label" => item.title}

  describe "on a table" do
    @form "#items form"

    test "one value, picked anew and cleared", %{alpha: alpha, beta: beta} do
      {view, table} = open("/mixed", "#items")
      render_click(table, "relation_select", option("owner", alpha))
      before = posted(view, @form)
      assert before["owner"] == alpha.id

      render_click(table, "relation_select", option("owner", beta))
      type(table, view, before, "note", "disk")
      assert posted(view, @form)["owner"] == beta.id

      before = posted(view, @form)
      render_click(table, "relation_clear", %{"filter" => "owner"})
      type(table, view, before, "note", "disks")
      assert posted(view, @form)["owner"] == ""
    end

    test "several values, one more and one less", %{alpha: alpha, beta: beta} do
      {view, table} = open("/mixed", "#items")
      render_click(table, "relation_toggle", option("owners", alpha))
      before = posted(view, @form)
      assert before["owners"] == [alpha.id]

      render_click(table, "relation_toggle", option("owners", beta))
      type(table, view, before, "note", "disk")
      assert Enum.sort(posted(view, @form)["owners"]) == Enum.sort([alpha.id, beta.id])

      before = posted(view, @form)
      render_click(table, "relation_toggle", option("owners", alpha))
      type(table, view, before, "note", "disks")
      assert posted(view, @form)["owners"] == [beta.id]
    end

    test "a form posted without the count is taken as it is", %{alpha: alpha, beta: beta} do
      {view, table} = open("/mixed", "#items")
      render_click(table, "relation_select", option("owner", alpha))
      type(table, view, %{"owner" => beta.id}, "note", "disk")
      assert posted(view, @form)["owner"] == beta.id
    end
  end

  test "on the filter bar of a page with a list of its own", %{alpha: alpha, beta: beta} do
    form = "#lines-filters form"
    {view, bar} = open("/lines?item=#{alpha.id}", "#lines-filters")
    before = posted(view, form)
    assert before["item"] == alpha.id

    render_click(bar, "relation_select", option("item", beta))
    type(bar, view, before, "q", "disk")
    assert_patch(view, "/lines?item=#{beta.id}")
    assert_patch(view, "/lines?item=#{beta.id}&q=disk")
  end
end
