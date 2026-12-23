defmodule MishkaGervaz.Table.Web.DynamicOptionsTest do
  @moduledoc """
  Tests for dynamic (function-based) filter options support.

  Verifies that:
  - DSL accepts zero-arity functions for filter options
  - FilterBuilder resolves function options at build time
  - Static list options continue to work unchanged
  - A `:static` relation filter over its own resource is filled when the table's state is built
  """
  use ExUnit.Case, async: true

  alias MishkaGervaz.ResourceInfo
  alias MishkaGervaz.Table.Web.State.FilterBuilder.Default, as: FilterBuilder
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Web.State
  alias MishkaGervaz.Test.Resources.DynamicOptionsResource
  alias MishkaGervaz.Test.Web.{GatedItem, LineItem}

  describe "DSL acceptance of function options" do
    test "filter with function options stores a function in DSL config" do
      filter = ResourceInfo.table_filter(DynamicOptionsResource, :language)
      assert is_function(filter.options, 0)
    end

    test "filter with static list options stores a list in DSL config" do
      filter = ResourceInfo.table_filter(DynamicOptionsResource, :category)
      assert is_list(filter.options)
      assert length(filter.options) == 2
    end

    test "calling the function options returns the expected list" do
      filter = ResourceInfo.table_filter(DynamicOptionsResource, :language)
      result = filter.options.()
      assert result == [{"English", "en"}, {"French", "fr"}, {"Arabic", "ar"}]
    end
  end

  describe "FilterBuilder resolves function options" do
    test "function options are resolved to a list after build" do
      config = ResourceInfo.table_config(DynamicOptionsResource)
      filters = FilterBuilder.build(config, DynamicOptionsResource, nil)

      language_filter = Enum.find(filters, &(&1.name == :language))
      assert is_list(language_filter.options)
      assert length(language_filter.options) == 3
    end

    test "resolved function options contain correct values" do
      config = ResourceInfo.table_config(DynamicOptionsResource)
      filters = FilterBuilder.build(config, DynamicOptionsResource, nil)

      language_filter = Enum.find(filters, &(&1.name == :language))
      assert {"English", "en"} in language_filter.options
      assert {"French", "fr"} in language_filter.options
      assert {"Arabic", "ar"} in language_filter.options
    end

    test "static list options remain unchanged after build" do
      config = ResourceInfo.table_config(DynamicOptionsResource)
      filters = FilterBuilder.build(config, DynamicOptionsResource, nil)

      category_filter = Enum.find(filters, &(&1.name == :category))
      assert is_list(category_filter.options)
      assert length(category_filter.options) == 2
    end

    test "text filter without options is unaffected" do
      config = ResourceInfo.table_config(DynamicOptionsResource)
      filters = FilterBuilder.build(config, DynamicOptionsResource, nil)

      search_filter = Enum.find(filters, &(&1.name == :search))
      assert search_filter.options == nil
    end
  end

  describe "auto-detect options from attribute one_of constraint" do
    test "raw DSL entity has nil options for auto-detected filter" do
      filter = ResourceInfo.table_filter(DynamicOptionsResource, :priority)
      assert filter.options == nil
    end

    test "compiled config resolves options from attribute one_of constraint" do
      config = ResourceInfo.table_config(DynamicOptionsResource)
      priority_filter = Enum.find(config.filters.list, &(&1.name == :priority))
      assert is_list(priority_filter.options)
      assert length(priority_filter.options) == 4
    end

    test "auto-detected options are {humanized_label, atom_value} tuples" do
      config = ResourceInfo.table_config(DynamicOptionsResource)
      priority_filter = Enum.find(config.filters.list, &(&1.name == :priority))

      assert {"Low", :low} in priority_filter.options
      assert {"Medium", :medium} in priority_filter.options
      assert {"High", :high} in priority_filter.options
      assert {"Critical", :critical} in priority_filter.options
    end

    test "auto-detected options preserve original atom values" do
      config = ResourceInfo.table_config(DynamicOptionsResource)
      priority_filter = Enum.find(config.filters.list, &(&1.name == :priority))
      values = Enum.map(priority_filter.options, &elem(&1, 1))

      assert :low in values
      assert :medium in values
      assert :high in values
      assert :critical in values
    end

    test "auto-detected options have humanized labels" do
      config = ResourceInfo.table_config(DynamicOptionsResource)
      priority_filter = Enum.find(config.filters.list, &(&1.name == :priority))
      labels = Enum.map(priority_filter.options, &elem(&1, 0))

      assert "Low" in labels
      assert "Medium" in labels
      assert "High" in labels
      assert "Critical" in labels
    end

    test "auto-detected options are resolved as list in FilterBuilder" do
      config = ResourceInfo.table_config(DynamicOptionsResource)
      filters = FilterBuilder.build(config, DynamicOptionsResource, nil)

      priority_filter = Enum.find(filters, &(&1.name == :priority))
      assert is_list(priority_filter.options)
      assert length(priority_filter.options) == 4
    end

    test "auto-detected options remain stable after FilterBuilder build" do
      config = ResourceInfo.table_config(DynamicOptionsResource)
      filters = FilterBuilder.build(config, DynamicOptionsResource, nil)

      priority_filter = Enum.find(filters, &(&1.name == :priority))
      assert {"Low", :low} in priority_filter.options
      assert {"Critical", :critical} in priority_filter.options
    end
  end

  describe "all three option strategies coexist in same resource" do
    test "static, function, and auto-detect filters all have correct options" do
      config = ResourceInfo.table_config(DynamicOptionsResource)
      filters = FilterBuilder.build(config, DynamicOptionsResource, nil)

      category = Enum.find(filters, &(&1.name == :category))
      language = Enum.find(filters, &(&1.name == :language))
      priority = Enum.find(filters, &(&1.name == :priority))

      # Static explicit list
      assert is_list(category.options)
      assert length(category.options) == 2

      # Runtime function callback
      assert is_list(language.options)
      assert length(language.options) == 3

      # Auto-detected from attribute one_of constraint
      assert is_list(priority.options)
      assert length(priority.options) == 4
    end

    test "all three are select type" do
      category = ResourceInfo.table_filter(DynamicOptionsResource, :category)
      language = ResourceInfo.table_filter(DynamicOptionsResource, :language)
      priority = ResourceInfo.table_filter(DynamicOptionsResource, :priority)

      assert category.type == :select
      assert language.type == :select
      assert priority.type == :select
    end
  end

  describe "function options edge cases" do
    test "function returning empty list results in empty options" do
      filter = %MishkaGervaz.Table.Entities.Filter{
        name: :empty_test,
        type: :select,
        options: fn -> [] end
      }

      resolved = MishkaGervaz.Table.Web.State.FilterBuilder.maybe_resolve_options(filter)

      assert resolved.options == []
    end

    test "function returning keyword-style options resolves correctly" do
      filter = %MishkaGervaz.Table.Entities.Filter{
        name: :kw_test,
        type: :select,
        options: fn ->
          [[value: "a", label: "Option A"], [value: "b", label: "Option B"]]
        end
      }

      resolved = MishkaGervaz.Table.Web.State.FilterBuilder.maybe_resolve_options(filter)

      assert length(resolved.options) == 2
    end

    test "nil options remain nil (no function resolution attempted)" do
      filter = %MishkaGervaz.Table.Entities.Filter{
        name: :nil_test,
        type: :select,
        options: nil
      }

      assert filter.options == nil
      refute is_function(filter.options, 0)
    end
  end

  describe "options as a function of the table state" do
    alias MishkaGervaz.Table.Web.State

    defp site_category(state),
      do: Enum.find(state.static.filters, &(&1.name == :site_category)).options

    test "the DSL keeps a one-arity function" do
      filter = ResourceInfo.table_filter(DynamicOptionsResource, :site_category)
      assert is_function(filter.options, 1)
    end

    test "a site admin's table offers what the function gives for their site" do
      state = State.init("t", DynamicOptionsResource, %{id: "u-1", site_id: "site-a"})
      assert site_category(state) == [{"Site site-a", "site-a"}]
    end

    test "a master's table offers what the function gives for a master" do
      state = State.init("t", DynamicOptionsResource, %{id: "u-2", site_id: nil})
      assert site_category(state) == [{"Every site", "every"}]
    end

    test "zero-arity functions and lists are read as before, next to it" do
      state = State.init("t", DynamicOptionsResource, %{id: "u-1", site_id: "site-a"})
      filters = Map.new(state.static.filters, &{&1.name, &1.options})

      assert length(filters.language) == 3
      assert filters.category == [{"Tech", "tech"}, {"Science", "science"}]
    end

    test "the select draws the options the function gave" do
      state = State.init("t", DynamicOptionsResource, %{id: "u-1", site_id: "site-a"})
      filter = Enum.find(state.static.filters, &(&1.name == :site_category))

      html =
        filter
        |> MishkaGervaz.Table.Types.Filter.Select.render_input(
          nil,
          MishkaGervaz.UIAdapters.Tailwind
        )
        |> Phoenix.HTML.Safe.to_iodata()
        |> IO.iodata_to_binary()

      assert html =~ "Site site-a"
      refute html =~ "Every site"
    end
  end

  describe "a :static relation filter over its own resource" do
    setup do
      item = Ash.create!(GatedItem, %{title: "Static pick"}, authorize?: false)
      on_exit(fn -> Ash.destroy!(item, authorize?: false) end)
      %{item: item}
    end

    defp filter(state, name), do: Enum.find(state.static.filters, &(&1.name == name))

    test "has every option of the resource once the table's state is built", %{item: item} do
      state = State.init("lines", LineItem, nil)
      assert {"Static pick", item.id} in filter(state, :owner).options
      refute filter(state, :item).options
    end

    test "keeps its list when the URL sets it", %{item: item} do
      state =
        "lines"
        |> State.init(LineItem, nil)
        |> State.update(filter_values: %{owner: item.id})
        |> State.hydrate_relation_filter_labels()

      drawn =
        Shared.merge_relation_filter_state(state.static.filters, state.relation_filter_state)

      assert {"Static pick", item.id} in Enum.find(drawn, &(&1.name == :owner)).options
    end
  end
end
