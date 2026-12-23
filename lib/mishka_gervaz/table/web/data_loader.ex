defmodule MishkaGervaz.Table.Web.DataLoader do
  @moduledoc """
  Handles async data loading with streams for MishkaGervaz tables.

  This module manages:
  - Initial data loading
  - Pagination (load more, and load earlier above a page opened past the first)
  - A group's Load more, for a template that draws its rows in groups (`load_group/3`)
  - Filtering and sorting
  - Stream management
  - Async result handling
  - The total after realtime changes (`refresh_total/1`), and the rows that move up into a numbered
    page as others leave it (`fill_page/1`)
  - The count of rows behind each option of a `:tabs` filter, read in a task of its own after the
    rows (`count_filters/1`, `load_filter_counts/1`)
  - The realtime rows that belong in the view, read as the table reads (`rows_in_view/2`), and
    whether one row does (`in_view?/2`)
  - The rows the view shows, read again from its first page in the table's order
    (`rows_in_window/2`)
  - The query the table reads its rows with (`read_query/1`)

  ## Sub-builders

  DataLoader is composed of sub-builders that can be overridden:

  - `QueryBuilder` - Builds queries with filters and sorting
  - `FilterParser` - Parses raw filter values
  - `PaginationHandler` - Handles page loading and calculations
  - `TenantResolver` - Resolves tenant and actions
  - `HookRunner` - Executes lifecycle hooks

  ## User Override

  Override the entire data_loader module:

      defmodule MyApp.Table.DataLoader do
        use MishkaGervaz.Table.Web.DataLoader

        def load_async(socket, state, opts) do
          # Custom loading logic
          super(socket, state, opts)
        end
      end

  Override specific sub-builders:

      defmodule MyApp.Table.DataLoader do
        use MishkaGervaz.Table.Web.DataLoader,
          query: MyApp.Table.DataLoader.QueryBuilder,
          pagination: MyApp.Table.DataLoader.PaginationHandler
      end

  Or override via DSL:

      mishka_gervaz do
        table do
          data_loader do
            query MyApp.Table.DataLoader.QueryBuilder
            pagination MyApp.Table.DataLoader.PaginationHandler
          end
        end
      end

  Override entire data_loader module via DSL (positional argument):

      mishka_gervaz do
        table do
          data_loader MyApp.Table.CustomDataLoader
        end
      end

  See `MishkaGervaz.Table.Web.DataLoader.Helpers`,
  `MishkaGervaz.Table.Web.DataLoader.QueryBuilder`,
  `MishkaGervaz.Table.Web.DataLoader.FilterParser`,
  `MishkaGervaz.Table.Web.DataLoader.PaginationHandler`,
  `MishkaGervaz.Table.Web.DataLoader.TenantResolver`,
  `MishkaGervaz.Table.Web.DataLoader.HookRunner`,
  `MishkaGervaz.Table.Web.DataLoader.RelationLoader`,
  `MishkaGervaz.Table.Web.State`,
  `MishkaGervaz.Table.Web.UrlSync`,
  `MishkaGervaz.Table.Web.AutoState`.
  """

  alias MishkaGervaz.Table.Web.{State, UrlSync}
  alias MishkaGervaz.Resource.Info.Table, as: Info
  alias MishkaGervaz.Errors
  alias Phoenix.LiveView.AsyncResult

  @spec maybe_load(Phoenix.LiveView.Socket.t(), State.t()) :: Phoenix.LiveView.Socket.t()
  defdelegate maybe_load(socket, state), to: __MODULE__.Default

  @spec load_async(Phoenix.LiveView.Socket.t(), State.t(), keyword()) ::
          Phoenix.LiveView.Socket.t()
  defdelegate load_async(socket, state, opts \\ []), to: __MODULE__.Default

  @spec handle_async(atom() | tuple(), {:ok, any()} | {:exit, any()}, Phoenix.LiveView.Socket.t()) ::
          Phoenix.LiveView.Socket.t()
  defdelegate handle_async(name, result, socket), to: __MODULE__.Default

  @spec load_total(State.t()) ::
          {:ok, %{total_count: non_neg_integer(), total_pages: pos_integer() | nil}} | :skip
  defdelegate load_total(state), to: __MODULE__.Default

  @spec refresh_total(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  defdelegate refresh_total(socket), to: __MODULE__.Default

  @spec fill_page(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  defdelegate fill_page(socket), to: __MODULE__.Default

  @spec count_filters(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  defdelegate count_filters(socket), to: __MODULE__.Default

  @spec load_filter_counts(State.t()) :: %{atom() => %{String.t() => term()}}
  defdelegate load_filter_counts(state), to: __MODULE__.Default

  @spec in_view?(State.t(), term()) :: boolean()
  defdelegate in_view?(state, id), to: __MODULE__.Default

  @spec rows_in_view(State.t(), [term()]) :: {:ok, [Ash.Resource.Record.t()]} | :error
  defdelegate rows_in_view(state, ids), to: __MODULE__.Default

  @spec rows_in_window(State.t(), non_neg_integer()) ::
          {:ok, [Ash.Resource.Record.t()], [Ash.Resource.Record.t()]} | :error
  defdelegate rows_in_window(state, more), to: __MODULE__.Default

  @spec read_query(State.t()) :: Ash.Query.t()
  defdelegate read_query(state), to: __MODULE__.Default

  @spec reload(Phoenix.LiveView.Socket.t(), State.t()) :: Phoenix.LiveView.Socket.t()
  defdelegate reload(socket, state), to: __MODULE__.Default

  @spec load_more(Phoenix.LiveView.Socket.t(), State.t()) :: Phoenix.LiveView.Socket.t()
  defdelegate load_more(socket, state), to: __MODULE__.Default

  @spec read_tenant(State.t()) :: term()
  defdelegate read_tenant(state), to: __MODULE__.Default

  @spec load_earlier(Phoenix.LiveView.Socket.t(), State.t()) :: Phoenix.LiveView.Socket.t()
  defdelegate load_earlier(socket, state), to: __MODULE__.Default

  @spec load_group(Phoenix.LiveView.Socket.t(), State.t(), String.t()) ::
          Phoenix.LiveView.Socket.t()
  defdelegate load_group(socket, state, group), to: __MODULE__.Default

  @spec apply_filters(Phoenix.LiveView.Socket.t(), State.t(), map()) ::
          Phoenix.LiveView.Socket.t()
  defdelegate apply_filters(socket, state, new_filters), to: __MODULE__.Default

  @spec apply_sort(Phoenix.LiveView.Socket.t(), State.t(), atom()) :: Phoenix.LiveView.Socket.t()
  defdelegate apply_sort(socket, state, field), to: __MODULE__.Default

  @spec set_sort(Phoenix.LiveView.Socket.t(), State.t(), atom(), :asc | :desc) ::
          Phoenix.LiveView.Socket.t()
  defdelegate set_sort(socket, state, column, order), to: __MODULE__.Default

  @spec apply_archive_status(Phoenix.LiveView.Socket.t(), State.t(), :active | :archived) ::
          Phoenix.LiveView.Socket.t()
  defdelegate apply_archive_status(socket, state, status), to: __MODULE__.Default

  defmacro __using__(opts) do
    quote bind_quoted: [opts: opts] do
      alias MishkaGervaz.Table.Web.{State, UrlSync}
      alias MishkaGervaz.Table.Web.DataLoader.Helpers, as: DataLoaderHelpers
      alias MishkaGervaz.Resource.Info.Table, as: Info
      alias MishkaGervaz.Errors
      alias Phoenix.LiveView.AsyncResult

      require Phoenix.LiveView

      @__query_builder__ Keyword.get(
                           opts,
                           :query,
                           MishkaGervaz.Table.Web.DataLoader.QueryBuilder.Default
                         )
      @__filter_parser__ Keyword.get(
                           opts,
                           :filter_parser,
                           MishkaGervaz.Table.Web.DataLoader.FilterParser.Default
                         )
      @__pagination_handler__ Keyword.get(
                                opts,
                                :pagination,
                                MishkaGervaz.Table.Web.DataLoader.PaginationHandler.Default
                              )
      @__tenant_resolver__ Keyword.get(
                             opts,
                             :tenant,
                             MishkaGervaz.Table.Web.DataLoader.TenantResolver.Default
                           )
      @__hook_runner__ Keyword.get(
                         opts,
                         :hooks,
                         MishkaGervaz.Table.Web.DataLoader.HookRunner.Default
                       )
      @__relation_loader__ Keyword.get(
                             opts,
                             :relation,
                             MishkaGervaz.Table.Web.DataLoader.RelationLoader.Default
                           )

      @spec query_builder() :: module()
      def query_builder, do: @__query_builder__

      @spec filter_parser() :: module()
      def filter_parser, do: @__filter_parser__

      @spec pagination_handler() :: module()
      def pagination_handler, do: @__pagination_handler__

      @spec tenant_resolver() :: module()
      def tenant_resolver, do: @__tenant_resolver__

      @spec hook_runner() :: module()
      def hook_runner, do: @__hook_runner__

      @spec relation_loader() :: module()
      def relation_loader, do: @__relation_loader__

      @doc """
      Start loading data if needed.
      Called from LiveComponent update to trigger initial load.
      """
      @spec maybe_load(Phoenix.LiveView.Socket.t(), State.t()) :: Phoenix.LiveView.Socket.t()
      def maybe_load(socket, %State{loading: :initial} = state) do
        load_async(socket, state, page: 1, reset: true)
      end

      def maybe_load(socket, _state), do: socket

      @doc """
      Load data asynchronously.

      ## Options

      - `:page` - Page number to load (default: 1)
      - `:reset` - Whether to reset the stream (default: false)
      - `:earlier` - Whether the page goes above the rows shown, as Load earlier reads it
        (default: false)
      - `:history` - How a bidirectional table writes the URL of the load: `:push` adds a history
        entry, so the browser's Back returns to the page before, as Previous, Next and a page
        number do; `:replace` (the default) swaps the entry, as a filter, a sort or a search does

      A table with `read_in_process true` (`MishkaGervaz.Table.Dsl.Source`) reads here, in the
      LiveView's own process, so its rows are in the render this call is part of. Any other table
      reads in a task whose answer `handle_async/3` draws.
      """
      @spec load_async(Phoenix.LiveView.Socket.t(), State.t(), keyword()) ::
              Phoenix.LiveView.Socket.t()
      def load_async(socket, state, opts \\ []) do
        page = Keyword.get(opts, :page, 1)
        sync_url? = Keyword.get(opts, :sync_url, true)
        loading_type = loading_type(opts)
        state = fresh_groups(state, loading_type)

        query = read_query(state)

        state = State.update(state, loading: :loading, loading_type: loading_type)

        socket
        |> Phoenix.Component.assign(:table_state, state)
        |> Phoenix.Component.assign(:skip_next_url_sync?, !sync_url?)
        |> Phoenix.Component.assign(:url_history, Keyword.get(opts, :history, :replace))
        |> start_load(state, query, page)
      end

      @spec start_load(Phoenix.LiveView.Socket.t(), State.t(), Ash.Query.t(), pos_integer()) ::
              Phoenix.LiveView.Socket.t()
      defp start_load(socket, %State{static: %{read_in_process: true}} = state, query, page) do
        answer = execute_load(state, query, page)

        socket
        |> skip_url_sync_unless_connected()
        |> then(&handle_async(:load_data, {:ok, answer}, &1))
      end

      defp start_load(socket, state, query, page) do
        MishkaGervaz.Messages.start_read(socket, :load_data, fn ->
          execute_load(state, query, page)
        end)
      end

      # The first render, before the socket connects, has no URL to patch.
      @spec skip_url_sync_unless_connected(Phoenix.LiveView.Socket.t()) ::
              Phoenix.LiveView.Socket.t()
      defp skip_url_sync_unless_connected(socket) do
        case Phoenix.LiveView.connected?(socket) do
          true -> socket
          false -> Phoenix.Component.assign(socket, :skip_next_url_sync?, true)
        end
      end

      # A load that starts the list afresh draws no row a group's Load more added.
      @spec fresh_groups(State.t(), State.loading_type()) :: State.t()
      defp fresh_groups(state, :reset), do: State.update(state, groups: %{})
      defp fresh_groups(state, _loading_type), do: state

      @spec loading_type(keyword()) :: State.loading_type()
      defp loading_type(opts) do
        cond do
          Keyword.get(opts, :reset, false) -> :reset
          Keyword.get(opts, :earlier, false) -> :earlier
          true -> :more
        end
      end

      @spec execute_load(State.t(), Ash.Query.t(), pos_integer()) ::
              {pos_integer(), map(), boolean(), map()} | {:error, term()}
      defp execute_load(state, query, page) do
        pagination_mod = resolve_pagination_handler(state.static.resource)
        tenant_mod = resolve_tenant_resolver(state.static.resource)

        action = tenant_mod.get_read_action(state)
        tenant = tenant_mod.get_tenant(state)

        with {page, page_result, reset, pagination_info} <-
               pagination_mod.load_page(state, query, page, action, tenant) do
          {page, page_result, reset,
           put_hidden_ids(pagination_info, state, query, action, tenant)}
        end
      end

      @spec put_hidden_ids(map(), State.t(), Ash.Query.t(), atom(), term()) :: map()
      defp put_hidden_ids(info, %State{loading_type: :reset} = state, query, action, tenant)
           when is_map(info),
           do: Map.put(info, :hidden_ids, hidden_ids(state, query, action, tenant))

      defp put_hidden_ids(info, _state, _query, _action, _tenant), do: info

      @spec hidden_ids(State.t(), Ash.Query.t(), atom(), term()) :: MapSet.t()
      defp hidden_ids(%State{select_all?: false} = state, query, action, tenant) do
        with [_ | _] = picked <- MapSet.to_list(state.selected_ids),
             {:ok, found} <- read_ids(state, query, action, tenant, picked) do
          MapSet.difference(MapSet.new(picked), MapSet.new(found, & &1.id))
        else
          _none_or_cannot_tell -> MapSet.new()
        end
      end

      defp hidden_ids(_state, _query, _action, _tenant), do: MapSet.new()

      @spec read_ids(State.t(), Ash.Query.t(), atom(), term(), [term()]) :: {:ok, list()} | :error
      defp read_ids(state, query, action_name, tenant, ids) do
        case Ash.Resource.Info.action(state.static.resource, action_name) do
          %{manual: manual} when not is_nil(manual) ->
            :error

          action ->
            query
            |> Ash.Query.unset([:load, :sort])
            |> Ash.Query.select([:id])
            |> read_rows(action, [actor: state.current_user, tenant: tenant], ids)
        end
      end

      @doc """
      The query the table reads its rows with now: its `path_params`, filters, search, sort and
      preloads, the base filter of its view, and the `on_load` hook, before its read action and
      tenant are set.

      `load_total/1` and `in_view?/2` read with it, and a bulk action starts from it
      (`MishkaGervaz.Table.Web.Events.BulkActionHandler`), so each reaches the rows the table shows.
      """
      @spec read_query(State.t()) :: Ash.Query.t()
      def read_query(state) do
        query_mod = resolve_query_builder(state.static.resource)
        hook_mod = resolve_hook_runner(state.static.resource)

        query = state |> query_mod.build_query() |> apply_view_filter(state)

        state.static.hooks
        |> hook_mod.run_hook(:on_load, [query, state])
        |> hook_mod.apply_hook_result(query)
      end

      # A view's base filter, see `MishkaGervaz.Table.Web.State.apply_view/2`, narrows every read
      # the table makes, under whatever the reader filters by.
      @spec apply_view_filter(Ash.Query.t(), State.t()) :: Ash.Query.t()
      defp apply_view_filter(query, %{static: %{view: view, resource: resource}})
           when not is_nil(view) do
        case Info.view(resource, view) do
          %{filter: filter} when not is_nil(filter) -> Ash.Query.do_filter(query, filter)
          _no_filter -> query
        end
      end

      defp apply_view_filter(query, _state), do: query

      @doc """
      The table's total from the read a load makes now — filters, search, `path_params`, the
      `on_load` hook, the archive view's action and the tenant — without loading a page.

      Returns what the resource's `PaginationHandler.load_total/4` returns:
      `{:ok, %{total_count: count, total_pages: pages}}`, or `:skip` when the table keeps no count
      or the read returns an error.
      """
      @spec load_total(State.t()) ::
              {:ok, %{total_count: non_neg_integer(), total_pages: pos_integer() | nil}} | :skip
      def load_total(state) do
        pagination_mod = resolve_pagination_handler(state.static.resource)
        tenant_mod = resolve_tenant_resolver(state.static.resource)

        if Code.ensure_loaded?(pagination_mod) and
             function_exported?(pagination_mod, :load_total, 4) do
          pagination_mod.load_total(
            state,
            read_query(state),
            tenant_mod.get_read_action(state),
            tenant_mod.get_tenant(state)
          )
        else
          :skip
        end
      end

      @doc """
      Whether the row `id` is one the table's read returns now — its filters, search,
      `path_params`, the `on_load` hook, the view's read action and the tenant — in one query.

      For code that only needs the answer. Code that draws the row too reads it with
      `rows_in_view/2`, which answers both in one read. `true` when the read cannot answer — a
      manual read, or a read that returns an error. A hook or read that raises raises here too, as
      it does when the table loads.
      """
      @spec in_view?(State.t(), term()) :: boolean()
      def in_view?(state, id) do
        tenant_mod = resolve_tenant_resolver(state.static.resource)

        query =
          state
          |> read_query()
          |> Ash.Query.do_filter(id: id)
          |> Ash.Query.for_read(tenant_mod.get_read_action(state), %{},
            actor: state.current_user,
            tenant: tenant_mod.get_tenant(state)
          )

        with nil <- Map.get(query.action, :manual),
             {:ok, found?} when is_boolean(found?) <- Ash.exists(query) do
          found?
        else
          _cannot_tell -> true
        end
      end

      @doc """
      The rows `ids` as the table's read returns them now — its filters, search, `path_params`,
      the `on_load` hook, its preloads, the view's read action and the tenant. A row the read
      leaves out is not in the view.

      The table reads with it the rows that arrive or change over realtime: what it returns is
      drawn, and the rest leave the list. It is one read, and one more for each preload; a read
      action that paginates reads up to its `max_page_size` ids at a time.

      Returns `{:ok, rows}`, or `:error` when the read cannot answer: a manual read, or a read that
      returns an error. A hook or read that raises raises here too, as it does when the table loads.
      """
      @spec rows_in_view(State.t(), [term()]) :: {:ok, [Ash.Resource.Record.t()]} | :error
      def rows_in_view(_state, []), do: {:ok, []}

      def rows_in_view(state, ids) do
        tenant_mod = resolve_tenant_resolver(state.static.resource)
        action_name = tenant_mod.get_read_action(state)

        case Ash.Resource.Info.action(state.static.resource, action_name) do
          %{manual: manual} when not is_nil(manual) ->
            :error

          action ->
            opts = [actor: state.current_user, tenant: tenant_mod.get_tenant(state)]
            read_rows(read_query(state), action, opts, ids)
        end
      end

      @spec read_rows(Ash.Query.t(), map(), keyword(), [term()]) :: {:ok, list()} | :error
      defp read_rows(query, action, opts, ids) do
        ids
        |> Enum.chunk_every(rows_per_read(action, ids))
        |> Enum.reduce_while({:ok, []}, fn chunk, {:ok, rows} ->
          query
          |> Ash.Query.do_filter(%{id: %{in: chunk}})
          |> Ash.Query.for_read(action.name, %{}, opts)
          |> Ash.read(rows_page(action, chunk))
          |> case do
            {:ok, read} ->
              {:cont,
               {:ok,
                rows ++ MishkaGervaz.Table.Web.DataLoader.PaginationHandler.extract_results(read)}}

            {:error, _error} ->
              {:halt, :error}
          end
        end)
      end

      @doc """
      As many rows as the view shows, read again from its first page as the table's read returns
      them now and in its order, and up to `more` rows that come after them.

      The rows the view shows are those of `shown_ids`, or the rows a table with
      `keep_loaded_records true` holds (`MishkaGervaz.Table.Web.State`), and they are read from
      the first row of the view's first page.

      The table reads with it the rows of `MishkaGervaz.Table.Web.Live.reorder/2`. It is one read,
      and one more for each preload; a read action that paginates reads up to its `max_page_size`
      rows at a time.

      Returns `{:ok, covered, after}`, or `:error` when the read cannot answer: a manual read, or a
      read that returns an error, such as an action that pages by keyset only. A hook or read that
      raises raises here too, as it does when the table loads.
      """
      @spec rows_in_window(State.t(), non_neg_integer()) ::
              {:ok, [Ash.Resource.Record.t()], [Ash.Resource.Record.t()]} | :error
      def rows_in_window(state, more) do
        {offset, count} = window(state)

        case state |> read_query() |> rows_from(state, offset, count + more) do
          {:ok, rows} -> {:ok, Enum.take(rows, count), Enum.drop(rows, count)}
          :error -> :error
        end
      end

      @spec rows_from(Ash.Query.t(), State.t(), non_neg_integer(), non_neg_integer()) ::
              {:ok, list()} | :error
      defp rows_from(query, state, offset, limit) do
        tenant_mod = resolve_tenant_resolver(state.static.resource)
        action_name = tenant_mod.get_read_action(state)

        case Ash.Resource.Info.action(state.static.resource, action_name) do
          %{manual: nil} = action ->
            opts = [actor: state.current_user, tenant: tenant_mod.get_tenant(state)]
            read_from(query, action, opts, offset, limit)

          _cannot_answer ->
            :error
        end
      end

      @spec window(State.t()) :: {non_neg_integer(), non_neg_integer()}
      defp window(%State{static: %{keep_loaded_records: true}, loaded_records: rows}),
        do: {0, length(rows)}

      defp window(%State{first_page: first} = state) do
        before = (first - 1) * (state.current_page_size || state.static.page_size || 0)
        {before, MapSet.size(state.shown_ids || MapSet.new())}
      end

      @spec read_from(Ash.Query.t(), map(), keyword(), non_neg_integer(), non_neg_integer()) ::
              {:ok, list()} | :error
      defp read_from(_query, _action, _opts, _offset, 0), do: {:ok, []}

      defp read_from(query, %{pagination: %{}} = action, opts, offset, limit) do
        size = page_limit(action, limit)

        with {:ok, page} <-
               query
               |> Ash.Query.for_read(action.name, %{}, opts)
               |> Ash.read(page: [offset: offset, limit: size, count: false]),
             rows = MishkaGervaz.Table.Web.DataLoader.PaginationHandler.extract_results(page),
             {:ok, rest} <-
               read_more(query, action, opts, offset + size, limit - size, length(rows) == size) do
          {:ok, rows ++ rest}
        else
          _error -> :error
        end
      end

      defp read_from(query, action, opts, offset, limit) do
        query
        |> Ash.Query.offset(offset)
        |> Ash.Query.limit(limit)
        |> Ash.Query.for_read(action.name, %{}, opts)
        |> Ash.read()
        |> case do
          {:ok, rows} -> {:ok, rows}
          {:error, _error} -> :error
        end
      end

      @spec read_more(
              Ash.Query.t(),
              map(),
              keyword(),
              non_neg_integer(),
              non_neg_integer(),
              boolean()
            ) ::
              {:ok, list()} | :error
      defp read_more(query, action, opts, offset, limit, true),
        do: read_from(query, action, opts, offset, limit)

      defp read_more(_query, _action, _opts, _offset, _limit, false), do: {:ok, []}

      @spec page_limit(map(), pos_integer()) :: pos_integer()
      defp page_limit(%{pagination: %{max_page_size: max}}, limit) when is_integer(max),
        do: min(limit, max)

      defp page_limit(_action, limit), do: limit

      @spec rows_per_read(map(), [term()]) :: pos_integer()
      defp rows_per_read(%{pagination: %{max_page_size: max}}, _ids) when is_integer(max), do: max
      defp rows_per_read(_action, ids), do: length(ids)

      @spec rows_page(map(), [term()]) :: keyword()
      defp rows_page(%{pagination: %{}}, chunk), do: [page: [limit: length(chunk), count: false]]
      defp rows_page(_action, _chunk), do: []

      @doc """
      Brings the table's total — "Showing N", the page count, the empty state — up to date with
      the data, in the socket's `:table_state`.

      The table calls it for every realtime notification it handles itself. Call it from an
      `on_realtime` hook that adds or removes rows and returns `{:halt, socket}`:

          on_realtime fn notification, socket ->
            {:halt, socket |> redraw(notification) |> MishkaGervaz.Table.Web.DataLoader.refresh_total()}
          end

      On a connected socket the count runs as a task, one at a time: its result is applied unless
      a newer total or a load has landed since, and calls while it runs are counted once more after
      it. A call while a load is in flight is counted once the load lands. A row going into an empty
      table is counted at once, so it arrives with its total; a table that keeps no count takes the
      rows going in as its total instead, so they still take the place of its empty state. So is
      every call on a socket that is not connected. A numbered table whose page has room for rows that
      come after it takes them in, and one left past its last page loads the last page
      (`fill_page/1`). A table with no total yet, or one that keeps no count and holds rows, is left
      as it is.
      """
      @spec refresh_total(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
      def refresh_total(%{assigns: %{table_state: %State{loading: :loading}}} = socket),
        do: Phoenix.Component.assign(socket, :refresh_total_after_load, true)

      def refresh_total(%{assigns: %{table_state: %State{total_count: total} = state}} = socket)
          when is_integer(total) do
        counted =
          cond do
            total == 0 and inserting?(socket, state) ->
              apply_total(socket, state, total_or_inserted(load_total(state), socket, state))

            socket.assigns[:refresh_total_running] ->
              Phoenix.Component.assign(socket, :refresh_total_again, true)

            not Phoenix.LiveView.connected?(socket) ->
              apply_total(socket, state, total_or_inserted(load_total(state), socket, state))

            true ->
              start_refresh_total(socket, state)
          end

        count_filters(counted)
      end

      def refresh_total(socket), do: count_filters(socket)

      @doc """
      Fills a numbered page that rows left with the rows that come after them, as its total says
      they are there: after a bulk action takes all 50 rows of a page of 54, the other four are
      drawn, not an empty page that says "4". A page past the last one loads the last page.

      Only as many rows are read as the view took out since its last load and the total says are
      there: the first ones of the page it does not show. They are added under the rows it shows, so
      those keep their place, their picks and what is open in them. A page no row left, a full one, a
      table of another pagination, one with no total and one that loads read nothing.
      A read that cannot answer (`rows_in_window/2`) leaves the page as it is.
      """
      @spec fill_page(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
      def fill_page(%{assigns: %{table_state: %State{loading: :loading}}} = socket), do: socket

      def fill_page(%{assigns: %{table_state: %State{} = state}} = socket) do
        case past_last_page?(state) do
          true -> load_async(socket, state, page: state.total_pages, reset: true)
          false -> fill_page(socket, state, free_places(state))
        end
      end

      def fill_page(socket), do: socket

      defp fill_page(socket, _state, :none), do: socket

      defp fill_page(socket, state, {offset, missing}) do
        case state |> read_query() |> not_shown(state) |> rows_from(state, offset, missing) do
          {:ok, rows} ->
            rows
            |> MishkaGervaz.Helpers.inject_preload_aliases(state.preload_aliases)
            |> then(&add_rows(socket, state, &1))

          :error ->
            socket
        end
      end

      @spec free_places(State.t()) :: {non_neg_integer(), pos_integer()} | :none
      defp free_places(
             %State{page: page, total_count: total, shown_ids: shown, freed: freed} = state
           )
           when is_integer(page) and is_integer(total) and freed > 0 do
        size = state.current_page_size || state.static.page_size || 0
        before = (page - 1) * size
        missing = min(freed, min(size, total - before) - MapSet.size(shown))

        case missing > 0 and numbered?(state) do
          true -> {before, missing}
          false -> :none
        end
      end

      defp free_places(_state), do: :none

      @spec add_rows(Phoenix.LiveView.Socket.t(), State.t(), [Ash.Resource.Record.t()]) ::
              Phoenix.LiveView.Socket.t()
      defp add_rows(socket, state, rows) do
        ids = MapSet.new(rows, & &1.id)

        filled =
          State.update(state,
            shown_ids: MapSet.union(state.shown_ids, ids),
            freed: 0,
            hidden_ids: MapSet.difference(state.hidden_ids, ids),
            loaded_records: accumulate_records(state, rows, false)
          )

        socket
        |> Phoenix.Component.assign(:table_state, filled)
        |> Phoenix.LiveView.stream(state.static.stream_name, rows)
      end

      @doc """
      Counts the rows behind each option of the table's counted filters again (`:tabs` filters,
      and any filter with a `counts` function), in a task of its
      own (`:filter_counts`), so the rows are drawn first and the counts follow; the counts land in
      the state's `filter_counts`. A count started earlier is stopped, so only the last one lands.
      The table calls it after each load that starts the list afresh and with every
      `refresh_total/1`, after a burst of realtime changes; a table with no counted filter reads
      nothing.
      """
      @spec count_filters(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
      def count_filters(%{assigns: %{table_state: %State{} = state}} = socket) do
        case counted_filters(state) do
          [] ->
            socket

          [_ | _] ->
            socket
            |> MishkaGervaz.Messages.start_read(:filter_counts, fn ->
              load_filter_counts(state)
            end)
        end
      end

      def count_filters(socket), do: socket

      @doc """
      The count of rows behind each option of the table's counted filters, by filter name, each a
      map by the option's value as text with `""` for the All option. Each filter is counted under
      the table's read — its other filters, search, view, `path_params`, `on_load` hook, archive
      view and tenant — without its own value.

      A filter counts its options in one `Ash.aggregate/3` call, one count per option filtered as
      the filter filters, which a data layer such as AshPostgres reads in one query; when the
      data layer cannot, each option is counted with `Ash.count/2`. A filter with
      `counts fn query -> %{value => count} end` is given the read query instead, and with
      `fn query, context -> … end` the context an `apply` function gets too; what it returns is
      kept under each key as text, other facts of the same read included, a `nil` left out. A
      filter whose read cannot be counted gets an empty map, and draws no counts.
      """
      @spec load_filter_counts(State.t()) :: %{atom() => %{String.t() => term()}}
      def load_filter_counts(state),
        do: Map.new(counted_filters(state), &{&1.name, count_options(state, &1)})

      @spec counted_filters(State.t()) :: [map()]
      defp counted_filters(%State{static: %{filters: filters}} = state) do
        Enum.filter(
          filters || [],
          &(counted?(&1) and MishkaGervaz.Helpers.accessible?(&1, state))
        )
      end

      # A `:tabs` filter counts unless its `counts` is `false`; any other filter only with a
      # `counts` function.
      @spec counted?(map()) :: boolean()
      defp counted?(%{counts: counts}) when is_function(counts), do: true
      defp counted?(%{type: :tabs} = filter), do: Map.get(filter, :counts, true) != false
      defp counted?(_filter), do: false

      @spec count_options(State.t(), map()) :: %{String.t() => non_neg_integer()}
      defp count_options(state, filter) do
        others = State.update(state, filter_values: Map.delete(state.filter_values, filter.name))
        tenant_mod = resolve_tenant_resolver(state.static.resource)
        action = tenant_mod.get_read_action(others)
        opts = [actor: state.current_user, tenant: tenant_mod.get_tenant(others)]
        base = others |> read_query() |> Ash.Query.unset([:sort, :load])

        filter
        |> option_counts(base, action, opts, others)
        |> Enum.reduce(%{}, fn
          {_key, nil}, acc -> acc
          {key, value}, acc -> Map.put(acc, count_key(key), value)
        end)
      end

      @spec option_counts(map(), Ash.Query.t(), atom(), keyword(), State.t()) :: map()
      defp option_counts(%{counts: counts}, base, action, opts, state)
           when is_function(counts, 1) or is_function(counts, 2) do
        query = Ash.Query.for_read(base, action, %{}, opts)

        counted =
          case counts do
            counts when is_function(counts, 1) ->
              counts.(query)

            counts ->
              counts.(
                query,
                resolve_query_builder(state.static.resource).build_apply_context(state)
              )
          end

        case counted do
          {:ok, %{} = counted} -> counted
          %{} = counted -> counted
          _no_counts -> %{}
        end
      end

      defp option_counts(filter, base, action, opts, state) do
        query_mod = resolve_query_builder(state.static.resource)

        named =
          filter
          |> MishkaGervaz.Table.Types.Filter.Tabs.options()
          |> Enum.with_index(fn {_label, value}, index ->
            {value, :"gervaz_option_#{index}", option_query(query_mod, filter, value, state)}
          end)

        aggregates =
          Enum.map(named, fn
            {_value, name, nil} -> {name, :count}
            {_value, name, query} -> {name, :count, query: query}
          end)

        case base |> Ash.Query.for_read(action, %{}, opts) |> Ash.aggregate(aggregates, opts) do
          {:ok, counted} -> Map.new(named, fn {value, name, _query} -> {value, counted[name]} end)
          {:error, _cannot_aggregate} -> count_each(named, base, action, opts)
        end
      end

      @spec option_query(module(), map(), String.t(), State.t()) :: Ash.Query.t() | nil
      defp option_query(_query_mod, _filter, "", _state), do: nil

      defp option_query(query_mod, filter, value, state) do
        state.static.resource
        |> Ash.Query.new()
        |> query_mod.apply_filters_to_query(%{filter.name => value}, state.static.filters, state)
      end

      @spec count_each(list(), Ash.Query.t(), atom(), keyword()) :: map()
      defp count_each(named, base, action, opts) do
        Map.new(named, fn {value, _name, query} ->
          counted =
            base
            |> then(&if(query, do: Ash.Query.do_filter(&1, query.filter), else: &1))
            |> Ash.Query.for_read(action, %{}, opts)
            |> Ash.count(opts)

          case counted do
            {:ok, count} -> {value, count}
            {:error, _cannot_count} -> {value, nil}
          end
        end)
      end

      @spec count_key(term()) :: String.t()
      defp count_key(:all), do: ""
      defp count_key(key), do: to_string(key)

      @spec count_after_load(Phoenix.LiveView.Socket.t(), boolean()) ::
              Phoenix.LiveView.Socket.t()
      defp count_after_load(%{assigns: %{refresh_total_after_load: true}} = socket, _reset),
        do: socket

      defp count_after_load(socket, true), do: count_filters(socket)
      defp count_after_load(socket, _more), do: socket

      @spec inserting?(Phoenix.LiveView.Socket.t(), State.t()) :: boolean()
      defp inserting?(socket, state) do
        case socket.assigns[:streams] do
          %{} = streams ->
            match?(%{inserts: [_ | _]}, Map.get(streams, state.static.stream_name))

          _no_streams ->
            false
        end
      end

      defp total_or_inserted(:skip, socket, state) do
        inserts = socket.assigns.streams[state.static.stream_name].inserts
        {:ok, %{total_count: length(inserts), total_pages: state.total_pages}}
      end

      defp total_or_inserted(totals, _socket, _state), do: totals

      @spec start_refresh_total(Phoenix.LiveView.Socket.t(), State.t()) ::
              Phoenix.LiveView.Socket.t()
      defp start_refresh_total(socket, state) do
        marker = total_marker(socket, state)

        socket
        |> Phoenix.Component.assign(:refresh_total_running, true)
        |> Phoenix.Component.assign(:refresh_total_again, false)
        |> MishkaGervaz.Messages.start_read(:refresh_total, fn -> {marker, load_total(state)} end)
      end

      @spec refresh_total_done(Phoenix.LiveView.Socket.t(), tuple() | nil, term()) ::
              Phoenix.LiveView.Socket.t()
      defp refresh_total_done(socket, marker, result) do
        state = socket.assigns.table_state
        again? = socket.assigns[:refresh_total_again] == true

        socket =
          socket
          |> Phoenix.Component.assign(:refresh_total_running, false)
          |> Phoenix.Component.assign(:refresh_total_again, false)

        socket =
          if state.loading != :loading and marker == total_marker(socket, state),
            do: apply_total(socket, state, result),
            else: socket

        if again?, do: refresh_total(socket), else: socket
      end

      @spec total_marker(Phoenix.LiveView.Socket.t(), State.t()) :: tuple()
      defp total_marker(socket, state) do
        {socket.assigns[:refresh_total_seq] || 0, state.filter_values, state.archive_status,
         state.path_params, state.current_page_size}
      end

      @spec bump_total_seq(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
      defp bump_total_seq(socket),
        do:
          Phoenix.Component.assign(
            socket,
            :refresh_total_seq,
            (socket.assigns[:refresh_total_seq] || 0) + 1
          )

      @spec apply_total(Phoenix.LiveView.Socket.t(), State.t(), {:ok, map()} | :skip) ::
              Phoenix.LiveView.Socket.t()
      defp apply_total(socket, _state, :skip), do: socket

      defp apply_total(socket, state, {:ok, totals}) do
        state = State.update(state, totals)

        socket
        |> Phoenix.Component.assign(:table_state, state)
        |> bump_total_seq()
        |> fill_page()
      end

      @spec past_last_page?(State.t()) :: boolean()
      defp past_last_page?(%State{page: page, total_pages: pages} = state)
           when is_integer(page) and is_integer(pages) and page > pages,
           do: numbered?(state)

      defp past_last_page?(_state), do: false

      @spec numbered?(State.t()) :: boolean()
      defp numbered?(state) do
        resolve_pagination_handler(state.static.resource).get_pagination_type(state) == :numbered
      end

      @spec refresh_total_after_load(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
      defp refresh_total_after_load(%{assigns: %{refresh_total_after_load: true}} = socket) do
        socket
        |> Phoenix.Component.assign(:refresh_total_after_load, false)
        |> refresh_total()
      end

      defp refresh_total_after_load(socket), do: socket

      @doc """
      Handle async result from data loading.
      """
      @spec handle_async(
              atom() | tuple(),
              {:ok, any()} | {:exit, any()},
              Phoenix.LiveView.Socket.t()
            ) ::
              Phoenix.LiveView.Socket.t()
      def handle_async(:load_data, {:ok, {page, page_result, reset, pagination_info}}, socket) do
        state = socket.assigns.table_state
        skip_url_sync? = Map.get(socket.assigns, :skip_next_url_sync?, false)

        records =
          MishkaGervaz.Helpers.inject_preload_aliases(page_result.results, state.preload_aliases)

        total_count =
          cond do
            is_integer(pagination_info[:total_count]) -> pagination_info[:total_count]
            reset -> length(records)
            true -> (state.total_count || 0) + length(records)
          end

        loaded =
          State.update(
            state,
            [
              loading: :loaded,
              has_initial_data?: true,
              total_count: total_count,
              total_pages: pagination_info[:total_pages],
              loaded_records: accumulate_records(state, records, reset),
              next_offset: next_offset(state, page_result, records),
              removed_ids: removed_ids(state),
              shown_ids: shown_ids(state, records, reset),
              freed: 0,
              hidden_ids: pagination_info[:hidden_ids] || state.hidden_ids
            ] ++ page_state(state, page, page_result)
          )

        socket
        |> Phoenix.Component.assign(:table_state, loaded)
        |> Phoenix.Component.assign(:skip_next_url_sync?, false)
        |> stream_rows(state, records, reset)
        |> then(fn s -> if skip_url_sync?, do: s, else: maybe_sync_url(s, loaded) end)
        |> bump_total_seq()
        |> MishkaGervaz.Table.Web.AutoState.after_load(loaded)
        |> count_after_load(reset)
        |> refresh_total_after_load()
      end

      def handle_async(:load_data, {:ok, {:error, reason}}, socket) do
        error = load_failed(socket.assigns.table_state, reason)
        DataLoaderHelpers.log_failed_load(error)
        show_failed_load(socket, error)
      end

      def handle_async(:load_data, {:exit, reason}, socket),
        do: show_failed_load(socket, load_failed(socket.assigns.table_state, reason))

      def handle_async({:load_group, group, token}, {:ok, answer}, socket),
        do: group_read(socket, group, token, answer)

      def handle_async({:load_group, group, token}, {:exit, _reason}, socket),
        do: group_read(socket, group, token, :exited)

      def handle_async(:refresh_total, {:ok, {marker, result}}, socket),
        do: refresh_total_done(socket, marker, result)

      def handle_async(:refresh_total, {:exit, _reason}, socket),
        do: refresh_total_done(socket, nil, :skip)

      def handle_async(
            :filter_counts,
            {:ok, counts},
            %{assigns: %{table_state: %State{}}} = socket
          ) do
        state = socket.assigns.table_state

        counted =
          State.update(state, filter_counts: Map.merge(state.filter_counts || %{}, counts))

        Phoenix.Component.assign(socket, :table_state, counted)
      end

      def handle_async(:filter_counts, _failed, socket), do: socket

      @spec load_failed(State.t(), term()) :: Exception.t()
      defp load_failed(state, reason) do
        Errors.Data.LoadFailed.exception(
          resource: state.static.resource,
          reason: reason,
          page: state.page
        )
      end

      @spec show_failed_load(Phoenix.LiveView.Socket.t(), Exception.t()) ::
              Phoenix.LiveView.Socket.t()
      defp show_failed_load(%{assigns: %{table_state: state}} = socket, error) do
        state =
          State.update(state,
            loading: :error,
            records_result: AsyncResult.failed(state.records_result, error)
          )

        socket
        |> Phoenix.Component.assign(:table_state, state)
        |> refresh_total_after_load()
      end

      @spec page_state(State.t(), pos_integer(), map()) :: keyword()
      defp page_state(
             %State{loading_type: :earlier} = state,
             page,
             %{results: rows} = page_result
           ),
           do: [
             records_result: AsyncResult.ok(state.records_result, state.records_result.result),
             first_page: earlier_page(page_result, page),
             before_keyset: keyset(List.first(rows)) || state.before_keyset
           ]

      defp page_state(%State{loading_type: :more} = state, page, %{results: rows} = page_result),
        do: [
          page: page,
          has_more?: page_result.more?,
          records_result: AsyncResult.ok(state.records_result, state.records_result.result),
          after_keyset: keyset(List.last(rows)) || state.after_keyset
        ]

      defp page_state(state, page, %{results: rows} = page_result),
        do: [
          page: page,
          has_more?: page_result.more?,
          records_result: AsyncResult.ok(state.records_result, %{page: page, empty?: rows == []}),
          first_page: first_page(state, page, rows),
          before_keyset: keyset(List.first(rows)),
          after_keyset: keyset(List.last(rows))
        ]

      @spec first_page(State.t(), pos_integer(), list()) :: pos_integer()
      defp first_page(%State{static: %{keep_loaded_records: true}}, _page, _rows), do: 1
      defp first_page(_state, _page, []), do: 1
      defp first_page(_state, page, _rows), do: page

      @spec earlier_page(map(), pos_integer()) :: pos_integer()
      defp earlier_page(%Ash.Page.Keyset{before: before, more?: true}, page)
           when is_binary(before),
           do: max(page, 2)

      defp earlier_page(%Ash.Page.Keyset{before: before}, _page) when is_binary(before), do: 1
      defp earlier_page(_page_result, page), do: page

      @spec stream_rows(Phoenix.LiveView.Socket.t(), State.t(), list(), boolean()) ::
              Phoenix.LiveView.Socket.t()
      defp stream_rows(socket, %State{loading_type: :earlier} = state, rows, _reset),
        do: Phoenix.LiveView.stream(socket, state.static.stream_name, Enum.reverse(rows), at: 0)

      defp stream_rows(socket, state, rows, reset),
        do: Phoenix.LiveView.stream(socket, state.static.stream_name, rows, reset: reset)

      @doc """
      Reload data with current filters/sort (for refresh after changes). The error state's Retry
      calls it, through the table's `"reload"` event.
      """
      @spec reload(Phoenix.LiveView.Socket.t(), State.t()) :: Phoenix.LiveView.Socket.t()
      def reload(socket, state) do
        load_async(socket, state, page: 1, reset: true)
      end

      @doc """
      Load next page (for pagination).

      It does nothing while a load runs: it would replace the load of a filter, a sort or a URL just
      asked for, and add a later page of the new list to the rows of the old one.
      """
      @spec load_more(Phoenix.LiveView.Socket.t(), State.t()) :: Phoenix.LiveView.Socket.t()
      def load_more(socket, %State{loading: :loading}), do: socket

      def load_more(socket, %State{page: current_page, has_more?: true} = state) do
        load_async(socket, state, page: current_page + 1, reset: false)
      end

      def load_more(socket, _state), do: socket

      @doc """
      Load the page before the first page the view shows and put its rows above the rows shown
      (Load earlier).

      A `:load_more` or `:infinite` table opened at page N shows page N alone; each call reads one
      page more before it, until the first page. It does nothing on a table that shows its first
      page, or while a load runs, as `load_more/2`. The URL keeps the last page shown.
      """
      @spec load_earlier(Phoenix.LiveView.Socket.t(), State.t()) :: Phoenix.LiveView.Socket.t()
      def load_earlier(socket, %State{loading: :loading}), do: socket

      def load_earlier(socket, %State{first_page: first_page} = state) when first_page > 1,
        do: load_async(socket, state, page: first_page - 1, earlier: true, sync_url: false)

      def load_earlier(socket, _state), do: socket

      @doc """
      Reads the next rows of the group `group` and adds them to the table's stream, for a template
      that draws its rows in groups, such as the columns of a board (`"load_more_group"`, see
      `MishkaGervaz.Table.Web.Events`).

      The read is the table's own (`read_query/1`: its filters, search, sort, `on_load` hook, read
      action and tenant), narrowed to the group's rows by the `on_load_group` hook, less the rows
      the view shows (`shown_ids`). It reads one page of the table's page size, in a task: one read,
      and one more for each preload. `handle_async/3` adds its rows to the stream and notes in
      `state.groups` how many it added and whether the group has more.

      It reads nothing for a table without an `on_load_group` hook, for a group whose read runs or
      that has no more rows. A load that starts the list afresh while it runs drops its answer.
      """
      @spec load_group(Phoenix.LiveView.Socket.t(), State.t(), String.t()) ::
              Phoenix.LiveView.Socket.t()
      def load_group(socket, %State{static: %{hooks: %{on_load_group: hook}}} = state, group)
          when is_function(hook, 3) do
        case Map.get(state.groups, group, %{rows: 0, more?: true, reading: nil}) do
          %{reading: nil, more?: true} = held -> start_group(socket, state, group, held)
          _reading_or_done -> socket
        end
      end

      def load_group(socket, _state, _group), do: socket

      @spec start_group(Phoenix.LiveView.Socket.t(), State.t(), String.t(), State.group()) ::
              Phoenix.LiveView.Socket.t()
      defp start_group(socket, state, group, held) do
        token = System.unique_integer([:positive, :monotonic])
        size = state.current_page_size || state.static.page_size || 20
        query = group_query(state, group)

        reading =
          State.update(state, groups: Map.put(state.groups, group, %{held | reading: token}))

        socket
        |> Phoenix.Component.assign(:table_state, reading)
        |> MishkaGervaz.Messages.start_read({:load_group, group, token}, fn ->
          {read_group(state, query, size), size}
        end)
      end

      @spec group_query(State.t(), String.t()) :: Ash.Query.t()
      defp group_query(state, group) do
        hook_mod = resolve_hook_runner(state.static.resource)
        query = read_query(state)

        narrowed =
          state.static.hooks
          |> hook_mod.run_hook(:on_load_group, [query, group, state])
          |> hook_mod.apply_hook_result(query)

        not_shown(narrowed, state)
      end

      @spec not_shown(Ash.Query.t(), State.t()) :: Ash.Query.t()
      defp not_shown(query, state) do
        case MapSet.to_list(state.shown_ids || MapSet.new()) do
          [] -> query
          shown -> Ash.Query.do_filter(query, %{not: %{id: %{in: shown}}})
        end
      end

      @spec read_group(State.t(), Ash.Query.t(), pos_integer()) :: {:ok, list()} | :error
      defp read_group(state, query, size) do
        tenant_mod = resolve_tenant_resolver(state.static.resource)

        case Ash.Resource.Info.action(state.static.resource, tenant_mod.get_read_action(state)) do
          %{manual: nil} = action ->
            opts = [actor: state.current_user, tenant: tenant_mod.get_tenant(state)]
            read_from(query, action, opts, 0, size + 1)

          _manual ->
            :error
        end
      end

      @spec group_read(Phoenix.LiveView.Socket.t(), String.t(), integer(), term()) ::
              Phoenix.LiveView.Socket.t()
      defp group_read(socket, group, token, answer) do
        state = socket.assigns.table_state

        case state.groups do
          %{^group => %{reading: ^token} = held} ->
            group_answered(socket, state, group, held, answer)

          _started_afresh ->
            socket
        end
      end

      defp group_answered(socket, state, group, held, {{:ok, rows}, size}) do
        {drawn, rest} = Enum.split(rows, size)
        records = MishkaGervaz.Helpers.inject_preload_aliases(drawn, state.preload_aliases)
        group_state = %{rows: held.rows + length(records), more?: rest != [], reading: nil}

        loaded =
          State.update(state,
            groups: Map.put(state.groups, group, group_state),
            shown_ids: shown_ids(state, records, false),
            loaded_records: accumulate_records(state, records, false)
          )

        socket
        |> Phoenix.Component.assign(:table_state, loaded)
        |> Phoenix.LiveView.stream(state.static.stream_name, records)
      end

      defp group_answered(socket, state, group, held, _failed) do
        groups = Map.put(state.groups, group, %{held | reading: nil})
        Phoenix.Component.assign(socket, :table_state, State.update(state, groups: groups))
      end

      @spec next_offset(State.t(), map(), list()) :: non_neg_integer()
      defp next_offset(%State{loading_type: :more, next_offset: offset}, _page_result, records),
        do: offset + length(records)

      defp next_offset(%State{loading_type: :earlier, next_offset: offset}, _result, _rows),
        do: offset

      defp next_offset(_state, page_result, records),
        do: (Map.get(page_result, :offset) || 0) + length(records)

      @spec removed_ids(State.t()) :: MapSet.t()
      defp removed_ids(%State{loading_type: type, removed_ids: ids})
           when type in [:more, :earlier],
           do: ids

      defp removed_ids(_state), do: MapSet.new()

      @spec shown_ids(State.t(), list(), boolean()) :: MapSet.t()
      defp shown_ids(_state, records, true), do: MapSet.new(records, & &1.id)

      defp shown_ids(%State{shown_ids: shown}, records, false),
        do: Enum.reduce(records, shown || MapSet.new(), &MapSet.put(&2, &1.id))

      @spec keyset(Ash.Resource.Record.t() | nil) :: String.t() | nil
      defp keyset(%{__metadata__: %{keyset: keyset}}) when is_binary(keyset), do: keyset
      defp keyset(_row), do: nil

      @spec accumulate_records(State.t(), list(), boolean()) :: list()
      defp accumulate_records(%State{static: %{keep_loaded_records: false}}, _records, _reset),
        do: []

      defp accumulate_records(_state, records, true), do: records

      defp accumulate_records(%State{loaded_records: kept}, records, false) do
        fresh = Map.new(records, &{&1.id, &1})
        kept = Enum.map(kept, &Map.get(fresh, &1.id, &1))
        kept_ids = MapSet.new(kept, & &1.id)

        kept ++ Enum.reject(records, &MapSet.member?(kept_ids, &1.id))
      end

      @doc """
      Apply new filters and reload.
      """
      @spec apply_filters(Phoenix.LiveView.Socket.t(), State.t(), map()) ::
              Phoenix.LiveView.Socket.t()
      def apply_filters(socket, state, new_filters) do
        filter_mod = resolve_filter_parser(state.static.resource)
        parsed_filters = filter_mod.parse_filter_values(new_filters, state.static.filters)

        state = State.update(state, filter_values: parsed_filters)
        load_async(socket, state, page: 1, reset: true)
      end

      @doc """
      Apply new sort and reload.
      """
      @spec apply_sort(Phoenix.LiveView.Socket.t(), State.t(), atom()) ::
              Phoenix.LiveView.Socket.t()
      def apply_sort(socket, state, column) do
        sort_field_map = state.static.sort_field_map || %{}
        db_fields = Map.get(sort_field_map, column, [column])
        primary = List.first(db_fields) || column
        current_sorts = state.sort_fields
        existing_index = Enum.find_index(current_sorts, fn {f, _} -> f == primary end)

        new_sorts =
          case existing_index do
            nil ->
              Enum.map(db_fields, &{&1, :asc}) ++ current_sorts

            0 ->
              {_, current_order} = Enum.at(current_sorts, 0)

              case current_order do
                :asc -> DataLoaderHelpers.toggle_sort_group(current_sorts, db_fields, :desc)
                :desc -> DataLoaderHelpers.remove_sort_group(current_sorts, db_fields)
              end

            _index ->
              {_, current_order} = Enum.find(current_sorts, fn {f, _} -> f == primary end)
              new_order = if current_order == :asc, do: :desc, else: :asc
              rest = DataLoaderHelpers.remove_sort_group(current_sorts, db_fields)
              Enum.map(db_fields, &{&1, new_order}) ++ rest
          end

        state = State.update(state, sort_fields: new_sorts)
        load_async(socket, state, page: 1, reset: true)
      end

      @doc """
      Sort by one sortable column in one direction, replacing any other sort, and reload. A column
      that is not sortable leaves the table as it is.
      """
      @spec set_sort(Phoenix.LiveView.Socket.t(), State.t(), atom(), :asc | :desc) ::
              Phoenix.LiveView.Socket.t()
      def set_sort(socket, state, column, order) when order in [:asc, :desc] do
        case Map.get(state.static.sort_field_map || %{}, column) do
          [_ | _] = db_fields ->
            state = State.update(state, sort_fields: Enum.map(db_fields, &{&1, order}))
            load_async(socket, state, page: 1, reset: true)

          _not_sortable ->
            socket
        end
      end

      @doc """
      Switch between active and archived records.
      """
      @spec apply_archive_status(Phoenix.LiveView.Socket.t(), State.t(), :active | :archived) ::
              Phoenix.LiveView.Socket.t()
      def apply_archive_status(socket, state, status) do
        current_status = state.archive_status

        if current_status == status do
          socket
        else
          current_mode_state = %{
            filter_values: state.filter_values,
            sort_fields: state.sort_fields,
            selected_ids: state.selected_ids,
            excluded_ids: state.excluded_ids,
            select_all?: state.select_all?
          }

          {saved_state_key, restore_state_key} =
            case current_status do
              :active -> {:saved_active_state, :saved_archived_state}
              :archived -> {:saved_archived_state, :saved_active_state}
            end

          saved_state =
            Map.get(state, restore_state_key) || DataLoaderHelpers.default_mode_state()

          state =
            state
            |> State.update(
              archive_status: status,
              filter_values: saved_state.filter_values,
              sort_fields: saved_state.sort_fields,
              selected_ids: saved_state.selected_ids,
              excluded_ids: saved_state.excluded_ids,
              select_all?: saved_state.select_all?
            )
            |> Map.put(saved_state_key, current_mode_state)

          load_async(socket, state, page: 1, reset: true)
        end
      end

      @spec maybe_sync_url(Phoenix.LiveView.Socket.t(), State.t()) :: Phoenix.LiveView.Socket.t()
      defp maybe_sync_url(socket, state) do
        path = State.bidirectional_url_sync?(state) && build_sync_path(state)

        cond do
          path == false ->
            socket

          shown?(socket.assigns[:url_seen], path) ->
            socket

          true ->
            socket
            |> Phoenix.Component.assign(:url_sync_pending, path)
            |> Phoenix.LiveView.push_patch(
              to: path,
              replace: socket.assigns[:url_history] != :push
            )
        end
      end

      defp shown?({path, query}, url),
        do: UrlSync.same_url?(%{path: path, query: query}, url)

      defp shown?(_seen, _url), do: false

      @spec build_sync_path(State.t()) :: String.t()
      defp build_sync_path(state) do
        base_path = state.base_path || "/"
        UrlSync.build_path(base_path, state, state.static.url_sync_config)
      end

      @spec resolve_query_builder(module() | nil) :: module()
      defp resolve_query_builder(nil), do: query_builder()

      defp resolve_query_builder(resource) do
        dsl_config = Info.data_loader(resource)
        Map.get(dsl_config, :query, query_builder())
      end

      @spec resolve_filter_parser(module() | nil) :: module()
      defp resolve_filter_parser(nil), do: filter_parser()

      defp resolve_filter_parser(resource) do
        dsl_config = Info.data_loader(resource)
        Map.get(dsl_config, :filter_parser, filter_parser())
      end

      @spec resolve_pagination_handler(module() | nil) :: module()
      defp resolve_pagination_handler(nil), do: pagination_handler()

      defp resolve_pagination_handler(resource) do
        dsl_config = Info.data_loader(resource)
        Map.get(dsl_config, :pagination, pagination_handler())
      end

      @doc """
      The tenant the table reads with, from the resource's tenant resolver (`data_loader do
      tenant … end`, `TenantResolver` by default): `nil` for a read across every tenant, as a
      master's read is.
      """
      @spec read_tenant(State.t()) :: term()
      def read_tenant(state), do: resolve_tenant_resolver(state.static.resource).get_tenant(state)

      @spec resolve_tenant_resolver(module() | nil) :: module()
      defp resolve_tenant_resolver(nil), do: tenant_resolver()

      defp resolve_tenant_resolver(resource) do
        dsl_config = Info.data_loader(resource)
        Map.get(dsl_config, :tenant, tenant_resolver())
      end

      @spec resolve_hook_runner(module() | nil) :: module()
      defp resolve_hook_runner(nil), do: hook_runner()

      defp resolve_hook_runner(resource) do
        dsl_config = Info.data_loader(resource)
        Map.get(dsl_config, :hooks, hook_runner())
      end

      @spec resolve_relation_loader(module() | nil) :: module()
      defp resolve_relation_loader(nil), do: relation_loader()

      defp resolve_relation_loader(resource) do
        dsl_config = Info.data_loader(resource)
        Map.get(dsl_config, :relation, relation_loader())
      end

      defoverridable query_builder: 0,
                     filter_parser: 0,
                     pagination_handler: 0,
                     tenant_resolver: 0,
                     hook_runner: 0,
                     relation_loader: 0,
                     maybe_load: 2,
                     load_async: 2,
                     load_async: 3,
                     load_total: 1,
                     in_view?: 2,
                     rows_in_view: 2,
                     rows_in_window: 2,
                     read_query: 1,
                     refresh_total: 1,
                     fill_page: 1,
                     count_filters: 1,
                     load_filter_counts: 1,
                     handle_async: 3,
                     reload: 2,
                     load_more: 2,
                     read_tenant: 1,
                     load_earlier: 2,
                     load_group: 3,
                     apply_filters: 3,
                     apply_sort: 3,
                     set_sort: 4,
                     apply_archive_status: 3
    end
  end
end

defmodule MishkaGervaz.Table.Web.DataLoader.Default do
  @moduledoc false
  use MishkaGervaz.Table.Web.DataLoader
end
