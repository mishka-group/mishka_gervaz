defmodule MishkaGervaz.Table.Web.FirstPageTotalTest do
  @moduledoc """
  The total of a table that keeps a count, from the read of its first page.

  A first page with no rows after it holds the whole list, so its total is the number of rows it
  read and no count query runs. A full first page, a later page and Load more still count, and the
  total, the page count and the empty state come out the same either way.

  The count a page read runs inside `Ash.read/2` sends no telemetry of its own, so these count the
  aggregate queries the ETS data layer runs for the resource with `Queries.aggregates/2`.
  """
  # async: false — the ETS resources are shared and the trace sees every process
  use ExUnit.Case, async: false

  alias MishkaGervaz.Table.Web.{DataLoader, State}
  alias MishkaGervaz.Table.Web.DataLoader.PaginationHandler
  alias MishkaGervaz.Test.Queries

  alias MishkaGervaz.Test.DataLoader.{
    BasicResource,
    FilterableResource,
    InfinitePaginationResource
  }

  @master %{id: "master-1", site_id: nil, role: :admin}

  setup do
    on_exit(fn ->
      for resource <- [BasicResource, FilterableResource, InfinitePaginationResource] do
        MishkaGervaz.Test.Ets.stop(resource)
      end
    end)
  end

  defp create!(resource, count, attrs \\ fn i -> %{name: "Item #{i}"} end),
    do: Enum.map(1..count//1, &Ash.create!(resource, attrs.(&1)))

  defp loading(resource, updates \\ []) do
    "table"
    |> State.init(resource, @master)
    |> State.update(Keyword.merge([loading: :loading, loading_type: :reset], updates))
  end

  defp socket(state) do
    %Phoenix.LiveView.Socket{
      private: %{live_temp: %{}, lifecycle: %Phoenix.LiveView.Lifecycle{}}
    }
    |> Phoenix.Component.assign(:table_state, state)
    |> Phoenix.Component.assign(:id, state.static.id)
    |> Phoenix.Component.assign(:skip_next_url_sync?, true)
    |> Phoenix.LiveView.stream(state.static.stream_name, [])
  end

  defp load(state, page) do
    {result, counts} =
      Queries.aggregates(state.static.resource, fn ->
        PaginationHandler.Default.load_page(
          state,
          DataLoader.read_query(state),
          page,
          :master_read,
          nil
        )
      end)

    {DataLoader.handle_async(:load_data, {:ok, result}, socket(state)).assigns.table_state,
     counts}
  end

  defp empty?(state), do: state.loading == :loaded and state.total_count == 0

  describe "a first page that holds the whole list" do
    test "is counted from its rows, with no count query" do
      create!(BasicResource, 3)

      assert {%State{total_count: 3, total_pages: 1} = state, 0} =
               load(loading(BasicResource), 1)

      refute empty?(state)
    end

    test "as full as the page, with no row after it, is counted from its rows" do
      create!(BasicResource, 5)

      assert {%State{total_count: 5, total_pages: 1}, 0} = load(loading(BasicResource), 1)
    end

    test "with no rows, is empty without a count query" do
      assert {%State{total_count: 0, total_pages: 1} = state, 0} =
               load(loading(BasicResource), 1)

      assert empty?(state)
    end

    test "is counted under the table's filters" do
      create!(FilterableResource, 2, &%{title: "Article #{&1}", category: "tech"})
      create!(FilterableResource, 12, &%{title: "Report #{&1}", category: "news"})

      state = loading(FilterableResource, filter_values: %{search: "Article"})

      assert {%State{total_count: 2, total_pages: 1}, 0} = load(state, 1)
    end

    test "reads its rows in one read" do
      create!(BasicResource, 3)
      state = loading(BasicResource)

      {_result, queries} =
        Queries.count(fn ->
          PaginationHandler.Default.load_page(
            state,
            DataLoader.read_query(state),
            1,
            :master_read,
            nil
          )
        end)

      assert queries == 1
    end
  end

  describe "a page that may not hold the whole list" do
    test "a full first page with rows after it is counted" do
      create!(BasicResource, 7)

      assert {%State{total_count: 7, total_pages: 2} = state, 1} =
               load(loading(BasicResource), 1)

      refute empty?(state)
    end

    test "a full first page is counted under the table's filters" do
      create!(FilterableResource, 11, &%{title: "Article #{&1}", category: "tech"})
      create!(FilterableResource, 4, &%{title: "Report #{&1}", category: "news"})

      state = loading(FilterableResource, filter_values: %{search: "Article"})

      assert {%State{total_count: 11, total_pages: 2}, 1} = load(state, 1)
    end

    test "a later numbered page is counted" do
      create!(BasicResource, 7)

      assert {%State{total_count: 7, total_pages: 2}, 1} = load(loading(BasicResource), 2)
    end

    test "Load more after the first page is counted" do
      create!(InfinitePaginationResource, 8)

      first = loading(InfinitePaginationResource)
      assert {%State{total_count: 8} = loaded, 1} = load(first, 1)

      more = State.update(loaded, loading: :loading, loading_type: :more)
      assert {%State{total_count: 8}, 1} = load(more, 2)
    end

    test "a first page of a table whose last total was larger than the page is counted with it" do
      create!(BasicResource, 3)

      assert {%State{total_count: 3, total_pages: 1}, 1} =
               load(loading(BasicResource, total_count: 30), 1)
    end
  end
end
