# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.OptionSearchTest do
  @moduledoc """
  An option is found by the name it shows. A label that a translation puts together holds invisible
  direction marks around each value, and what is typed holds none, or holds them when the shown name
  was pasted. What is shown and what is picked keep theirs.
  """
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias MishkaGervaz.Form.Web.DataLoader.RelationLoader, as: FormLoader
  alias MishkaGervaz.Helpers
  alias MishkaGervaz.Table.Web.DataLoader.RelationLoader, as: TableLoader
  alias MishkaGervaz.UIAdapters.Tailwind

  @english {"\u2068Page\u2069: before \u2068create\u2069", "page:before_create"}
  @arabic {"\u2068صفحة\u2069: قبل \u2068إنشاء\u2069", "ar:page"}
  @other {"\u2068Media\u2069: after \u2068delete\u2069", "media:after_delete"}
  @options [@english, @arabic, @other]

  @searches [
    {"Page: before create", @english},
    {"before CREATE", @english},
    {"\u2068Page\u2069: before \u2068create\u2069", @english},
    {"\u200Fbefore create\u200E", @english},
    {"صفحة: قبل إنشاء", @arabic},
    {"قبل إنشاء", @arabic},
    {"\u2067قبل \u2068إنشاء\u2069\u2069", @arabic}
  ]

  describe "search_text/1" do
    test "leaves out the direction marks and the case, and nothing else" do
      assert Helpers.search_text("\u2068Page\u2069: Before") == "page: before"
      assert Helpers.search_text("\u061Cصفحة\u200F") == "صفحة"
      assert Helpers.search_text(:blog_post) == "blog_post"
      assert Helpers.search_text(nil) == ""
    end

    test "keeps the joiners that are part of how a word is written" do
      assert Helpers.search_text("نامه\u200Cها") == "نامه\u200Cها"
    end
  end

  for {{typed, option}, at} <- Enum.with_index(@searches) do
    @typed typed
    @option option

    test "a form's list finds the option typed as shown (#{at})" do
      assert FormLoader.matching_options(@options, @typed) == [@option]

      assert FormLoader.matching_options([{"Events", @options}], @typed) ==
               [{"Events", [@option]}]
    end

    test "a table's filter finds it (#{at})" do
      assert %{options: [@option], total_count: 1} =
               TableLoader.static_page(%{include_nil: nil}, @options, @typed)
    end

    test "a combobox narrows to it (#{at})" do
      assert drawn(:combobox, %{options: @options, value: @typed}) == [elem(@option, 0)]
    end

    test "a searched picker keeps the pick the search holds (#{at})" do
      {label, value} = @option
      found = %{options: [], search_term: @typed, selected_options: [@option]}

      assert drawn(:search_select, Map.merge(found, %{value: value, selected_label: label})) ==
               [label]

      assert drawn(:multi_select, Map.put(found, :selected, [value])) == [label]
    end
  end

  test "a group is found by its own name, and what is typed elsewhere finds nothing" do
    group = {"\u2068Mishka\u2069 Blog", [@english]}

    assert FormLoader.matching_options([group], "mishka blog") == [group]
    assert FormLoader.matching_options([group], "mishka shop") == []
    assert FormLoader.matching_options(@options, "after create") == []
  end

  defp drawn(control, assigns) do
    html =
      Tailwind
      |> apply(control, [
        Map.merge(
          %{
            __changed__: nil,
            id: "events",
            name: :event,
            field: nil,
            placeholder: nil,
            dropdown_open?: true
          },
          assigns
        )
      ])
      |> rendered_to_string()
      |> LazyHTML.from_fragment()

    for option <- LazyHTML.query(html, "[role=option]"),
        do: option |> LazyHTML.text() |> String.trim()
  end
end
