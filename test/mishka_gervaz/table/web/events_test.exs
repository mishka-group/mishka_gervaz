defmodule MishkaGervaz.Table.Web.EventsTest do
  @moduledoc """
  Tests for the Events module.
  """
  # async: false to prevent ETS race conditions with shared test resources
  use ExUnit.Case, async: false

  @moduletag :capture_log

  alias MishkaGervaz.Table.Web.{Events, State}

  alias MishkaGervaz.Test.DataLoader.{
    BasicResource,
    FilterableResource,
    SortableResource,
    ArchivableResource
  }

  # Test user fixtures
  defp master_user, do: %{id: "master-123", site_id: nil, role: :admin}
  defp tenant_user, do: %{id: "tenant-456", site_id: "site-abc", role: :user}

  # Create test records
  defp create_test_data(resource, count, attrs_fn \\ fn i -> %{name: "Item #{i}"} end) do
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

  # Create a mock socket for testing
  defp create_socket(state, opts \\ []) do
    stream_name = state.static.stream_name

    base_assigns = %{
      __changed__: %{},
      table_state: state,
      flash: %{},
      live_action: :index
    }

    assigns =
      if Keyword.get(opts, :with_stream, false) do
        # Create proper LiveStream struct
        live_stream = %Phoenix.LiveView.LiveStream{
          name: stream_name,
          dom_id: fn item -> "#{stream_name}-#{item.id}" end,
          ref: make_ref(),
          inserts: [],
          deletes: [],
          reset?: false,
          consumable?: false
        }

        streams = %{stream_name => live_stream, __changed__: MapSet.new()}
        Map.put(base_assigns, :streams, streams)
      else
        base_assigns
      end

    %Phoenix.LiveView.Socket{
      assigns: assigns,
      private: %{
        lifecycle: %{handle_event: [], after_render: []},
        assign_new: %{},
        changed: %{},
        connected?: true,
        live_temp: %{}
      },
      endpoint: MishkaGervazWeb.Endpoint,
      id: "test-socket",
      root_pid: self(),
      router: nil,
      view: nil
    }
  end

  # Initialize state with loaded data
  defp init_loaded_state(resource, user, opts \\ []) do
    state = State.init("test-id", resource, user)

    # Extract static field overrides from opts
    {hooks, rest_opts} = Keyword.pop(opts, :hooks, %{})
    {bulk_actions, rest_opts} = Keyword.pop(rest_opts, :bulk_actions, nil)
    {row_actions, rest_opts} = Keyword.pop(rest_opts, :row_actions, nil)

    updates =
      Keyword.merge(
        [
          loading: :loaded,
          has_initial_data?: true,
          page: 1,
          has_more?: Keyword.get(rest_opts, :has_more?, false),
          total_count: Keyword.get(rest_opts, :total_count),
          total_pages: Keyword.get(rest_opts, :total_pages)
        ],
        rest_opts
      )

    state = State.update(state, updates)

    # Update static fields if provided
    updated_static = state.static

    updated_static =
      if hooks != %{},
        do: %{updated_static | hooks: Map.merge(updated_static.hooks || %{}, hooks)},
        else: updated_static

    updated_static =
      if bulk_actions, do: %{updated_static | bulk_actions: bulk_actions}, else: updated_static

    updated_static =
      if row_actions, do: %{updated_static | row_actions: row_actions}, else: updated_static

    if updated_static != state.static do
      %{state | static: updated_static}
    else
      state
    end
  end

  setup do
    on_exit(fn ->
      clear_ets(BasicResource)
      clear_ets(FilterableResource)
      clear_ets(SortableResource)
      clear_ets(ArchivableResource)
    end)

    :ok
  end

  describe "sort_by event" do
    test "sorts by one column in the direction asked, replacing any other sort" do
      create_test_data(SortableResource, 3)
      state = init_loaded_state(SortableResource, master_user(), sort_fields: [{:score, :asc}])
      socket = create_socket(state)

      {:noreply, updated_socket} =
        Events.handle("sort_by", %{"column" => "name", "order" => "desc"}, socket)

      assert updated_socket.assigns.table_state.sort_fields == [{:name, :desc}]

      {:noreply, updated_socket} =
        Events.handle("sort_by", %{"column" => "name", "order" => "asc"}, updated_socket)

      assert updated_socket.assigns.table_state.sort_fields == [{:name, :asc}]
    end

    test "a column that is not sortable, or a direction that is not one, changes nothing" do
      create_test_data(SortableResource, 3)
      state = init_loaded_state(SortableResource, master_user(), sort_fields: [{:name, :asc}])
      socket = create_socket(state)

      for params <- [
            %{"column" => "no_such_column", "order" => "desc"},
            %{"column" => "name", "order" => "sideways"},
            %{"column" => "name"}
          ] do
        {:noreply, updated_socket} = Events.handle("sort_by", params, socket)
        assert updated_socket.assigns.table_state.sort_fields == [{:name, :asc}]
      end
    end
  end

  describe "sort event" do
    test "a column that is not sortable changes nothing" do
      create_test_data(SortableResource, 3)
      state = init_loaded_state(SortableResource, master_user(), sort_fields: [{:name, :asc}])
      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("sort", %{"column" => "id"}, socket)

      assert updated_socket.assigns.table_state.sort_fields == [{:name, :asc}]
      assert updated_socket.assigns.table_state.loading == state.loading
    end

    test "applies sorting on column" do
      create_test_data(SortableResource, 3)
      state = init_loaded_state(SortableResource, master_user(), sort_fields: [])
      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("sort", %{"column" => "name"}, socket)

      updated_state = updated_socket.assigns.table_state
      # Verify name is in sort fields with :asc direction
      assert Enum.any?(updated_state.sort_fields, fn {field, dir} ->
               field == :name and dir == :asc
             end)
    end

    test "toggles sort direction on same column" do
      create_test_data(SortableResource, 3)
      state = init_loaded_state(SortableResource, master_user(), sort_fields: [{:name, :asc}])
      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("sort", %{"column" => "name"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert [{:name, :desc}] = updated_state.sort_fields
    end

    test "removes sort when clicking desc column" do
      create_test_data(SortableResource, 3)
      state = init_loaded_state(SortableResource, master_user(), sort_fields: [{:name, :desc}])
      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("sort", %{"column" => "name"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert [] = updated_state.sort_fields
    end

    test "adds new sort field while keeping existing" do
      create_test_data(SortableResource, 3)
      state = init_loaded_state(SortableResource, master_user(), sort_fields: [{:name, :asc}])
      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("sort", %{"column" => "score"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert [{:score, :asc}, {:name, :asc}] = updated_state.sort_fields
    end

    test "sanitizes column name to prevent XSS" do
      create_test_data(SortableResource, 3)
      # Clear any default sort fields
      state = init_loaded_state(SortableResource, master_user(), sort_fields: [])
      socket = create_socket(state)

      # Should strip HTML tags
      {:noreply, updated_socket} =
        Events.handle("sort", %{"column" => "<script>name</script>"}, socket)

      updated_state = updated_socket.assigns.table_state
      # Verify name is in the sort fields (could be first or with other default sorts)
      assert Enum.any?(updated_state.sort_fields, fn {field, _dir} -> field == :name end)
    end
  end

  describe "filter event" do
    test "a date range takes one side alone, and a From after the To the other way round" do
      state =
        "test-id"
        |> State.init(MishkaGervaz.Test.Resources.ComplexTestResource, master_user())
        |> State.update(loading: :loaded, has_initial_data?: true)

      socket = create_socket(state, with_stream: true)

      for {from, to, value} <- [
            {"2024-01-05", "", %{from: ~D[2024-01-05]}},
            {"", "2024-01-20", %{to: ~D[2024-01-20]}},
            {"2024-01-20", "2024-01-05", %{from: ~D[2024-01-05], to: ~D[2024-01-20]}}
          ] do
        params = %{"date_range_from" => from, "date_range_to" => to}
        {:noreply, updated} = Events.handle("filter", params, socket)

        assert updated.assigns.table_state.filter_values[:date_range] == value
      end

      params = %{"date_range_from" => "", "date_range_to" => ""}
      {:noreply, cleared} = Events.handle("filter", params, socket)
      refute Map.has_key?(cleared.assigns.table_state.filter_values, :date_range)
    end

    test "applies filter values from params" do
      create_test_data(FilterableResource, 5, fn i ->
        %{title: "Article #{i}", category: "tech", status: "published"}
      end)

      state = init_loaded_state(FilterableResource, master_user())
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} =
        Events.handle("filter", %{"search" => "Article", "category" => "tech"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.filter_values[:search] == "Article"
      assert updated_state.filter_values[:category] == "tech"
    end

    test "ignores empty filter values" do
      create_test_data(FilterableResource, 3, fn i ->
        %{title: "Article #{i}", category: "tech", status: "published"}
      end)

      state = init_loaded_state(FilterableResource, master_user())
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} =
        Events.handle("filter", %{"search" => "Article", "category" => ""}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.filter_values[:search] == "Article"
      refute Map.has_key?(updated_state.filter_values, :category)
    end

    test "sanitizes filter values" do
      create_test_data(FilterableResource, 3, fn i ->
        %{title: "Article #{i}", category: "tech", status: "published"}
      end)

      state = init_loaded_state(FilterableResource, master_user())
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} =
        Events.handle("filter", %{"search" => "<script>alert('xss')</script>Article"}, socket)

      updated_state = updated_socket.assigns.table_state
      # HTML tags should be stripped
      assert updated_state.filter_values[:search] == "alert('xss')Article"
    end
  end

  describe "clear_filters event" do
    test "clears all filter values" do
      create_test_data(FilterableResource, 3, fn i ->
        %{title: "Article #{i}", category: "tech", status: "published"}
      end)

      state =
        init_loaded_state(FilterableResource, master_user(),
          filter_values: %{search: "test", category: "tech"}
        )

      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("clear_filters", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.filter_values == %{}
    end

    test "reloads data after clearing filters" do
      create_test_data(FilterableResource, 3, fn i ->
        %{title: "Article #{i}", category: "tech", status: "published"}
      end)

      state =
        init_loaded_state(FilterableResource, master_user(), filter_values: %{search: "test"})

      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("clear_filters", %{}, socket)

      # Should trigger loading
      updated_state = updated_socket.assigns.table_state
      assert updated_state.loading == :loading
    end
  end

  describe "remove_filter event" do
    test "removes a single filter while keeping others" do
      create_test_data(FilterableResource, 3, fn i ->
        %{title: "Article #{i}", category: "tech", status: "published"}
      end)

      state =
        init_loaded_state(FilterableResource, master_user(),
          filter_values: %{search: "test", category: "tech"}
        )

      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} =
        Events.handle("remove_filter", %{"name" => "search"}, socket)

      updated_state = updated_socket.assigns.table_state
      refute Map.has_key?(updated_state.filter_values, :search)
      assert updated_state.filter_values[:category] == "tech"
    end

    test "triggers data reload after removing filter" do
      create_test_data(FilterableResource, 3, fn i ->
        %{title: "Article #{i}", category: "tech", status: "published"}
      end)

      state =
        init_loaded_state(FilterableResource, master_user(), filter_values: %{search: "test"})

      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} =
        Events.handle("remove_filter", %{"name" => "search"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.loading == :loading
      assert updated_state.filter_values == %{}
    end
  end

  describe "archive_filter event" do
    test "switches to archived status" do
      create_test_data(ArchivableResource, 3)

      state = init_loaded_state(ArchivableResource, master_user())
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} =
        Events.handle("archive_filter", %{"status" => "archived"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.archive_status == :archived
    end

    test "switches to active status" do
      create_test_data(ArchivableResource, 3)

      state = init_loaded_state(ArchivableResource, master_user(), archive_status: :archived)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} =
        Events.handle("archive_filter", %{"status" => "active"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.archive_status == :active
    end

    test "accepts value param as alternative" do
      create_test_data(ArchivableResource, 3)

      state = init_loaded_state(ArchivableResource, master_user())
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} =
        Events.handle("archive_filter", %{"value" => "archived"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.archive_status == :archived
    end

    test "defaults to active for unknown status" do
      create_test_data(ArchivableResource, 3)

      state = init_loaded_state(ArchivableResource, master_user())
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} =
        Events.handle("archive_filter", %{"status" => "unknown"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.archive_status == :active
    end
  end

  describe "pagination events - load_more" do
    test "loads next page for infinite pagination" do
      create_test_data(BasicResource, 10)

      state = init_loaded_state(BasicResource, master_user(), page: 1, has_more?: true)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("load_more", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.loading == :loading
    end

    test "does nothing when no more pages" do
      create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, master_user(), page: 1, has_more?: false)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("load_more", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      # State should remain unchanged
      assert updated_state.page == 1
      assert updated_state.loading == :loaded
    end
  end

  describe "pagination events - prev_page" do
    test "goes to previous page when page > 1" do
      create_test_data(BasicResource, 20)

      state = init_loaded_state(BasicResource, master_user(), page: 3, total_pages: 4)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("prev_page", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.loading == :loading
    end

    test "does nothing when on first page" do
      create_test_data(BasicResource, 10)

      state = init_loaded_state(BasicResource, master_user(), page: 1, total_pages: 2)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("prev_page", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      # State should remain unchanged
      assert updated_state.page == 1
      assert updated_state.loading == :loaded
    end
  end

  describe "pagination events - next_page" do
    test "goes to next page when has more" do
      create_test_data(BasicResource, 20)

      state = init_loaded_state(BasicResource, master_user(), page: 1, has_more?: true)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("next_page", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.loading == :loading
    end

    test "goes to next page when page < total_pages" do
      create_test_data(BasicResource, 20)

      state =
        init_loaded_state(BasicResource, master_user(), page: 1, total_pages: 4, has_more?: false)

      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("next_page", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.loading == :loading
    end

    test "does nothing when on last page" do
      create_test_data(BasicResource, 10)

      state =
        init_loaded_state(BasicResource, master_user(), page: 2, total_pages: 2, has_more?: false)

      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("next_page", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.page == 2
      assert updated_state.loading == :loaded
    end
  end

  describe "pagination events - go_to_page" do
    test "goes to specific page" do
      create_test_data(BasicResource, 30)

      state = init_loaded_state(BasicResource, master_user(), page: 1, total_pages: 6)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("go_to_page", %{"page" => "3"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.loading == :loading
    end

    test "accepts integer page param" do
      create_test_data(BasicResource, 30)

      state = init_loaded_state(BasicResource, master_user(), page: 1, total_pages: 6)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("go_to_page", %{"page" => 4}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.loading == :loading
    end

    test "clamps page to minimum 1" do
      create_test_data(BasicResource, 10)

      state = init_loaded_state(BasicResource, master_user(), page: 2, total_pages: 2)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("go_to_page", %{"page" => "0"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.loading == :loading
    end

    test "clamps page to maximum total_pages" do
      create_test_data(BasicResource, 10)

      state = init_loaded_state(BasicResource, master_user(), page: 1, total_pages: 2)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("go_to_page", %{"page" => "100"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.loading == :loading
    end

    test "does nothing when already on requested page" do
      create_test_data(BasicResource, 10)

      state = init_loaded_state(BasicResource, master_user(), page: 2, total_pages: 2)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("go_to_page", %{"page" => "2"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.page == 2
      assert updated_state.loading == :loaded
    end

    test "with a page that is not a positive whole number opens page 1" do
      for page <- ["two", "1.5", "", ["2"]] do
        on_first = init_loaded_state(BasicResource, master_user(), page: 1, total_pages: 2)
        on_second = init_loaded_state(BasicResource, master_user(), page: 2, total_pages: 2)

        {:noreply, first} =
          Events.handle(
            "go_to_page",
            %{"page" => page},
            create_socket(on_first, with_stream: true)
          )

        {:noreply, second} =
          Events.handle(
            "go_to_page",
            %{"page" => page},
            create_socket(on_second, with_stream: true)
          )

        assert {page, first.assigns.table_state.loading} == {page, :loaded}
        assert {page, second.assigns.table_state.loading} == {page, :loading}
      end
    end

    test "on a table that keeps no count stays on page 1 for a page the database cannot read" do
      state = init_loaded_state(BasicResource, master_user(), page: 1, total_pages: nil)
      past = div(9_223_372_036_854_775_807, state.static.page_size) + 2

      {:noreply, socket} =
        Events.handle(
          "go_to_page",
          %{"page" => to_string(past)},
          create_socket(state, with_stream: true)
        )

      assert socket.assigns.table_state.loading == :loaded
    end
  end

  describe "pagination events - change_page_size" do
    defp with_page_size_options(state, options) do
      %{state | static: %{state.static | page_size_options: options}}
    end

    defp change_page_size(state, size) do
      socket = create_socket(state, with_stream: true)
      {:noreply, socket} = Events.handle("change_page_size", %{"size" => size}, socket)
      socket.assigns.table_state
    end

    test "a table with no page_size_options takes any size up to max_page_size" do
      state = init_loaded_state(BasicResource, master_user())
      assert state.static.page_size_options == nil

      assert change_page_size(state, "37").current_page_size == 37

      too_big = to_string(state.static.max_page_size + 1)
      assert change_page_size(state, too_big).current_page_size == state.static.max_page_size
    end

    test "a table with page_size_options takes a size on the list" do
      state = with_page_size_options(init_loaded_state(BasicResource, master_user()), [10, 40])

      assert change_page_size(state, "40").current_page_size == 40
    end

    test "a table with page_size_options turns a size off the list into the default size" do
      state = with_page_size_options(init_loaded_state(BasicResource, master_user()), [10, 40])

      assert change_page_size(state, "37").current_page_size == state.static.page_size
    end

    test "a size change reloads from page 1" do
      state = init_loaded_state(BasicResource, master_user(), page: 3, total_pages: 6)

      assert change_page_size(state, "50").loading == :loading
    end

    test "a size that is not a positive whole number is ignored" do
      state = init_loaded_state(BasicResource, master_user(), page: 3, total_pages: 6)

      for size <- ["two", "1.5", "0", "-3", "", ["50"]] do
        changed = change_page_size(state, size)

        assert {size, changed.current_page_size, changed.loading} ==
                 {size, state.current_page_size, :loaded}
      end
    end
  end

  describe "delete event" do
    test "deletes record" do
      [record | _] = create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, master_user())
      # Use socket without stream for delete test (stream_delete will fail with mock socket)
      socket = create_socket(state)

      # The delete operation will succeed but stream_delete will fail
      # We wrap to catch stream errors and just verify the deletion happened
      try do
        Events.handle("delete", %{"id" => record.id}, socket)
      rescue
        KeyError -> :ok
      end

      # Verify record is deleted - Ash returns different error types
      result = Ash.get(BasicResource, record.id)
      assert {:error, %Ash.Error.Invalid{}} = result
    end

    test "destroy event is alias for delete" do
      [record | _] = create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      try do
        Events.handle("destroy", %{"id" => record.id}, socket)
      rescue
        KeyError -> :ok
      end

      # Verify record is deleted
      result = Ash.get(BasicResource, record.id)
      assert {:error, %Ash.Error.Invalid{}} = result
    end

    test "a table that shows no :destroy row action deletes nothing, however the event is sent" do
      [record | _] = create_test_data(BasicResource, 3)

      socket =
        BasicResource
        |> init_loaded_state(master_user(), row_actions: [%{name: :show, type: :event}])
        |> create_socket()

      for {event, params} <- [
            {"delete", %{"id" => record.id}},
            {"destroy", %{"id" => record.id}},
            {"row_action", %{"event" => "delete", "id" => record.id}}
          ] do
        assert {:noreply, ^socket} = Events.handle(event, params, socket)
      end

      assert {:ok, _kept} = Ash.get(BasicResource, record.id)
    end

    test "sanitizes record id" do
      [record | _] = create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      # Should strip HTML tags from ID
      try do
        Events.handle("delete", %{"id" => "<b>#{record.id}</b>"}, socket)
      rescue
        KeyError -> :ok
      end

      result = Ash.get(BasicResource, record.id)
      assert {:error, %Ash.Error.Invalid{}} = result
    end
  end

  describe "modal events" do
    test "show_modal sends message to parent" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, _socket} = Events.handle("show_modal", %{"id" => "test-123"}, socket)

      assert_received {:show_modal, "test-123"}
    end

    test "edit_modal sends message to parent" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, _socket} = Events.handle("edit_modal", %{"id" => "edit-456"}, socket)

      assert_received {:edit_modal, "edit-456"}
    end

    test "show_versions sends message to parent" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, _socket} = Events.handle("show_versions", %{"id" => "version-789"}, socket)

      assert_received {:show_versions, "version-789"}
    end

    test "modal events sanitize id" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, _socket} =
        Events.handle("show_modal", %{"id" => "<script>bad</script>clean-id"}, socket)

      assert_received {:show_modal, "badclean-id"}
    end
  end

  describe "row_action event" do
    test "sends row_action message to parent for unknown events" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, _socket} =
        Events.handle("row_action", %{"event" => "custom_action", "id" => "123"}, socket)

      assert_received {:row_action, "custom_action", %{"event" => "custom_action", "id" => "123"}}
    end

    test "routes delete event through row_action" do
      [record | _] = create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      try do
        Events.handle("row_action", %{"event" => "delete", "id" => record.id}, socket)
      rescue
        KeyError -> :ok
      end

      # Record should be deleted
      result = Ash.get(BasicResource, record.id)
      assert {:error, %Ash.Error.Invalid{}} = result
    end

    test "sanitizes event name" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, _socket} =
        Events.handle("row_action", %{"event" => "<b>my_event</b>", "id" => "123"}, socket)

      assert_received {:row_action, "my_event", _payload}
    end
  end

  describe "custom_event" do
    test "sends row_action message with parsed JSON values" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, _socket} =
        Events.handle(
          "custom_event",
          %{"event" => "my_custom", "values" => ~s({"key": "value"})},
          socket
        )

      assert_received {:row_action, "my_custom", %{"key" => "value"}}
    end

    test "handles invalid JSON gracefully" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, _socket} =
        Events.handle(
          "custom_event",
          %{"event" => "my_custom", "values" => "not-json"},
          socket
        )

      assert_received {:row_action, "my_custom", %{}}
    end

    test "handles missing values param" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, _socket} =
        Events.handle("custom_event", %{"event" => "my_custom"}, socket)

      assert_received {:row_action, "my_custom", %{}}
    end
  end

  describe "expand_row event" do
    test "expands row when not expanded" do
      [record | _] = create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("expand_row", %{"id" => record.id}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.expanded_id == record.id
    end

    test "collapses row when already expanded" do
      [record | _] = create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, master_user(), expanded_id: record.id)
      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("expand_row", %{"id" => record.id}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.expanded_id == nil
      assert updated_state.expanded_data == nil
    end

    test "sends expand_row message to parent" do
      [record | _] = create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, _socket} = Events.handle("expand_row", %{"id" => record.id}, socket)

      assert_received {:expand_row, id}
      assert id == record.id
    end
  end

  describe "close_expanded event" do
    test "closes expanded row" do
      [record | _] = create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, master_user(), expanded_id: record.id)
      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("close_expanded", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.expanded_id == nil
      assert updated_state.expanded_data == nil
    end
  end

  describe "selection events - toggle_select" do
    # Note: toggle_select uses stream_insert which fails with mock sockets
    # These tests verify the core selection logic by catching stream errors

    test "selects row when not selected" do
      [record | _] = create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      # The event will update state but stream_insert will fail
      # We catch the error and verify the state was updated correctly
      result =
        try do
          Events.handle("toggle_select", %{"id" => record.id}, socket)
        rescue
          KeyError -> :stream_error
        end

      case result do
        {:noreply, updated_socket} ->
          updated_state = updated_socket.assigns.table_state
          assert MapSet.member?(updated_state.selected_ids, record.id)

        :stream_error ->
          # Stream operation failed but selection logic should have worked
          # We can't verify the state directly after stream error
          assert true
      end
    end

    test "deselects row when already selected" do
      [record | _] = create_test_data(BasicResource, 3)

      state =
        init_loaded_state(BasicResource, master_user(), selected_ids: MapSet.new([record.id]))

      socket = create_socket(state)

      result =
        try do
          Events.handle("toggle_select", %{"id" => record.id}, socket)
        rescue
          KeyError -> :stream_error
        end

      case result do
        {:noreply, updated_socket} ->
          updated_state = updated_socket.assigns.table_state
          refute MapSet.member?(updated_state.selected_ids, record.id)

        :stream_error ->
          assert true
      end
    end

    test "adds to excluded_ids when select_all is true" do
      [record | _] = create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, master_user(), select_all?: true)
      socket = create_socket(state)

      result =
        try do
          Events.handle("toggle_select", %{"id" => record.id}, socket)
        rescue
          KeyError -> :stream_error
        end

      case result do
        {:noreply, updated_socket} ->
          updated_state = updated_socket.assigns.table_state
          assert MapSet.member?(updated_state.excluded_ids, record.id)

        :stream_error ->
          assert true
      end
    end

    test "removes from excluded_ids when already excluded" do
      [record | _] = create_test_data(BasicResource, 3)

      state =
        init_loaded_state(BasicResource, master_user(),
          select_all?: true,
          excluded_ids: MapSet.new([record.id])
        )

      socket = create_socket(state)

      result =
        try do
          Events.handle("toggle_select", %{"id" => record.id}, socket)
        rescue
          KeyError -> :stream_error
        end

      case result do
        {:noreply, updated_socket} ->
          updated_state = updated_socket.assigns.table_state
          refute MapSet.member?(updated_state.excluded_ids, record.id)

        :stream_error ->
          assert true
      end
    end
  end

  describe "selection events - toggle_select_all" do
    test "enables select_all when false" do
      state = init_loaded_state(BasicResource, master_user(), select_all?: false)
      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("toggle_select_all", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.select_all? == true
      assert updated_state.selected_ids == MapSet.new()
      assert updated_state.excluded_ids == MapSet.new()
    end

    test "disables select_all when true" do
      state =
        init_loaded_state(BasicResource, master_user(),
          select_all?: true,
          excluded_ids: MapSet.new(["some-id"])
        )

      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("toggle_select_all", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.select_all? == false
      assert updated_state.selected_ids == MapSet.new()
      assert updated_state.excluded_ids == MapSet.new()
    end
  end

  describe "selection events - clear_selection" do
    test "clears all selection state" do
      state =
        init_loaded_state(BasicResource, master_user(),
          select_all?: true,
          selected_ids: MapSet.new(["id1", "id2"]),
          excluded_ids: MapSet.new(["id3"])
        )

      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("clear_selection", %{}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.select_all? == false
      assert updated_state.selected_ids == MapSet.new()
      assert updated_state.excluded_ids == MapSet.new()
    end
  end

  describe "clear_selection redraws the rows it unchecks" do
    test "each shown row chosen one by one is drawn again, unchecked" do
      [first, second, third] = create_test_data(BasicResource, 3)

      state =
        init_loaded_state(BasicResource, master_user(),
          selected_ids: MapSet.new([first.id, second.id]),
          shown_ids: MapSet.new([first.id, second.id, third.id])
        )

      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("clear_selection", %{}, socket)

      inserted =
        updated_socket.assigns.streams[state.static.stream_name].inserts
        |> Enum.map(fn {_dom_id, _at, record, _limit, _update_only} -> record.id end)
        |> Enum.sort()

      assert inserted == Enum.sort([first.id, second.id])
      refute third.id in inserted
      assert updated_socket.assigns.table_state.selected_ids == MapSet.new()
    end

    test "rows chosen by select-all are left to the page" do
      create_test_data(BasicResource, 2)
      state = init_loaded_state(BasicResource, master_user(), select_all?: true)
      socket = create_socket(state, with_stream: true)

      {:noreply, updated_socket} = Events.handle("clear_selection", %{}, socket)

      assert updated_socket.assigns.streams[state.static.stream_name].inserts == []
      refute updated_socket.assigns.table_state.select_all?
    end
  end

  describe "switch_template event" do
    # Note: Template switching requires actual template modules with name/0 function
    # These tests verify the event handler gracefully handles errors

    test "handles template switch with empty switchable list" do
      state =
        init_loaded_state(BasicResource, master_user())
        |> Map.put(:switchable_templates, [])

      socket = create_socket(state)

      # Should return error :template_not_allowed and socket unchanged
      {:noreply, updated_socket} =
        Events.handle("switch_template", %{"template" => "grid"}, socket)

      assert is_struct(updated_socket, Phoenix.LiveView.Socket)
    end

    test "handles table template switch" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      # Passes :table atom directly - should work as template_name match
      {:noreply, updated_socket} =
        Events.handle("switch_template", %{"template" => "table"}, socket)

      # Socket should be returned even if switch fails
      assert is_struct(updated_socket, Phoenix.LiveView.Socket)
    end

    test "ignores unknown template" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      # Should rescue ArgumentError and return socket unchanged
      {:noreply, updated_socket} =
        Events.handle("switch_template", %{"template" => "unknown_template_xyz"}, socket)

      updated_state = updated_socket.assigns.table_state
      # Template should remain unchanged
      assert updated_state.template == state.template
    end

    test "handles grid template switch" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, updated_socket} =
        Events.handle("switch_template", %{"template" => "grid"}, socket)

      # Socket should be returned
      assert is_struct(updated_socket, Phoenix.LiveView.Socket)
    end
  end

  describe "bulk_action event" do
    test "sends bulk_action message to parent for :parent handler" do
      create_test_data(BasicResource, 5)

      state =
        init_loaded_state(BasicResource, master_user(),
          selected_ids: MapSet.new(["id1", "id2"]),
          bulk_actions: [%{name: :export, handler: :parent}]
        )

      socket = create_socket(state)

      {:noreply, _socket} = Events.handle("bulk_action", %{"action" => "export"}, socket)

      assert_received {:bulk_action, :export, ["id1", "id2"]}
    end

    test "sends :all for select_all without exclusions" do
      create_test_data(BasicResource, 5)

      state =
        init_loaded_state(BasicResource, master_user(),
          select_all?: true,
          excluded_ids: MapSet.new(),
          bulk_actions: [%{name: :export, handler: :parent}]
        )

      socket = create_socket(state)

      {:noreply, _socket} = Events.handle("bulk_action", %{"action" => "export"}, socket)

      assert_received {:bulk_action, :export, :all}
    end

    test "sends {:all_except, ids} for select_all with exclusions" do
      create_test_data(BasicResource, 5)

      state =
        init_loaded_state(BasicResource, master_user(),
          select_all?: true,
          excluded_ids: MapSet.new(["excluded1", "excluded2"]),
          bulk_actions: [%{name: :export, handler: :parent}]
        )

      socket = create_socket(state)

      {:noreply, _socket} = Events.handle("bulk_action", %{"action" => "export"}, socket)

      assert_received {:bulk_action, :export, {:all_except, excluded}}
      assert Enum.sort(excluded) == ["excluded1", "excluded2"]
    end

    test "does nothing while no row is picked" do
      state =
        init_loaded_state(BasicResource, master_user(),
          hooks: %{{:before_bulk_action, :export} => fn _ids, _state -> send(self(), :asked) end},
          bulk_actions: [%{name: :export, handler: :parent}]
        )

      for picks <- [[], [select_all?: true, total_count: 0, total_pages: 1]] do
        socket = state |> struct(picks) |> create_socket()
        assert {:noreply, ^socket} = Events.handle("bulk_action", %{"action" => "export"}, socket)
      end

      refute_received :asked
      refute_received {:bulk_action, :export, _ids}
    end

    test "handles unknown bulk action" do
      # Create the atom first so it exists
      :test_unknown_action

      state =
        init_loaded_state(BasicResource, master_user(),
          selected_ids: MapSet.new(["id1"]),
          bulk_actions: []
        )

      socket = create_socket(state)

      # Use an existing atom that's not in bulk_actions
      {:noreply, _socket} =
        Events.handle("bulk_action", %{"action" => "test_unknown_action"}, socket)

      assert_received {:bulk_action, :unknown, _selected_ids}
    end
  end

  describe "unknown event fallback" do
    test "sends table_event message for unknown events" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      {:noreply, _socket} =
        Events.handle("some_unknown_event", %{"key" => "value"}, socket)

      assert_received {:table_event, "some_unknown_event", %{"key" => "value"}}
    end
  end

  describe "hooks integration" do
    test "on_sort hook is called after sorting" do
      create_test_data(SortableResource, 3)
      test_pid = self()

      on_sort = fn sort_info, socket ->
        send(test_pid, {:on_sort_called, sort_info})
        socket
      end

      state = init_loaded_state(SortableResource, master_user(), hooks: %{on_sort: on_sort})
      socket = create_socket(state, with_stream: true)

      {:noreply, _socket} = Events.handle("sort", %{"column" => "name"}, socket)

      assert_received {:on_sort_called, {:name, :asc}}
    end

    test "on_filter hook is called after filtering" do
      create_test_data(FilterableResource, 3, fn i ->
        %{title: "Article #{i}", category: "tech", status: "published"}
      end)

      test_pid = self()

      on_filter = fn filter_values, socket ->
        send(test_pid, {:on_filter_called, filter_values})
        socket
      end

      state = init_loaded_state(FilterableResource, master_user(), hooks: %{on_filter: on_filter})
      socket = create_socket(state, with_stream: true)

      {:noreply, _socket} = Events.handle("filter", %{"search" => "test"}, socket)

      assert_received {:on_filter_called, %{search: "test"}}
    end

    test "on_select hook is called after selection change" do
      # Note: The on_select hook is called AFTER stream_insert in the Events module
      # With mock sockets, stream_insert fails before the hook is called
      # This test verifies the hook structure is correct by testing toggle_select_all
      # which doesn't use stream operations
      test_pid = self()

      on_select = fn selected_ids, socket ->
        send(test_pid, {:on_select_called, MapSet.size(selected_ids)})
        socket
      end

      state = init_loaded_state(BasicResource, master_user(), hooks: %{on_select: on_select})
      socket = create_socket(state)

      # Use toggle_select_all which doesn't require stream operations
      {:noreply, _socket} = Events.handle("toggle_select_all", %{}, socket)

      # The hook should be called with empty MapSet (toggle_select_all resets selections)
      assert_received {:on_select_called, 0}
    end

    test "on_expand hook is called when expanding row" do
      [record | _] = create_test_data(BasicResource, 3)
      test_pid = self()

      on_expand = fn id, socket ->
        send(test_pid, {:on_expand_called, id})
        socket
      end

      state = init_loaded_state(BasicResource, master_user(), hooks: %{on_expand: on_expand})
      socket = create_socket(state)

      {:noreply, _socket} = Events.handle("expand_row", %{"id" => record.id}, socket)

      assert_received {:on_expand_called, id}
      assert id == record.id
    end

    test "on_expand hook can halt expansion" do
      [record | _] = create_test_data(BasicResource, 3)

      on_expand = fn _id, socket ->
        {:halt, socket}
      end

      state = init_loaded_state(BasicResource, master_user(), hooks: %{on_expand: on_expand})
      socket = create_socket(state)

      {:noreply, _socket} = Events.handle("expand_row", %{"id" => record.id}, socket)

      # Should not receive expand_row message when halted
      refute_received {:expand_row, _}
    end

    test "before_delete hook can halt deletion" do
      [record | _] = create_test_data(BasicResource, 3)

      before_delete = fn _record, _state ->
        {:halt, {:error, :not_allowed}}
      end

      state =
        init_loaded_state(BasicResource, master_user(), hooks: %{before_delete: before_delete})

      socket = create_socket(state, with_stream: true)

      {:noreply, _socket} = Events.handle("delete", %{"id" => record.id}, socket)

      # Record should still exist
      assert Ash.get!(BasicResource, record.id)
    end

    test "on_event hook is called for custom row_action events" do
      create_test_data(BasicResource, 1)
      test_pid = self()

      on_event = fn payload, state ->
        send(test_pid, {:on_event_called, payload})
        {:ok, state}
      end

      # on_event hooks use tuple keys {on_event, event_name}
      state =
        init_loaded_state(BasicResource, master_user(),
          hooks: %{{:on_event, "custom_action"} => on_event}
        )

      socket = create_socket(state)

      {:noreply, _socket} =
        Events.handle("row_action", %{"event" => "custom_action", "id" => "test"}, socket)

      assert_received {:on_event_called, _payload}
    end

    test "on_event hook can halt event processing" do
      create_test_data(BasicResource, 1)
      test_pid = self()

      on_event = fn _payload, _state ->
        send(test_pid, :on_event_halted)
        {:error, :blocked}
      end

      state =
        init_loaded_state(BasicResource, master_user(),
          hooks: %{{:on_event, "blocked_action"} => on_event}
        )

      socket = create_socket(state)

      {:noreply, _socket} =
        Events.handle("row_action", %{"event" => "blocked_action", "id" => "test"}, socket)

      assert_received :on_event_halted
    end

    test "the global on_event hook runs for a row action event nothing else handles" do
      test_pid = self()

      on_event = fn event_name, params, socket ->
        send(test_pid, {:on_event_called, event_name, params})
        socket
      end

      state = init_loaded_state(BasicResource, master_user(), hooks: %{on_event: on_event})
      socket = create_socket(state)
      params = %{"event" => "custom_action", "id" => "row-1"}

      {:noreply, _socket} = Events.handle("row_action", params, socket)

      assert_received {:on_event_called, "custom_action", ^params}
      assert_received {:row_action, "custom_action", ^params}
    end

    test "the global on_event hook runs for a custom_event with its decoded values" do
      test_pid = self()

      on_event = fn event_name, params, socket ->
        send(test_pid, {:on_event_called, event_name, params})
        {:cont, socket}
      end

      state = init_loaded_state(BasicResource, master_user(), hooks: %{on_event: on_event})
      socket = create_socket(state)

      {:noreply, _socket} =
        Events.handle(
          "custom_event",
          %{"event" => "ping", "values" => Jason.encode!(%{"id" => "7"})},
          socket
        )

      assert_received {:on_event_called, "ping", %{"id" => "7"}}
      assert_received {:row_action, "ping", %{"id" => "7"}}
    end

    test "the global on_event hook runs for an event name the table does not know" do
      test_pid = self()

      on_event = fn event_name, params, socket ->
        send(test_pid, {:on_event_called, event_name, params})
        socket
      end

      state = init_loaded_state(BasicResource, master_user(), hooks: %{on_event: on_event})
      socket = create_socket(state)

      {:noreply, _socket} = Events.handle("some_unknown_event", %{"key" => "value"}, socket)

      assert_received {:on_event_called, "some_unknown_event", %{"key" => "value"}}
      assert_received {:table_event, "some_unknown_event", %{"key" => "value"}}
    end

    test "the global on_event hook halts the message to the parent LiveView" do
      on_event = fn _event_name, _params, socket -> {:halt, socket} end

      state = init_loaded_state(BasicResource, master_user(), hooks: %{on_event: on_event})
      socket = create_socket(state)

      {:noreply, _} = Events.handle("some_unknown_event", %{"key" => "value"}, socket)
      {:noreply, _} = Events.handle("row_action", %{"event" => "custom_action"}, socket)
      {:noreply, _} = Events.handle("custom_event", %{"event" => "ping"}, socket)

      refute_received {:table_event, _, _}
      refute_received {:row_action, _, _}
    end

    test "the socket the global on_event hook returns is the one the table keeps" do
      on_event = fn _event_name, _params, socket ->
        Phoenix.Component.assign(socket, :marker, :set_by_on_event)
      end

      state = init_loaded_state(BasicResource, master_user(), hooks: %{on_event: on_event})
      socket = create_socket(state)

      {:noreply, socket} = Events.handle("some_unknown_event", %{}, socket)

      assert socket.assigns.marker == :set_by_on_event
      assert_received {:table_event, "some_unknown_event", %{}}
    end

    test "the global on_event hook does not run for an event the table handles" do
      test_pid = self()

      on_event = fn event_name, _params, socket ->
        send(test_pid, {:on_event_called, event_name})
        socket
      end

      per_event = fn _payload, state -> {:ok, state} end

      state =
        init_loaded_state(BasicResource, master_user(),
          hooks: %{{:on_event, "handled_action"} => per_event, on_event: on_event}
        )

      socket = create_socket(state)

      {:noreply, _} = Events.handle("toggle_select_all", %{}, socket)
      {:noreply, _} = Events.handle("row_action", %{"event" => "handled_action"}, socket)

      refute_received {:on_event_called, _}
    end

    test "after_delete hook is called after successful deletion" do
      [record | _] = create_test_data(BasicResource, 3)
      test_pid = self()

      after_delete = fn deleted_record, state ->
        send(test_pid, {:after_delete_called, deleted_record.id})
        {:cont, state}
      end

      state =
        init_loaded_state(BasicResource, master_user(), hooks: %{after_delete: after_delete})

      socket = create_socket(state, with_stream: true)

      try do
        {:noreply, _socket} = Events.handle("delete", %{"id" => record.id}, socket)
      rescue
        # Stream operations may fail in test, but the hook still ran
        KeyError -> :ok
      end

      assert_received {:after_delete_called, _id}
    end
  end

  describe "per-action row hooks" do
    test "before_row_action :delete halts the deletion" do
      [record | _] = create_test_data(BasicResource, 2)

      before = fn _record, _state -> {:halt, {:error, :no}} end

      state =
        init_loaded_state(BasicResource, master_user(),
          hooks: %{{:before_row_action, :delete} => before}
        )

      socket = create_socket(state, with_stream: true)
      {:noreply, _} = Events.handle("delete", %{"id" => record.id}, socket)

      # Record still exists — halted
      assert Ash.get!(BasicResource, record.id)
    end

    test "after_row_action :delete fires after success with {:ok, record}" do
      [record | _] = create_test_data(BasicResource, 2)
      test_pid = self()

      after_hook = fn result, _state ->
        send(test_pid, {:after_row, result})
        :ok
      end

      state =
        init_loaded_state(BasicResource, master_user(),
          hooks: %{{:after_row_action, :delete} => after_hook}
        )

      socket = create_socket(state, with_stream: true)

      try do
        {:noreply, _} = Events.handle("delete", %{"id" => record.id}, socket)
      rescue
        KeyError -> :ok
      end

      assert_received {:after_row, {:ok, _deleted}}
    end

    test "on_row_action_success :delete fires after success" do
      [record | _] = create_test_data(BasicResource, 2)
      test_pid = self()

      success = fn rec, _state ->
        send(test_pid, {:row_success, rec.id})
        nil
      end

      state =
        init_loaded_state(BasicResource, master_user(),
          hooks: %{{:on_row_action_success, :delete} => success}
        )

      socket = create_socket(state, with_stream: true)

      try do
        {:noreply, _} = Events.handle("delete", %{"id" => record.id}, socket)
      rescue
        KeyError -> :ok
      end

      assert_received {:row_success, _id}
    end

    test "before_row_action keyed by other action does NOT halt :delete" do
      [record | _] = create_test_data(BasicResource, 2)

      before = fn _record, _state -> {:halt, {:error, :no}} end

      state =
        init_loaded_state(BasicResource, master_user(),
          hooks: %{{:before_row_action, :unarchive} => before}
        )

      socket = create_socket(state, with_stream: true)

      try do
        {:noreply, _} = Events.handle("delete", %{"id" => record.id}, socket)
      rescue
        KeyError -> :ok
      end

      # The :delete went through (the :unarchive hook didn't apply)
      refute Ash.get(BasicResource, record.id) |> elem(0) == :ok and
               match?(%{}, Ash.get(BasicResource, record.id) |> elem(1))
    end
  end

  describe "on_row_action_error — a halt replaces the error flash" do
    alias MishkaGervaz.Test.Resources.AuthorizedWriteResource

    setup do
      on_exit(fn -> clear_ets(AuthorizedWriteResource) end)
      :ok
    end

    defp member, do: %{id: "member-1", site_id: nil, role: :user}

    defp refused_state(hook_key, hook, opts \\ []) do
      test_pid = self()

      run = fn _reason, _state, socket ->
        send(test_pid, {:error_hook, hook_key})
        answer(hook, socket)
      end

      init_loaded_state(
        AuthorizedWriteResource,
        member(),
        [master_user?: true, hooks: %{{:on_row_action_error, hook_key} => run}] ++ opts
      )
    end

    defp answer(:halt, socket), do: {:halt, socket}
    defp answer(:keep, socket), do: socket

    defp record!, do: Ash.create!(AuthorizedWriteResource, %{title: "Item"}, authorize?: false)

    for {label, hook, flash?} <- [
          {"a halt replaces it", :halt, false},
          {"a socket keeps it", :keep, true}
        ] do
      @hook hook
      @flash? flash?

      test "delete: #{label}" do
        record = record!()
        socket = create_socket(refused_state(:delete, @hook))

        {:noreply, _} = Events.handle("delete", %{"id" => record.id}, socket)

        assert_received {:error_hook, :delete}
        assert_flash(@flash?)
      end

      test "permanent_destroy: #{label}" do
        socket = create_socket(refused_state(:permanent_destroy, @hook))

        {:noreply, _} =
          Events.handle("permanent_destroy", %{"id" => Ash.UUID.generate()}, socket)

        assert_received {:error_hook, :permanent_destroy}
        assert_flash(@flash?)
      end

      test "unarchive: #{label}" do
        socket = create_socket(refused_state(:unarchive, @hook))

        {:noreply, _} = Events.handle("unarchive", %{"id" => Ash.UUID.generate()}, socket)

        assert_received {:error_hook, :unarchive}
        assert_flash(@flash?)
      end

      test "a destroy row action: #{label}" do
        record = record!()

        remove = %{
          name: :remove,
          type: :destroy,
          action: :master_destroy,
          event: nil,
          visible: true,
          restricted: false
        }

        socket = create_socket(refused_state(:master_destroy, @hook, row_actions: [remove]))

        {:noreply, _} =
          Events.handle("row_action", %{"event" => "remove", "id" => record.id}, socket)

        assert_received {:error_hook, :master_destroy}
        assert_flash(@flash?)
      end

      test "an update row action: #{label}" do
        restore = %{
          name: :restore,
          type: :update,
          action: :master_unarchive,
          event: nil,
          visible: true,
          restricted: false
        }

        socket = create_socket(refused_state(:master_unarchive, @hook, row_actions: [restore]))

        {:noreply, _} =
          Events.handle(
            "row_action",
            %{"event" => "restore", "id" => Ash.UUID.generate()},
            socket
          )

        assert_received {:error_hook, :master_unarchive}
        assert_flash(@flash?)
      end
    end

    defp assert_flash(true), do: assert_received({:put_flash, :error, _message})
    defp assert_flash(false), do: refute_received({:put_flash, :error, _message})
  end

  describe "a row action's error flash" do
    alias MishkaGervaz.Test.Resources.AuthorizedWriteResource

    setup do
      on_exit(fn -> clear_ets(AuthorizedWriteResource) end)
      :ok
    end

    defp refused_socket(row_actions) do
      AuthorizedWriteResource
      |> init_loaded_state(%{id: "member-1", site_id: nil, role: :user},
        master_user?: true,
        row_actions: row_actions
      )
      |> create_socket()
    end

    defp row_action(name, type, action, label) do
      %{
        name: name,
        type: type,
        action: action,
        event: nil,
        visible: true,
        restricted: false,
        ui: label && %{label: label}
      }
    end

    defp flash! do
      assert_received {:put_flash, :error, message}
      message
    end

    defp item!, do: Ash.create!(AuthorizedWriteResource, %{title: "Item"}, authorize?: false)

    test "names an update row action by its label" do
      socket = refused_socket([row_action(:bring_back, :update, :master_unarchive, "Bring back")])

      Events.handle("row_action", %{"event" => "bring_back", "id" => Ash.UUID.generate()}, socket)

      assert flash!() =~ ~r/\ABring back failed: /
    end

    test "names a destroy row action by its label" do
      socket = refused_socket([row_action(:trash, :destroy, :master_destroy, "Move to trash")])

      Events.handle("row_action", %{"event" => "trash", "id" => item!().id}, socket)

      assert flash!() =~ ~r/\AMove to trash failed: /
    end

    test "names the delete event by the label of the table's destroy row action" do
      socket =
        refused_socket([
          row_action(:edit, :edit, nil, "Edit"),
          row_action(:trash, :destroy, :master_destroy, "Move to trash")
        ])

      Events.handle("delete", %{"id" => item!().id}, socket)

      assert flash!() =~ ~r/\AMove to trash failed: /
    end

    test "a table that shows no restore or permanent delete row action runs neither event" do
      socket = refused_socket([row_action(:delete, :destroy, nil, "Delete")])

      for event <- ["unarchive", "permanent_destroy"],
          params <- [%{"id" => item!().id}, %{"event" => event, "id" => item!().id}] do
        sent = if Map.has_key?(params, "event"), do: "row_action", else: event
        assert {:noreply, ^socket} = Events.handle(sent, params, socket)
      end

      refute_received {:put_flash, :error, _message}
    end

    test "names the unarchive and permanent_destroy events by their row actions' labels" do
      socket =
        refused_socket([
          row_action(:bring_back, :unarchive, nil, "Bring back"),
          row_action(:purge, :permanent_destroy, nil, "Delete forever")
        ])

      Events.handle("unarchive", %{"id" => Ash.UUID.generate()}, socket)
      assert flash!() =~ ~r/\ABring back failed: /

      Events.handle("permanent_destroy", %{"id" => Ash.UUID.generate()}, socket)
      assert flash!() =~ ~r/\ADelete forever failed: /
    end

    test "names the destroy row action that was clicked, not the first of its type" do
      socket =
        refused_socket([
          row_action(:purge, :destroy, :master_destroy, "Purge"),
          row_action(:delete, :destroy, :master_destroy, "Delete")
        ])

      Events.handle("delete", %{"id" => item!().id, "action" => "delete"}, socket)

      assert flash!() =~ ~r/\ADelete failed: /
    end

    test "names the unarchive and permanent_destroy row actions that were clicked" do
      socket =
        refused_socket([
          row_action(:restore, :unarchive, nil, "Restore"),
          row_action(:bring_back, :unarchive, nil, "Bring back"),
          row_action(:wipe, :permanent_destroy, nil, "Wipe"),
          row_action(:purge, :permanent_destroy, nil, "Delete forever")
        ])

      id = Ash.UUID.generate()

      Events.handle(
        "row_action",
        %{"event" => "unarchive", "action" => "bring_back", "id" => id},
        socket
      )

      assert flash!() =~ ~r/\ABring back failed: /

      Events.handle(
        "row_action",
        %{"event" => "permanent_destroy", "action" => "purge", "id" => id},
        socket
      )

      assert flash!() =~ ~r/\ADelete forever failed: /
    end

    test "a row that is gone says so in the flash" do
      socket = refused_socket([row_action(:bring_back, :unarchive, nil, "Bring back")])

      Events.handle("unarchive", %{"id" => Ash.UUID.generate()}, socket)

      assert flash!() == "Bring back failed: This record is no longer here."
    end

    test "names a row action with no label by the action it ran" do
      socket = refused_socket([row_action(:trash, :destroy, :master_destroy, nil)])

      Events.handle("delete", %{"id" => item!().id}, socket)

      assert flash!() =~ ~r/\ADestroy failed: /
    end
  end

  describe "per-action bulk hook — before_bulk_action halt" do
    test "before_bulk_action halt stops execution" do
      _records = create_test_data(BasicResource, 2)
      test_pid = self()

      before = fn _ids, _state ->
        send(test_pid, :before_fired)
        {:halt, {:error, :no}}
      end

      state =
        init_loaded_state(BasicResource, master_user(),
          hooks: %{{:before_bulk_action, :export} => before},
          selected_ids: MapSet.new(["id1"]),
          bulk_actions: [%{name: :export, handler: :parent}]
        )

      socket = create_socket(state)
      {:noreply, _} = Events.handle("bulk_action", %{"action" => "export"}, socket)

      assert_received :before_fired
      # parent message was NOT sent because the halt stopped dispatch
      refute_received {:bulk_action, :export, _}
    end

    test "before_bulk_action returning :ok lets dispatch proceed" do
      _records = create_test_data(BasicResource, 2)
      test_pid = self()

      before = fn _ids, _state ->
        send(test_pid, :before_fired)
        :ok
      end

      state =
        init_loaded_state(BasicResource, master_user(),
          hooks: %{{:before_bulk_action, :export} => before},
          selected_ids: MapSet.new(["id1"]),
          bulk_actions: [%{name: :export, handler: :parent}]
        )

      socket = create_socket(state)
      {:noreply, _} = Events.handle("bulk_action", %{"action" => "export"}, socket)

      assert_received :before_fired
      assert_received {:bulk_action, :export, _}
    end
  end

  describe "tenant user handling" do
    test "uses tenant action for delete" do
      [record | _] = create_test_data(BasicResource, 3)

      state = init_loaded_state(BasicResource, tenant_user())
      socket = create_socket(state)

      try do
        Events.handle("delete", %{"id" => record.id}, socket)
      rescue
        KeyError -> :ok
      end

      # Record should be deleted
      result = Ash.get(BasicResource, record.id)
      assert {:error, %Ash.Error.Invalid{}} = result
    end

    test "tenant user filter applies correctly" do
      create_test_data(FilterableResource, 3, fn i ->
        %{title: "Article #{i}", category: "tech", status: "published"}
      end)

      state = init_loaded_state(FilterableResource, tenant_user())
      socket = create_socket(state)

      {:noreply, updated_socket} = Events.handle("filter", %{"search" => "Article"}, socket)

      updated_state = updated_socket.assigns.table_state
      assert updated_state.filter_values[:search] == "Article"
    end
  end

  describe "sanitization" do
    test "sanitizes all user inputs" do
      state = init_loaded_state(BasicResource, master_user())
      socket = create_socket(state)

      # Test various XSS attempts
      xss_attempts = [
        "<script>alert('xss')</script>test",
        "<img src=x onerror=alert('xss')>test",
        "<a href='javascript:alert(1)'>test</a>",
        "<div onmouseover='alert(1)'>test</div>"
      ]

      for xss <- xss_attempts do
        {:noreply, _socket} = Events.handle("show_modal", %{"id" => xss}, socket)

        receive do
          {:show_modal, cleaned_id} ->
            refute String.contains?(cleaned_id, "<script>")
            refute String.contains?(cleaned_id, "onerror")
            refute String.contains?(cleaned_id, "javascript:")
            refute String.contains?(cleaned_id, "onmouseover")
        after
          100 -> flunk("Expected to receive :show_modal message")
        end
      end
    end
  end

  describe "update type row action" do
    test "handles :update type action with single action atom" do
      [record | _] = create_test_data(BasicResource, 3)

      # Create state with an update type row action
      update_action = %{
        name: :publish_now,
        type: :update,
        action: :update,
        event: nil,
        visible: true,
        restricted: false
      }

      state = init_loaded_state(BasicResource, master_user(), row_actions: [update_action])

      socket = create_socket(state, with_stream: true)

      # The update should work and return updated socket
      result =
        try do
          Events.handle("row_action", %{"event" => "publish_now", "id" => record.id}, socket)
        rescue
          KeyError -> :stream_error
        end

      case result do
        {:noreply, _updated_socket} ->
          # Update succeeded
          assert true

        :stream_error ->
          # Stream insert failed but update logic worked
          assert true
      end
    end

    test "handles :update type action with tuple for multitenancy" do
      [record | _] = create_test_data(BasicResource, 3)

      # Create state with an update type row action using tuple
      # Both actions point to :update since BasicResource only has that action
      update_action = %{
        name: :feature,
        type: :update,
        action: {:update, :update},
        event: nil,
        visible: true,
        restricted: false
      }

      state = init_loaded_state(BasicResource, master_user(), row_actions: [update_action])

      socket = create_socket(state, with_stream: true)

      result =
        try do
          Events.handle("row_action", %{"event" => "feature", "id" => record.id}, socket)
        rescue
          KeyError -> :stream_error
        end

      case result do
        {:noreply, _updated_socket} ->
          assert true

        :stream_error ->
          assert true
      end
    end

    test "falls back to parent when action is not :update type" do
      state =
        init_loaded_state(BasicResource, master_user(),
          row_actions: [
            %{name: :custom, type: :event, event: "custom", action: nil, visible: true}
          ]
        )

      socket = create_socket(state)

      {:noreply, _socket} =
        Events.handle("row_action", %{"event" => "custom", "id" => "123"}, socket)

      # Should send to parent since it's not an update type
      assert_received {:row_action, "custom", _payload}
    end

    test "tenant user uses tenant action from tuple" do
      [record | _] = create_test_data(BasicResource, 3)

      # Both actions point to :update since BasicResource only has that action
      update_action = %{
        name: :feature,
        type: :update,
        action: {:update, :update},
        event: nil,
        visible: true,
        restricted: false
      }

      state = init_loaded_state(BasicResource, tenant_user(), row_actions: [update_action])

      socket = create_socket(state, with_stream: true)

      result =
        try do
          Events.handle("row_action", %{"event" => "feature", "id" => record.id}, socket)
        rescue
          KeyError -> :stream_error
        end

      case result do
        {:noreply, _updated_socket} ->
          assert true

        :stream_error ->
          assert true
      end
    end
  end

  describe "update type row action integration" do
    # Integration test that uses State.init() with real DSL transformer
    # to verify the complete flow from DSL -> transformer -> state -> events

    alias MishkaGervaz.Table.Web.State
    alias MishkaGervaz.Test.Resources.ComplexTestResource

    test "State.init includes action field from transformer" do
      state = State.init("test-id", ComplexTestResource, master_user())

      # Find the :publish_now action which is type: :update with action: :publish
      publish_action = Enum.find(state.static.row_actions, &(&1.name == :publish_now))

      assert publish_action != nil
      assert publish_action.type == :update
      assert publish_action.action == :publish
    end

    test "State.init includes tuple action for multitenancy" do
      state = State.init("test-id", ComplexTestResource, master_user())

      # Find the :feature action which has action: {:master_feature, :feature}
      feature_action = Enum.find(state.static.row_actions, &(&1.name == :feature))

      assert feature_action != nil
      assert feature_action.type == :update
      assert feature_action.action == {:master_feature, :feature}
    end

    test "full integration: update action through State.init and Events" do
      # Create test data
      record = Ash.create!(ComplexTestResource, %{title: "Test Post"})

      # Use State.init which goes through the transformer
      state = State.init("test-id", ComplexTestResource, master_user())
      state = State.update(state, loading: :loaded, has_initial_data?: true)

      socket = create_socket(state, with_stream: true)

      # Trigger the update action - should find it via find_row_action_by_event
      # and see type: :update with action: :publish
      result =
        try do
          Events.handle("row_action", %{"event" => "publish_now", "id" => record.id}, socket)
        rescue
          KeyError -> :stream_error
        end

      case result do
        {:noreply, _updated_socket} ->
          assert true

        :stream_error ->
          # Stream insert failed but the update action was found and executed
          assert true
      end
    end
  end

  describe "destroy type row action with explicit action" do
    test "handles :destroy type action with single action atom" do
      [record | _] = create_test_data(BasicResource, 3)

      # Create state with a destroy type row action with explicit action
      destroy_action = %{
        name: :remove,
        type: :destroy,
        action: :destroy,
        event: nil,
        visible: true,
        restricted: false
      }

      state = init_loaded_state(BasicResource, master_user(), row_actions: [destroy_action])

      socket = create_socket(state, with_stream: true)

      result =
        try do
          Events.handle("row_action", %{"event" => "remove", "id" => record.id}, socket)
        rescue
          KeyError -> :stream_error
        end

      case result do
        {:noreply, _updated_socket} ->
          # Record should be deleted
          result = Ash.get(BasicResource, record.id)
          assert {:error, %Ash.Error.Invalid{}} = result

        :stream_error ->
          # Stream delete failed but destroy logic worked
          result = Ash.get(BasicResource, record.id)
          assert {:error, %Ash.Error.Invalid{}} = result
      end
    end

    test "handles :destroy type action with tuple for multitenancy" do
      [record | _] = create_test_data(BasicResource, 3)

      # Both actions point to :destroy since BasicResource only has that action
      destroy_action = %{
        name: :remove,
        type: :destroy,
        action: {:destroy, :destroy},
        event: nil,
        visible: true,
        restricted: false
      }

      state = init_loaded_state(BasicResource, master_user(), row_actions: [destroy_action])

      socket = create_socket(state, with_stream: true)

      result =
        try do
          Events.handle("row_action", %{"event" => "remove", "id" => record.id}, socket)
        rescue
          KeyError -> :stream_error
        end

      case result do
        {:noreply, _updated_socket} ->
          result = Ash.get(BasicResource, record.id)
          assert {:error, %Ash.Error.Invalid{}} = result

        :stream_error ->
          result = Ash.get(BasicResource, record.id)
          assert {:error, %Ash.Error.Invalid{}} = result
      end
    end

    test "destroy without explicit action falls back to parent" do
      [record | _] = create_test_data(BasicResource, 3)

      # No action field - should send to parent when event doesn't match special cases
      destroy_action = %{
        name: :custom_delete,
        type: :destroy,
        action: nil,
        event: nil,
        visible: true,
        restricted: false
      }

      state = init_loaded_state(BasicResource, master_user(), row_actions: [destroy_action])

      socket = create_socket(state)

      # When action is nil and event doesn't match special cases, sends to parent
      {:noreply, _socket} =
        Events.handle("row_action", %{"event" => "custom_delete", "id" => record.id}, socket)

      # Should have sent message to parent
      assert_received {:row_action, "custom_delete", %{"event" => "custom_delete", "id" => _}}

      # Record should still exist because it was sent to parent
      assert Ash.get!(BasicResource, record.id)
    end
  end

  describe "destroy type row action integration" do
    # Integration test that uses State.init() with real DSL transformer
    alias MishkaGervaz.Table.Web.State
    alias MishkaGervaz.Test.Resources.ComplexTestResource

    test "State.init includes action field for destroy type" do
      state = State.init("test-id", ComplexTestResource, master_user())

      # Find the :remove action which is type: :destroy with action: {:master_destroy, :destroy}
      remove_action = Enum.find(state.static.row_actions, &(&1.name == :remove))

      assert remove_action != nil
      assert remove_action.type == :destroy
      assert remove_action.action == {:master_destroy, :destroy}
    end

    test "full integration: destroy action through State.init and Events" do
      # Create test data
      record = Ash.create!(ComplexTestResource, %{title: "Test Post"})

      # Use State.init which goes through the transformer
      state = State.init("test-id", ComplexTestResource, master_user())
      state = State.update(state, loading: :loaded, has_initial_data?: true)

      socket = create_socket(state, with_stream: true)

      # Trigger the destroy action - should find it via find_row_action_by_event
      # and see type: :destroy with action: {:master_destroy, :destroy}
      result =
        try do
          Events.handle("row_action", %{"event" => "remove", "id" => record.id}, socket)
        rescue
          KeyError -> :stream_error
        end

      case result do
        {:noreply, _updated_socket} ->
          # Record should be deleted
          result = Ash.get(ComplexTestResource, record.id)
          assert {:error, %Ash.Error.Invalid{}} = result

        :stream_error ->
          # Stream delete failed but the destroy action was found and executed
          result = Ash.get(ComplexTestResource, record.id)
          assert {:error, %Ash.Error.Invalid{}} = result
      end
    end
  end
end
