defmodule MishkaGervaz.Form.Web.DataLoader.RelationLoaderTest do
  @moduledoc """
  Tests for form RelationLoader value_field support.

  Uses ETS-backed test resources from relation_loader_resources.ex.
  Verifies that the value_field option correctly changes which attribute
  is used as the option value (instead of always using record.id).
  """
  use ExUnit.Case, async: false

  @moduletag :capture_log

  alias MishkaGervaz.Form.Web.DataLoader.RelationLoader.Default, as: RelationLoader

  alias MishkaGervaz.Test.RelationLoader.{
    NoPaginationResource,
    OptionalPaginationResource,
    RequiredPaginationResource
  }

  defp master_user, do: %{id: "master-123", site_id: nil, role: :admin}

  defp create_records(resource, count, attrs_fn \\ fn i -> %{name: "Item #{i}"} end) do
    Enum.map(1..count, fn i ->
      attrs = attrs_fn.(i)
      Ash.create!(resource, attrs)
    end)
  end

  defp clear_ets(resource) do
    try do
      MishkaGervaz.Test.Ets.stop(resource)
    rescue
      _ -> :ok
    end
  end

  setup do
    on_exit(fn ->
      clear_ets(NoPaginationResource)
      clear_ets(OptionalPaginationResource)
      clear_ets(RequiredPaginationResource)
    end)

    :ok
  end

  defp build_field(resource, opts \\ []) do
    %{
      name: Keyword.get(opts, :name, :test_field),
      type: :relation,
      mode: Keyword.get(opts, :mode, :static),
      resource: resource,
      display_field: Keyword.get(opts, :display_field, :name),
      value_field: Keyword.get(opts, :value_field, nil),
      load_action: Keyword.get(opts, :load_action, :read),
      page_size: Keyword.get(opts, :page_size, 20),
      include_nil: Keyword.get(opts, :include_nil, false),
      search_field: Keyword.get(opts, :search_field, nil),
      load: Keyword.get(opts, :load, nil)
    }
  end

  defp build_state(user) do
    %{
      current_user: user,
      master_user?: user.site_id == nil
    }
  end

  # ============================================================================
  # load_options - default behavior (value_field: nil)
  # ============================================================================

  describe "load_options default (value_field: nil) uses record.id" do
    test "static mode returns {display, id} tuples" do
      records = create_records(NoPaginationResource, 3)
      field = build_field(NoPaginationResource)
      state = build_state(master_user())

      {:ok, options, false} = RelationLoader.load_options(field, state)

      assert length(options) == 3
      ids = Enum.map(records, &to_string(&1.id))

      Enum.each(options, fn {label, value} ->
        assert is_binary(label)
        assert value in ids
      end)
    end

    test "paginated mode returns {display, id} tuples" do
      records = create_records(OptionalPaginationResource, 5)
      field = build_field(OptionalPaginationResource, mode: :load_more, page_size: 10)
      state = build_state(master_user())

      {:ok, options, false} = RelationLoader.load_options(field, state)

      assert length(options) == 5
      ids = Enum.map(records, &to_string(&1.id))

      Enum.each(options, fn {_label, value} ->
        assert value in ids
      end)
    end
  end

  # ============================================================================
  # load_options - value_field set
  # ============================================================================

  describe "load_options with value_field uses specified attribute" do
    test "static mode returns {display, custom_value} tuples" do
      records =
        create_records(NoPaginationResource, 3, fn i -> %{name: "Cat #{i}", title: "T#{i}"} end)

      field = build_field(NoPaginationResource, value_field: :name)
      state = build_state(master_user())

      {:ok, options, false} = RelationLoader.load_options(field, state)

      assert length(options) == 3
      names = Enum.map(records, &to_string(&1.name))

      Enum.each(options, fn {_label, value} ->
        assert value in names
      end)

      ids = Enum.map(records, &to_string(&1.id))

      Enum.each(options, fn {_label, value} ->
        refute value in ids
      end)
    end

    test "paginated mode returns {display, custom_value} tuples" do
      records =
        create_records(OptionalPaginationResource, 5, fn i ->
          %{name: "Item #{i}", title: "Title #{i}"}
        end)

      field =
        build_field(OptionalPaginationResource,
          mode: :load_more,
          page_size: 10,
          value_field: :title
        )

      state = build_state(master_user())

      {:ok, options, false} = RelationLoader.load_options(field, state)

      assert length(options) == 5
      titles = Enum.map(records, &to_string(&1.title))

      Enum.each(options, fn {_label, value} ->
        assert value in titles
      end)
    end

    test "display_field and value_field can be different attributes" do
      create_records(NoPaginationResource, 2, fn i ->
        %{name: "Name #{i}", title: "Title #{i}"}
      end)

      field = build_field(NoPaginationResource, display_field: :name, value_field: :title)
      state = build_state(master_user())

      {:ok, options, false} = RelationLoader.load_options(field, state)

      Enum.each(options, fn {label, value} ->
        assert String.starts_with?(label, "Name ")
        assert String.starts_with?(value, "Title ")
      end)
    end

    test "value_field with include_nil prepends nil option" do
      create_records(NoPaginationResource, 2, fn i -> %{name: "Cat #{i}"} end)

      field =
        build_field(NoPaginationResource, value_field: :name, include_nil: "No Selection")

      state = build_state(master_user())

      {:ok, options, false} = RelationLoader.load_options(field, state)

      assert length(options) == 3
      assert hd(options) == {"No Selection", "__nil__"}

      Enum.each(tl(options), fn {_label, value} ->
        refute value == "__nil__"
      end)
    end

    test "value_field nil attribute falls back to record.id" do
      records =
        create_records(NoPaginationResource, 2, fn i -> %{name: "Item #{i}", title: nil} end)

      field = build_field(NoPaginationResource, value_field: :title)
      state = build_state(master_user())

      {:ok, options, false} = RelationLoader.load_options(field, state)

      ids = Enum.map(records, &to_string(&1.id))

      Enum.each(options, fn {_label, value} ->
        assert value in ids
      end)
    end
  end

  # ============================================================================
  # search_options - value_field set
  # ============================================================================

  describe "search_options with value_field" do
    test "returns {display, custom_value} tuples matching search" do
      create_records(OptionalPaginationResource, 5, fn i -> %{name: "Alpha #{i}"} end)
      create_records(OptionalPaginationResource, 3, fn i -> %{name: "Beta #{i}"} end)

      field =
        build_field(OptionalPaginationResource,
          mode: :search,
          page_size: 20,
          value_field: :name,
          search_field: :name
        )

      state = build_state(master_user())

      {:ok, options, false} = RelationLoader.search_options(field, state, "Alpha")

      assert length(options) == 5

      Enum.each(options, fn {label, value} ->
        assert String.contains?(label, "Alpha")
        assert String.contains?(value, "Alpha")
      end)
    end

    test "search without value_field uses record.id as value" do
      records = create_records(OptionalPaginationResource, 5, fn i -> %{name: "Alpha #{i}"} end)
      create_records(OptionalPaginationResource, 3, fn i -> %{name: "Beta #{i}"} end)

      field =
        build_field(OptionalPaginationResource,
          mode: :search,
          page_size: 20,
          search_field: :name
        )

      state = build_state(master_user())

      {:ok, options, false} = RelationLoader.search_options(field, state, "Alpha")

      assert length(options) == 5
      ids = Enum.map(records, &to_string(&1.id))

      Enum.each(options, fn {_label, value} ->
        assert value in ids
      end)
    end
  end

  # ============================================================================
  # search_options - include_nil
  # ============================================================================

  describe "search_options with include_nil" do
    setup do
      create_records(OptionalPaginationResource, 3, fn i -> %{name: "Alpha #{i}"} end)
      create_records(OptionalPaginationResource, 2, fn i -> %{name: "Beta #{i}"} end)

      field =
        build_field(OptionalPaginationResource,
          mode: :search,
          search_field: :name,
          include_nil: fn -> "All items" end
        )

      %{field: field, state: build_state(master_user())}
    end

    test "a typed search lists only its matches, so the first one is the first Down picks", %{
      field: field,
      state: state
    } do
      assert {:ok, found, false} = RelationLoader.search_options(field, state, "Alpha")

      assert length(found) == 3
      refute Enum.any?(found, fn {_label, value} -> value == "__nil__" end)
    end

    test "the list no search narrows still leads with the empty choice", %{
      field: field,
      state: state
    } do
      assert {:ok, [{"All items", "__nil__"} | rest], false} =
               RelationLoader.load_options(field, state)

      assert length(rest) == 5

      assert {:ok, [{"All items", "__nil__"} | _], false} =
               RelationLoader.search_options(field, state, "")
    end

    test "nil_choice/3 keeps the empty choice for the first page of an unsearched list only" do
      field = %{include_nil: "None"}
      alias MishkaGervaz.Form.Web.DataLoader.RelationLoader, as: Loader

      assert Loader.nil_choice(field, 1, nil) == "None"
      assert Loader.nil_choice(field, 1, {:name, ""}) == "None"
      assert Loader.nil_choice(field, 1, {:name, "Al"}) == false
      assert Loader.nil_choice(field, 1, "Al") == false
      assert Loader.nil_choice(field, 2, nil) == false
    end
  end

  # ============================================================================
  # search_options - letter case
  # ============================================================================

  describe "search_options letter case" do
    test "matches records whatever the case of the search term" do
      create_records(OptionalPaginationResource, 3, fn i -> %{name: "Alpha #{i}"} end)
      create_records(OptionalPaginationResource, 2, fn i -> %{name: "Beta #{i}"} end)

      field =
        build_field(OptionalPaginationResource,
          mode: :search,
          page_size: 20,
          search_field: :name
        )

      state = build_state(master_user())

      {:ok, options, false} = RelationLoader.search_options(field, state, "aLPHA")

      assert length(options) == 3
      assert Enum.all?(options, fn {label, _id} -> String.starts_with?(label, "Alpha") end)
    end
  end

  # ============================================================================
  # resolve_selected - value_field set
  # ============================================================================

  describe "resolve_selected with value_field" do
    test "resolves by value_field attribute instead of :id" do
      records =
        create_records(NoPaginationResource, 5, fn i -> %{name: "Category #{i}"} end)

      selected_names = records |> Enum.take(3) |> Enum.map(&to_string(&1.name))
      field = build_field(NoPaginationResource, value_field: :name)
      state = build_state(master_user())

      {:ok, matched} = RelationLoader.resolve_selected(field, state, selected_names)

      assert length(matched) == 3

      Enum.each(matched, fn {label, value} ->
        assert is_binary(label)
        assert value in selected_names
      end)
    end

    test "resolve_selected without value_field resolves by :id" do
      records = create_records(NoPaginationResource, 5)
      selected_ids = records |> Enum.take(3) |> Enum.map(&to_string(&1.id))

      field = build_field(NoPaginationResource)
      state = build_state(master_user())

      {:ok, matched} = RelationLoader.resolve_selected(field, state, selected_ids)

      assert length(matched) == 3

      Enum.each(matched, fn {_label, value} ->
        assert value in selected_ids
      end)
    end

    test "resolve_selected with value_field returns empty for non-matching values" do
      create_records(NoPaginationResource, 3, fn i -> %{name: "Cat #{i}"} end)

      field = build_field(NoPaginationResource, value_field: :name)
      state = build_state(master_user())

      {:ok, matched} = RelationLoader.resolve_selected(field, state, ["nonexistent_value"])

      assert matched == []
    end

    test "resolve_selected with value_field handles empty list" do
      field = build_field(NoPaginationResource, value_field: :name)
      state = build_state(master_user())

      {:ok, matched} = RelationLoader.resolve_selected(field, state, [])
      assert matched == []
    end

    test "resolve_selected with value_field handles nil" do
      field = build_field(NoPaginationResource, value_field: :name)
      state = build_state(master_user())

      {:ok, matched} = RelationLoader.resolve_selected(field, state, nil)
      assert matched == []
    end

    test "resolve_selected fallback with value_field on required pagination resource" do
      records =
        create_records(RequiredPaginationResource, 3, fn i -> %{name: "ReqItem #{i}"} end)

      selected_names = records |> Enum.take(2) |> Enum.map(&to_string(&1.name))

      field = build_field(RequiredPaginationResource, value_field: :name)
      state = build_state(master_user())

      {:ok, matched} = RelationLoader.resolve_selected(field, state, selected_names)

      assert length(matched) == 2

      Enum.each(matched, fn {_label, value} ->
        assert value in selected_names
      end)
    end

    test "resolve_selected fallback without value_field on required pagination resource" do
      records = create_records(RequiredPaginationResource, 3)
      selected_ids = records |> Enum.take(2) |> Enum.map(&to_string(&1.id))

      field = build_field(RequiredPaginationResource)
      state = build_state(master_user())

      {:ok, matched} = RelationLoader.resolve_selected(field, state, selected_ids)

      assert length(matched) == 2

      Enum.each(matched, fn {_label, value} ->
        assert value in selected_ids
      end)
    end
  end

  # ============================================================================
  # Static options (no resource) - value_field has no effect
  # ============================================================================

  describe "static options without resource" do
    test "value_field is ignored when no resource is set" do
      static_options = [{"Option A", "val_a"}, {"Option B", "val_b"}]

      field = %{
        name: :test_field,
        type: :relation,
        resource: nil,
        options: static_options,
        value_field: :some_field,
        mode: :static
      }

      state = build_state(master_user())

      {:ok, options, false} = RelationLoader.load_options(field, state)

      assert options == static_options
    end

    test "resolve_selected with static options ignores value_field" do
      static_options = [{"Option A", "val_a"}, {"Option B", "val_b"}, {"Option C", "val_c"}]

      field = %{
        name: :test_field,
        type: :relation,
        resource: nil,
        options: static_options,
        value_field: :some_field,
        mode: :static
      }

      state = build_state(master_user())

      {:ok, matched} = RelationLoader.resolve_selected(field, state, ["val_a", "val_c"])

      assert length(matched) == 2
      assert {"Option A", "val_a"} in matched
      assert {"Option C", "val_c"} in matched
    end
  end

  # OPTIONS THAT FOLLOW ANOTHER FIELD. With no resource behind it, a relation field may take its
  # options from the form state, read again on every load — the languages of whichever site is picked.
  describe "static options that are a function of the form state" do
    defp by_site(state) do
      case state.field_values[:site_id] do
        "site-a" -> [{"EN", "en"}, {"AR", "ar"}]
        "__nil__" -> [{"EN", "en"}, {"AR", "ar"}, {"FR", "fr"}]
        _none -> []
      end
    end

    defp language_field,
      do: %{name: :language, type: :relation, resource: nil, options: &by_site/1, mode: :search}

    defp picked(site_id),
      do: Map.put(build_state(master_user()), :field_values, %{site_id: site_id})

    test "load_options reads the parent's value as it is now" do
      assert {:ok, [], false} = RelationLoader.load_options(language_field(), picked(nil))

      assert {:ok, [{"EN", "en"}, {"AR", "ar"}], false} =
               RelationLoader.load_options(language_field(), picked("site-a"))

      assert {:ok, [_, _, {"FR", "fr"}], false} =
               RelationLoader.load_options(language_field(), picked("__nil__"))
    end

    test "search_options searches the state's options" do
      assert {:ok, [{"FR", "fr"}], false} =
               RelationLoader.search_options(language_field(), picked("__nil__"), "fr")

      assert {:ok, [], false} =
               RelationLoader.search_options(language_field(), picked("site-a"), "fr")
    end

    test "resolve_selected reads a value back from the state's options" do
      assert {:ok, [{"AR", "ar"}]} =
               RelationLoader.resolve_selected(language_field(), picked("site-a"), ["ar"])
    end

    test "include_nil leads the options no search narrows, and a typed search shows only its matches" do
      field = Map.put(language_field(), :include_nil, fn -> "Every language" end)

      assert {:ok, [{"Every language", "__nil__"}, {"EN", "en"}, {"AR", "ar"}], false} =
               RelationLoader.load_options(field, picked("site-a"))

      assert {:ok, [{"AR", "ar"}], false} =
               RelationLoader.search_options(field, picked("site-a"), "ar")

      assert {:ok, [{"Every language", "__nil__"} | _], false} =
               RelationLoader.search_options(field, picked("site-a"), "")
    end

    test "grouped options are searched by group and by option, and read back with their group" do
      grouped = [
        {"Blog", [{"Post", "blog:post"}, {"Tag", "blog:tag"}]},
        {"Docs", [{"Page", "docs:page"}]}
      ]

      field = %{language_field() | options: fn _state -> grouped end}

      assert {:ok, ^grouped, false} = RelationLoader.load_options(field, picked(nil))

      assert {:ok, [{"Blog", [{"Tag", "blog:tag"}]}], false} =
               RelationLoader.search_options(field, picked(nil), "tag")

      assert {:ok, [{"Docs", [{"Page", "docs:page"}]}], false} =
               RelationLoader.search_options(field, picked(nil), "doc")

      assert {:ok, [{"Blog · Post", "blog:post"}]} =
               RelationLoader.resolve_selected(field, picked(nil), ["blog:post"])
    end

    test "a paged field shows page_size options a page, a group split across pages" do
      grouped = [
        {"Blog", [{"Post", "blog:post"}, {"Tag", "blog:tag"}, {"Feed", "blog:feed"}]},
        {"Docs", [{"Page", "docs:page"}]}
      ]

      field = %{language_field() | options: fn _state -> grouped end} |> Map.put(:page_size, 2)

      assert {:ok, [{"Blog", [{"Post", "blog:post"}, {"Tag", "blog:tag"}]}] = first, true} =
               RelationLoader.load_options(field, picked(nil))

      assert {:ok,
              [{"Blog", [{"Feed", "blog:feed"}]}, {"Docs", [{"Page", "docs:page"}]}] = second,
              false} = RelationLoader.load_options(field, picked(nil), page: 2)

      assert MishkaGervaz.Form.Web.DataLoader.RelationLoader.append_page(first, second) == grouped
    end

    test "a paged field with no page_size shows 15 options, a static one shows them all" do
      many = for n <- 1..20, do: {"L#{n}", "l#{n}"}
      field = %{language_field() | options: many}

      assert {:ok, shown, true} = RelationLoader.load_options(field, picked(nil))
      assert length(shown) == 15
      assert {:ok, rest, false} = RelationLoader.search_options(field, picked(nil), "l", page: 2)
      assert length(rest) == 5

      assert {:ok, ^many, false} =
               RelationLoader.load_options(%{field | mode: :static}, picked(nil))
    end

    test "a bare value a function gives is its own label" do
      field = %{language_field() | options: fn _state -> ["USD", :eur] end}

      assert {:ok, [{"USD", "USD"}, {"eur", :eur}], false} =
               RelationLoader.load_options(field, picked(nil))
    end

    test "a zero-arity function still works, and a list is its own options" do
      zero = %{language_field() | options: fn -> [{"EN", "en"}] end}
      assert {:ok, [{"EN", "en"}], false} = RelationLoader.load_options(zero, picked(nil))

      assert MishkaGervaz.Form.Web.DataLoader.RelationLoader.field_options(
               %{options: [{"X", "x"}]},
               %{}
             ) == [{"X", "x"}]
    end
  end

  # ============================================================================
  # Pagination boundary with value_field
  # ============================================================================

  describe "pagination with value_field" do
    test "paginated load_more with value_field respects page boundaries" do
      create_records(OptionalPaginationResource, 15, fn i ->
        %{name: "Page Item #{i}"}
      end)

      field =
        build_field(OptionalPaginationResource,
          mode: :load_more,
          page_size: 5,
          value_field: :name
        )

      state = build_state(master_user())

      {:ok, page1, true} = RelationLoader.load_options(field, state, page: 1)
      {:ok, page2, true} = RelationLoader.load_options(field, state, page: 2)
      {:ok, page3, false} = RelationLoader.load_options(field, state, page: 3)

      assert length(page1) == 5
      assert length(page2) == 5
      assert length(page3) == 5

      all_values = Enum.map(page1 ++ page2 ++ page3, &elem(&1, 1))
      assert Enum.all?(all_values, &String.starts_with?(&1, "Page Item "))

      refute Enum.any?(all_values, fn v ->
               String.match?(v, ~r/^[0-9a-f]{8}-/)
             end)
    end

    test "include_nil only on first page with value_field" do
      create_records(OptionalPaginationResource, 10, fn i ->
        %{name: "Item #{i}"}
      end)

      field =
        build_field(OptionalPaginationResource,
          mode: :load_more,
          page_size: 5,
          value_field: :name,
          include_nil: "None"
        )

      state = build_state(master_user())

      {:ok, page1, true} = RelationLoader.load_options(field, state, page: 1)
      {:ok, page2, false} = RelationLoader.load_options(field, state, page: 2)

      assert hd(page1) == {"None", "__nil__"}
      assert length(page1) == 6

      refute Enum.any?(page2, fn {_, v} -> v == "__nil__" end)
      assert length(page2) == 5
    end
  end

  # ============================================================================
  # An option's label
  # ============================================================================

  describe "an option's label" do
    setup do
      named = Ash.create!(OptionalPaginationResource, %{name: "Named", title: "1.0 — Stable"})
      unnamed = Ash.create!(OptionalPaginationResource, %{name: "Unnamed"})

      %{named: named, unnamed: unnamed}
    end

    test "is the record's id when the display field is empty on it, in every mode", ctx do
      state = build_state(master_user())
      ids = [to_string(ctx.named.id), to_string(ctx.unnamed.id)]

      for field <- [
            build_field(OptionalPaginationResource, display_field: :title),
            build_field(OptionalPaginationResource, display_field: :title, mode: :search)
          ] do
        {:ok, options, false} = RelationLoader.load_options(field, state)
        {:ok, selected} = RelationLoader.resolve_selected(field, state, ids)

        for labels <- [
              Map.new(options, &{elem(&1, 1), elem(&1, 0)}),
              Map.new(selected, &{elem(&1, 1), elem(&1, 0)})
            ] do
          assert labels[to_string(ctx.named.id)] == "1.0 — Stable"
          assert labels[to_string(ctx.unnamed.id)] == to_string(ctx.unnamed.id)
        end
      end
    end

    test "is what a two-argument display field makes of the record and the form state", ctx do
      label = fn record, state ->
        "#{record.name} (#{if state.master_user?, do: "master", else: "site"})"
      end

      field = build_field(OptionalPaginationResource, display_field: label, mode: :search)
      master = build_state(master_user())
      site = build_state(%{id: "site-1", site_id: "site-a", role: :admin})

      {:ok, options, false} = RelationLoader.load_options(field, master)
      assert {"Named (master)", to_string(ctx.named.id)} in options

      {:ok, found, false} = RelationLoader.search_options(field, site, "Unnamed")
      assert found == [{"Unnamed (site)", to_string(ctx.unnamed.id)}]

      {:ok, selected} = RelationLoader.resolve_selected(field, master, [to_string(ctx.named.id)])
      assert selected == [{"Named (master)", to_string(ctx.named.id)}]
    end

    test "of a static relation loaded with the form is read the same way", ctx do
      fields = [
        Map.put(
          build_field(OptionalPaginationResource, name: :by_title, display_field: :title),
          :type,
          :relation
        ),
        Map.put(
          build_field(OptionalPaginationResource,
            name: :by_role,
            display_field: fn record, state -> "#{record.name}/#{state.master_user?}" end
          ),
          :type,
          :relation
        )
      ]

      loaded =
        MishkaGervaz.Form.Web.State.Helpers.load_static_relation_options(
          fields,
          master_user(),
          true
        )

      assert {to_string(ctx.unnamed.id), to_string(ctx.unnamed.id)} in loaded.by_title.options
      assert {"1.0 — Stable", to_string(ctx.named.id)} in loaded.by_title.options
      assert {"Named/true", to_string(ctx.named.id)} in loaded.by_role.options
    end
  end
end
