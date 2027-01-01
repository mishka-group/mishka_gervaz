defmodule MishkaGervaz.Table.Web.State.UrlSync do
  @moduledoc """
  Handles URL synchronization for table state.

  ## Overridable Functions

  - `apply_url_state/2` - Apply URL state to table state
  - `bidirectional?/1` - Check if bidirectional sync is enabled

  ## The template from the URL

  With `:template` in the table's `url_sync` params, the URL names the template the table shows,
  and the table opens in it when it is one of its `switchable_templates` (`apply_url_template/2`).
  A name it does not offer leaves the table in its own template.

  ## The archived view from the URL

  With `:archive_status` in the table's `url_sync` params, a URL that says `archived` opens the
  archived view, with the filters and the sort the URL names (`apply_url_archive_status/2`). Any
  other value, a table with no archive and, with `restricted true`, a reader who is no master open
  the active view. A page that owns its URL opens a view by handing `archive_status: :archived` or
  `:active` in its `url_state`; one that hands none, or `nil`, leaves the view as it is.

  ## The filters from the URL

  The table opens the filters the URL carries, over the `default` of each filter: a filter the URL
  names takes the URL's value, a filter with a `default` the URL does not name keeps its default,
  and a filter or search the URL no longer carries is dropped. Following a URL gives the filters a
  fresh load of that URL gives, so a patch that keeps a filter and drops the search (or drops one
  of two filters) clears what it dropped. A URL without any filter opens the table with none.
  The values the page fixed for its mount (`fixed_filters`) are kept whatever the URL says, over
  its own value for the same filter, so a table kept to one thing stays on it as the reader
  filters, searches and pages.
  The URL's search is the table's search filter, `:search`, or `:q` on a table whose search filter
  is named so (`apply_url_search/2`,
  `MishkaGervaz.Table.Web.State.Helpers.search_filter_name/1`).

  ## The page from the URL

  The table opens the URL's page when the database can read it: its offset, `(page - 1)` times
  the page size the table reads with, fits a signed 64-bit integer, the range Postgres takes for
  `OFFSET`. A table of 20 rows a page opens any page up to 461,168,601,842,738,791. A page past that
  opens page 1, as a URL without a page does. A page past the last row is opened, and shows no rows.
  The check is `MishkaGervaz.Table.Web.State.Helpers.readable_page/2`, which a `go_to_page` event
  passes through too.

  ## The sort from the URL

  The table sorts by the URL's fields that it sorts by itself: a sortable column's `sort_field` (or
  its name) or a field of its default sort, through
  `MishkaGervaz.Table.Web.State.Helpers.readable_sort/2`. Any other field, one the resource does not
  have or a column that is not sortable, is left out. A URL whose sort keeps no field opens the
  table's own sort, as a URL without a sort does, and a `:bidirectional` table writes the URL
  without it. So Back to a URL that names no sort puts the table in its own sort again. A table
  without `:sort` in its `params`, and a `url_state` with no `:query` (one decoded without its URL),
  keeps the sort it has.

  ## User Override

      defmodule MyApp.Table.UrlSync do
        use MishkaGervaz.Table.Web.State.UrlSync

        def apply_url_state(state, url_state) do
          state
          |> super(url_state)
          |> apply_custom_url_params(url_state)
        end
      end

  See `MishkaGervaz.Table.Web.State`,
  `MishkaGervaz.Table.Web.State.Helpers`,
  `MishkaGervaz.Table.Web.UrlSync` (the outer-LiveView URL bridge),
  and the sibling builders `ColumnBuilder`, `FilterBuilder`,
  `ActionBuilder`, `Presentation`, `Access`.
  """

  import MishkaGervaz.Helpers, only: [accessible?: 2, find_by_name: 2]

  import MishkaGervaz.Table.Web.State.Helpers,
    only: [
      get_default_sort: 2,
      readable_archive_status: 2,
      readable_page: 2,
      readable_sort: 2,
      resolve_filter_builder: 2,
      search_filter_name: 1
    ]

  alias MishkaGervaz.Table.Web.DataLoader.Helpers, as: DataLoaderHelpers

  @doc """
  Opens the view the URL asks for, `:archived` or `:active`, on its first page. The view it leaves
  keeps its filters, sort and picks, as the archive toggle does; the URL's own filters and sort are
  put over the opened one after this. A URL that says nothing of it leaves the view as it is.
  """
  @spec apply_url_archive_status(map(), map()) :: map()
  def apply_url_archive_status(
        %MishkaGervaz.Table.Web.State{archive_status: current} = state,
        %{archive_status: asked}
      )
      when not is_nil(asked) do
    case readable_archive_status(state, asked) do
      ^current -> state
      status -> %{DataLoaderHelpers.switch_archive_status(state, status) | page: 1}
    end
  end

  def apply_url_archive_status(state, _url_state), do: state

  @doc false
  @spec apply_url_filters(map(), map()) :: map()
  def apply_url_filters(state, %{filters: filters}) when filters != %{} do
    filter_values =
      state
      |> filter_defaults()
      |> Map.merge(validate_url_filters(filters, state))
      |> Map.merge(fixed(state))

    %{state | filter_values: filter_values}
  end

  def apply_url_filters(state, %{filters: _filters}) do
    %{state | filter_values: fixed(state), relation_filter_state: %{}}
  end

  def apply_url_filters(state, _), do: state

  # The values the table's filters open with, from their `default`, as its filter builder reads
  # them at init.
  defp filter_defaults(%{static: %{resource: resource, filters: filters}})
       when is_list(filters) do
    filter_mod =
      resolve_filter_builder(resource, MishkaGervaz.Table.Web.State.FilterBuilder.Default)

    filter_mod.build_initial_values(filters)
  end

  defp filter_defaults(_state), do: %{}

  # The values the page fixed for this mount (`fixed_filters`), which every URL keeps.
  defp fixed(state), do: Map.get(state, :fixed_filters) || %{}

  defp validate_url_filters(url_filters, state) do
    url_filters
    |> Enum.filter(fn {name, _value} ->
      case find_by_name(state.static.filters, name) do
        nil -> false
        %{visible: false} -> true
        filter -> accessible?(filter, state)
      end
    end)
    |> Map.new()
  end

  @doc false
  @spec apply_url_sort(map(), map()) :: map()
  def apply_url_sort(state, %{sort: sort} = url_state) when is_list(sort) do
    case readable_sort(state, sort) do
      [] -> own_sort(state, url_state)
      readable -> %{state | sort_fields: readable}
    end
  end

  def apply_url_sort(state, _), do: state

  # The sort the table opens with, for a URL that could have named another and names none.
  defp own_sort(%{static: %{url_sync_config: %{params: [_ | _] = params}} = static} = state, %{
         query: %{}
       }) do
    if :sort in params,
      do: %{state | sort_fields: get_default_sort(static.config, static.columns)},
      else: state
  end

  defp own_sort(state, _url_state), do: state

  @doc false
  @spec apply_url_page(map(), map()) :: map()
  def apply_url_page(state, %{page: page}) when is_integer(page) and page > 0 do
    %{state | page: readable_page(state, page)}
  end

  def apply_url_page(state, _), do: state

  @doc false
  @spec apply_url_search(map(), map()) :: map()
  def apply_url_search(state, %{search: search}) when is_binary(search) and search != "" do
    merged = Map.put(state.filter_values, search_filter_name(state), search)
    %{state | filter_values: merged}
  end

  def apply_url_search(state, _), do: state

  @doc false
  @spec apply_url_path(map(), map()) :: map()
  def apply_url_path(state, %{path: path}) when is_binary(path) do
    %{state | base_path: path}
  end

  def apply_url_path(state, _), do: state

  @doc false
  @spec apply_url_path_params(map(), map()) :: map()
  def apply_url_path_params(state, %{path_params: params})
      when is_map(params) and map_size(params) > 0 do
    %{state | path_params: params}
  end

  def apply_url_path_params(state, _), do: state

  @doc false
  @spec apply_url_preserved_params(map(), map()) :: map()
  def apply_url_preserved_params(state, %{preserved_params: params})
      when is_map(params) and map_size(params) > 0 do
    %{state | preserved_params: params}
  end

  def apply_url_preserved_params(state, _), do: state

  @doc """
  Opens the table in the template the URL names: one of its `switchable_templates`, by `name/0`
  or by module, as the template switcher does. A name the table does not offer leaves the
  template as it is.
  """
  @spec apply_url_template(map(), map()) :: map()
  def apply_url_template(%MishkaGervaz.Table.Web.State{} = state, %{template: template})
      when is_atom(template) and not is_nil(template) do
    case MishkaGervaz.Table.Web.State.switch_template(state, template) do
      {:ok, switched} -> switched
      {:error, _not_offered} -> state
    end
  end

  def apply_url_template(state, _url_state), do: state

  @doc false
  @spec apply_url_page_size(map(), map()) :: map()
  def apply_url_page_size(state, %{page_size: ps}) when is_integer(ps) and ps > 0 do
    max = state.static.max_page_size
    options = state.static.page_size_options
    clamped = if max, do: min(ps, max), else: ps

    effective =
      if options && clamped not in options do
        state.static.page_size
      else
        clamped
      end

    %{state | current_page_size: effective}
  end

  def apply_url_page_size(state, _), do: state

  @doc false
  defmacro __using__(_opts) do
    quote do
      import MishkaGervaz.Table.Web.State.UrlSync,
        only: [
          apply_url_archive_status: 2,
          apply_url_filters: 2,
          apply_url_sort: 2,
          apply_url_page: 2,
          apply_url_search: 2,
          apply_url_path: 2,
          apply_url_path_params: 2,
          apply_url_preserved_params: 2,
          apply_url_page_size: 2,
          apply_url_template: 2
        ]

      @doc """
      Applies URL state to table state.

      ## Parameters

        - `state` - The current table state map
        - `url_state` - The URL state map to apply (or nil)

      ## Returns

        - The updated table state with URL state applied
      """
      @spec apply_url_state(map(), nil) :: map()
      def apply_url_state(state, nil), do: state

      @spec apply_url_state(map(), map()) :: map()
      def apply_url_state(state, url_state) when is_map(url_state) do
        state
        |> apply_url_archive_status(url_state)
        |> apply_url_filters(url_state)
        |> apply_url_sort(url_state)
        |> apply_url_page_size(url_state)
        |> apply_url_page(url_state)
        |> apply_url_search(url_state)
        |> apply_url_path(url_state)
        |> apply_url_path_params(url_state)
        |> apply_url_preserved_params(url_state)
        |> apply_url_template(url_state)
      end

      @doc """
      Checks if bidirectional URL sync is enabled.

      ## Parameters

        - `state` - The table state map

      ## Returns

        - `true` if bidirectional sync is enabled, `false` otherwise
      """
      @spec bidirectional?(map()) :: boolean()
      def bidirectional?(%{static: %{url_sync_config: config}}) do
        config[:enabled] == true and config[:mode] == :bidirectional
      end

      @spec bidirectional?(term()) :: boolean()
      def bidirectional?(_), do: false

      defoverridable apply_url_state: 2, bidirectional?: 1
    end
  end
end

defmodule MishkaGervaz.Table.Web.State.UrlSync.Default do
  @moduledoc false
  use MishkaGervaz.Table.Web.State.UrlSync
end
