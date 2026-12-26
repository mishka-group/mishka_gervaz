defmodule MishkaGervaz.Table.Web.State do
  @dialyzer :no_opaque

  @moduledoc """
  Single state struct for MishkaGervaz table.

  All table state is held in this struct rather than in separate assigns.

  ## State shape

  State is split into two parts:
  - `static` - Configuration that never changes (same reference for O(1) comparison)
  - Dynamic fields - User interaction state that triggers re-renders

  This separation allows LiveView to skip re-rendering static parts (columns, filters, etc.)
  when only dynamic state (page, filter_values, etc.) changes.

  The state holds no rows. A load's rows reach the page through the table's stream, and
  `records_result` is the `Phoenix.LiveView.AsyncResult` of the last load: `%{page: page,
  empty?: boolean}` of the load that started the list once it succeeds, which Load more and Load
  earlier keep, failed with the error once a load fails. Only a table with
  `keep_loaded_records true` keeps its loaded rows, in `loaded_records`. `after_keyset` is the keyset
  of the last row a load read, the one string Load more reads after when the read action allows
  keyset pagination. On a read action without keyset, Load more on a table that keeps no rows
  reads from `next_offset` instead: the end of the rows the view shows, one less for each row taken
  out of the list. `removed_ids` holds the ids of the rows the view took out itself until their own
  realtime removal arrives, so each is counted once. `shown_ids` holds the ids of the rows the view
  shows: the rows the loads read, the rows that arrive or move into the list over realtime or from a
  row action, less the rows taken out. The footer counts them (`MishkaGervaz.Table.Templates.Shared.table_counts/1`),
  so a row that comes in is counted once, and a row read again by Load more is not counted twice.
  `freed` counts the rows shown that were taken out since the last load: the places a numbered page
  fills with the rows after it (`MishkaGervaz.Table.Web.DataLoader.fill_page/1`).

  `groups` holds what each group's Load more has read, by the group's name, for a template that
  draws its rows in groups, such as the columns of a board (`"load_more_group"`,
  `MishkaGervaz.Table.Web.DataLoader.load_group/3`): the rows it added (`rows`), whether the group
  has more (`more?`) and the read that runs now (`reading`). A load that starts the list afresh
  empties it.

  `filter_counts` holds, by filter name, the count of rows behind each option of the table's
  counted filters (`:tabs`, and any filter with a `counts` function), keyed by the option's value as text and `""` for its All option, read after
  each load by `MishkaGervaz.Table.Web.DataLoader.count_filters/1`; a filter not yet counted has
  no entry.

  `hidden_ids` holds the rows marked by hand (`marked_ids/1`), picked ones or, with select all,
  unpicked ones, that the table's read no longer finds, such as rows a search hides. A bulk action reaches only the rows the read finds, so the bulk bar counts
  the picked rows without them and says how many the filters hide. A load that starts the list
  afresh while rows are marked finds them in one read of their ids.

  `page` is the last page the view shows, the one the URL holds. `first_page` is the first: a
  `:load_more` or `:infinite` table opened at page N, as a reload after Load more opens it, shows
  page N alone, and Load earlier reads the page before it, one page a click, after the keyset of
  the first row shown, `before_keyset`. A table that keeps its rows reads from the first page, so
  its `first_page` is 1.

  ## Sub-builders

  State initialization is composed of sub-builders that can be overridden:

  - `ColumnBuilder` - Builds columns from DSL and resource
  - `FilterBuilder` - Builds filters from DSL and resource
  - `ActionBuilder` - Builds row/bulk actions
  - `Presentation` - Resolves UI adapter and templates
  - `UrlSync` - Handles URL state synchronization
  - `Access` - Handles access control

  ## User Override

  Override the entire state module:

      defmodule MyApp.Table.State do
        use MishkaGervaz.Table.Web.State

        def init(id, resource, user) do
          state = super(id, resource, user)
          %{state | custom_field: :value}
        end
      end

  Override specific sub-builders:

      defmodule MyApp.Table.State do
        use MishkaGervaz.Table.Web.State,
          column: MyApp.Table.ColumnBuilder,
          filter: MyApp.Table.FilterBuilder
      end

  Or override via DSL:

      mishka_gervaz do
        table do
          state do
            column MyApp.Table.ColumnBuilder
            filter MyApp.Table.FilterBuilder
          end
        end
      end

  Override entire state module via DSL:

      mishka_gervaz do
        table do
          state module: MyApp.Table.CustomState
        end
      end

  ## Helper Functions

  Helper functions are available in `MishkaGervaz.Table.Web.State.Helpers` and can be
  used when overriding state functions:

      defmodule MyApp.Table.State do
        use MishkaGervaz.Table.Web.State
        alias MishkaGervaz.Table.Web.State.Helpers, as: StateHelpers

        def hydrate_relation_filter_labels(state) do
          # Use helpers in your override
          StateHelpers.hydrate_filter(filter, acc, state)
        end
      end

  See `MishkaGervaz.Table.Web.State.Helpers`,
  `MishkaGervaz.Table.Web.State.ColumnBuilder`,
  `MishkaGervaz.Table.Web.State.FilterBuilder`,
  `MishkaGervaz.Table.Web.State.ActionBuilder`,
  `MishkaGervaz.Table.Web.State.Presentation`,
  `MishkaGervaz.Table.Web.State.UrlSync`,
  `MishkaGervaz.Table.Web.State.Access`,
  `MishkaGervaz.Table.Web.AutoState`,
  `MishkaGervaz.Table.Web.Refresh`,
  `MishkaGervaz.Table.Web.UrlSync`.
  """

  defmodule Static do
    @moduledoc """
    Static table configuration that never changes after initialization.

    Stored as a separate struct so LiveView can skip re-rendering when only
    dynamic state changes. The reference to this struct stays the same across
    all state updates, enabling O(1) equality comparison.
    """

    defstruct [
      :id,
      :resource,
      :stream_name,
      :config,
      :columns,
      :filters,
      :row_actions,
      :row_action_dropdowns,
      :row_actions_layout,
      :bulk_actions,
      :ui_adapter,
      :ui_adapter_opts,
      :switchable_templates,
      :template_options,
      :features,
      :filter_groups,
      :filter_mode,
      :pagination_ui,
      :theme,
      :sortable_columns,
      :sort_field_map,
      :hooks,
      :url_sync_config,
      :page_size,
      :page_size_options,
      :max_page_size,
      :header,
      :footer,
      :notices,
      :keep_loaded_records,
      :read_in_process,
      :view
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            resource: module(),
            stream_name: atom(),
            config: map(),
            columns: list(map()),
            filters: list(map()),
            row_actions: list(map()),
            row_action_dropdowns: list(map()),
            row_actions_layout: map() | nil,
            bulk_actions: list(map()),
            ui_adapter: module(),
            ui_adapter_opts: keyword(),
            switchable_templates: list(module()),
            template_options: keyword(),
            features: list(atom()),
            filter_groups: list(map()),
            filter_mode: atom(),
            pagination_ui: struct(),
            theme: map() | nil,
            sortable_columns: list(atom()),
            sort_field_map: %{atom() => [atom()]},
            hooks: map(),
            url_sync_config: map() | nil,
            keep_loaded_records: boolean(),
            read_in_process: boolean(),
            page_size: pos_integer() | nil,
            page_size_options: [pos_integer()] | nil,
            max_page_size: pos_integer() | nil,
            header: map() | nil,
            footer: map() | nil,
            notices: list(map()),
            view: atom() | nil
          }
  end

  defstruct [
    :static,
    :current_user,
    :master_user?,
    :preload_aliases,
    :supports_archive,
    :template,
    :loading,
    :loading_type,
    :has_initial_data?,
    :records_result,
    :page,
    :has_more?,
    :total_count,
    :total_pages,
    :filter_values,
    :sort_fields,
    :archive_status,
    :relation_filter_state,
    :filter_counts,
    :selected_ids,
    :excluded_ids,
    :hidden_ids,
    :select_all?,
    :expanded_id,
    :expanded_data,
    :path_params,
    :fixed_filters,
    :base_path,
    :preserved_params,
    :saved_active_state,
    :saved_archived_state,
    :current_page_size,
    :dismissed_notices,
    :loaded_records,
    :next_offset,
    :removed_ids,
    :shown_ids,
    :freed,
    :after_keyset,
    :before_keyset,
    :first_page,
    :groups,
    picks: MishkaGervaz.LatePicks.none()
  ]

  @type loading_status :: :initial | :loading | :loaded | :error
  @type loading_type :: :initial | :reset | :more | :earlier
  @type archive_status :: :active | :archived

  @type t :: %__MODULE__{
          static: Static.t(),
          current_user: map() | nil,
          master_user?: boolean(),
          preload_aliases: %{atom() => atom()},
          supports_archive: boolean(),
          template: module(),
          loading: loading_status(),
          loading_type: loading_type(),
          has_initial_data?: boolean(),
          records_result: %Phoenix.LiveView.AsyncResult{},
          page: integer(),
          has_more?: boolean(),
          total_count: integer() | nil,
          total_pages: integer() | nil,
          filter_values: map(),
          sort_fields: list({atom(), :asc | :desc}),
          archive_status: archive_status(),
          relation_filter_state: %{atom() => map()},
          filter_counts: %{atom() => %{String.t() => term()}},
          selected_ids: MapSet.t(any()),
          excluded_ids: MapSet.t(any()),
          hidden_ids: MapSet.t(any()),
          select_all?: boolean(),
          expanded_id: String.t() | nil,
          expanded_data: struct() | nil,
          path_params: map(),
          fixed_filters: map(),
          base_path: String.t() | nil,
          preserved_params: map(),
          saved_active_state: map() | nil,
          saved_archived_state: map() | nil,
          current_page_size: pos_integer() | nil,
          dismissed_notices: MapSet.t(),
          loaded_records: list(),
          next_offset: non_neg_integer(),
          removed_ids: MapSet.t(),
          shown_ids: MapSet.t(),
          freed: non_neg_integer(),
          after_keyset: String.t() | nil,
          before_keyset: String.t() | nil,
          first_page: pos_integer(),
          groups: %{String.t() => group()},
          picks: MishkaGervaz.LatePicks.t()
        }

  @typedoc """
  What a group's Load more (`"load_more_group"`) has read: the rows it added, whether the group
  has more to read, and the read that runs now, if any.
  """
  @type group :: %{rows: non_neg_integer(), more?: boolean(), reading: integer() | nil}

  @spec init(String.t(), module(), map() | nil) :: t()
  defdelegate init(id, resource, current_user), to: __MODULE__.Default

  @spec default_init(String.t(), module(), map() | nil) :: t()
  defdelegate default_init(id, resource, current_user), to: __MODULE__.Default

  @spec update(t(), keyword() | map()) :: t()
  defdelegate update(state, updates), to: __MODULE__.Default

  @spec apply_url_state(t(), map() | nil) :: t()
  defdelegate apply_url_state(state, url_state), to: __MODULE__.Default

  @doc "Hydrate relation filter state with labels for selected values from URL"
  @spec hydrate_relation_filter_labels(t()) :: t()
  defdelegate hydrate_relation_filter_labels(state), to: __MODULE__.Default

  @spec bidirectional_url_sync?(t()) :: boolean()
  defdelegate bidirectional_url_sync?(state), to: __MODULE__.Default

  @spec switch_template(t(), atom()) :: {:ok, t()} | {:error, :template_not_allowed}
  @doc """
  Applies a mount's own presentation choices over the resource's — see the `__using__` version.
  """
  defdelegate apply_presentation(state, assigns), to: __MODULE__.Default

  @spec apply_view(t(), atom() | nil) :: t()
  @doc """
  Draws the named view of the resource's table instead of the table's own columns — see the
  `__using__` version.
  """
  defdelegate apply_view(state, view), to: __MODULE__.Default

  defdelegate switch_template(state, template), to: __MODULE__.Default

  @spec template_switching_enabled?(t()) :: boolean()
  defdelegate template_switching_enabled?(state), to: __MODULE__.Default

  @spec can_modify_record?(t(), map()) :: boolean()
  defdelegate can_modify_record?(state, record), to: __MODULE__.Default

  @spec record_visible?(t(), map()) :: boolean()
  defdelegate record_visible?(state, record), to: __MODULE__.Default

  @spec get_action(t(), atom()) :: atom()
  defdelegate get_action(state, action_type), to: __MODULE__.Default

  @spec get_preloads(t()) :: list(atom())
  defdelegate get_preloads(state), to: __MODULE__.Default

  @doc """
  The filter values the reader set: `filter_values` without the ones the mount fixed
  (`fixed_filters`, `MishkaGervaz.Table.Web.Live`'s `fixed_filters` assign). A table draws
  "Clear filters" and says its `filtered_message` only when this holds a value.
  """
  @spec reader_filter_values(t() | map()) :: map()
  def reader_filter_values(%{filter_values: values} = state) when is_map(values),
    do: Map.drop(values, Map.keys(Map.get(state, :fixed_filters) || %{}))

  def reader_filter_values(_state), do: %{}

  @doc """
  Whether the table knows how many rows its read finds: it counts them, or it has read every one.
  """
  @spec total_known?(map()) :: boolean()
  def total_known?(%{total_count: total, total_pages: pages})
      when is_integer(total) and is_integer(pages),
      do: true

  def total_known?(%{total_count: total, has_more?: false}) when is_integer(total), do: true
  def total_known?(_state), do: false

  @doc """
  The ids of the rows a reader marked by hand: the picked ones, `selected_ids`, or with select all
  the unpicked ones, `excluded_ids`.
  """
  @spec marked_ids(map()) :: MapSet.t()
  def marked_ids(%{select_all?: true, excluded_ids: excluded}), do: excluded
  def marked_ids(%{selected_ids: selected}), do: selected

  @doc """
  Whether the table's read finds no row at all, so its "Select all" box has nothing to pick.

  A list still loading for the first time, or one with rows left to load, is not known to be empty.
  """
  @spec nothing_to_select?(map()) :: boolean()
  def nothing_to_select?(%{total_count: 0} = state), do: total_known?(state)
  def nothing_to_select?(_state), do: false

  @doc """
  Takes "select all" off a table that has no row, as when a search finds none or the last row
  leaves, so a row that comes later is not picked by itself. Any other state is returned as it is.
  """
  @spec settle_select_all(state) :: state when state: map()
  def settle_select_all(%{select_all?: true} = state) do
    if nothing_to_select?(state),
      do: %{state | select_all?: false, excluded_ids: MapSet.new()},
      else: state
  end

  def settle_select_all(state), do: state

  defmacro __using__(opts) do
    quote bind_quoted: [opts: opts] do
      alias MishkaGervaz.Table.Web.State
      alias MishkaGervaz.Table.Web.State.Static
      alias MishkaGervaz.Table.Web.State.Helpers, as: StateHelpers
      alias MishkaGervaz.Resource.Info.Table, as: Info
      alias Phoenix.LiveView.AsyncResult

      @__column_builder__ Keyword.get(
                            opts,
                            :column,
                            MishkaGervaz.Table.Web.State.ColumnBuilder.Default
                          )
      @__filter_builder__ Keyword.get(
                            opts,
                            :filter,
                            MishkaGervaz.Table.Web.State.FilterBuilder.Default
                          )
      @__action_builder__ Keyword.get(
                            opts,
                            :action,
                            MishkaGervaz.Table.Web.State.ActionBuilder.Default
                          )
      @__presentation__ Keyword.get(
                          opts,
                          :presentation,
                          MishkaGervaz.Table.Web.State.Presentation.Default
                        )
      @__url_sync__ Keyword.get(
                      opts,
                      :url_sync,
                      MishkaGervaz.Table.Web.State.UrlSync.Default
                    )
      @__access__ Keyword.get(
                    opts,
                    :access,
                    MishkaGervaz.Table.Web.State.Access.Default
                  )

      @spec column_builder() :: module()
      def column_builder, do: @__column_builder__

      @spec filter_builder() :: module()
      def filter_builder, do: @__filter_builder__

      @spec action_builder() :: module()
      def action_builder, do: @__action_builder__

      @spec presentation() :: module()
      def presentation, do: @__presentation__

      @spec url_sync() :: module()
      def url_sync, do: @__url_sync__

      @spec access() :: module()
      def access, do: @__access__

      @spec init(String.t(), module(), map() | nil) :: State.t()
      def init(id, resource, current_user) do
        dsl_state = Info.state(resource)

        case Map.get(dsl_state, :module) do
          nil ->
            do_init(id, resource, current_user, dsl_state)

          custom_module ->
            custom_module.init(id, resource, current_user)
        end
      end

      @spec default_init(String.t(), module(), map() | nil) :: State.t()
      def default_init(id, resource, current_user) do
        dsl_state = Info.state(resource) |> Map.delete(:module)
        do_init(id, resource, current_user, dsl_state)
      end

      @spec do_init(String.t(), module(), map() | nil, map()) :: State.t()
      defp do_init(id, resource, current_user, dsl_state) do
        config = Info.config(resource)

        column_mod = Map.get(dsl_state, :column, column_builder())
        filter_mod = Map.get(dsl_state, :filter, filter_builder())
        action_mod = Map.get(dsl_state, :action, action_builder())
        presentation_mod = Map.get(dsl_state, :presentation, presentation())
        access_mod = Map.get(dsl_state, :access, access())

        master_user? = access_mod.master_user?(current_user)
        preload_aliases = Info.preload_aliases(resource, master_user?)
        columns = column_mod.build(config, resource)
        filters = filter_mod.build(config, resource, current_user)

        base_stream_name =
          Info.stream_name(resource) || StateHelpers.generate_stream_name(resource)

        stream_name = :"#{id}_#{base_stream_name}"
        template = presentation_mod.resolve_template(config)

        static = %Static{
          id: id,
          resource: resource,
          stream_name: stream_name,
          config: config,
          columns: columns,
          filters: filters,
          row_actions: action_mod.build_row_actions(config),
          row_action_dropdowns: action_mod.build_row_action_dropdowns(config),
          row_actions_layout: action_mod.build_row_actions_layout(config),
          bulk_actions: action_mod.build_bulk_actions(config),
          ui_adapter: presentation_mod.resolve_ui_adapter(config),
          ui_adapter_opts: presentation_mod.get_ui_adapter_opts(config),
          switchable_templates: presentation_mod.get_switchable_templates(config),
          template_options: presentation_mod.get_template_options(config),
          features: StateHelpers.get_features(config, template),
          filter_groups: StateHelpers.get_filter_groups(config),
          filter_mode: StateHelpers.get_filter_mode(config),
          pagination_ui: StateHelpers.get_pagination_ui(config),
          theme: get_in(config, [:presentation, :theme]),
          sortable_columns: StateHelpers.get_sortable_columns(columns),
          sort_field_map: StateHelpers.build_sort_field_map(columns),
          hooks: action_mod.build_hooks(config),
          url_sync_config: get_in(config, [:url_sync]),
          page_size: StateHelpers.get_page_size(config),
          page_size_options: StateHelpers.get_page_size_options(config),
          max_page_size: StateHelpers.get_max_page_size(config),
          header: StateHelpers.get_layout_header(config),
          footer: StateHelpers.get_layout_footer(config),
          notices: StateHelpers.get_layout_notices(config),
          keep_loaded_records: get_in(config, [:presentation, :keep_loaded_records]) == true,
          read_in_process: get_in(config, [:source, :read_in_process]) == true
        }

        state = %State{
          static: static,
          current_user: current_user,
          master_user?: master_user?,
          preload_aliases: preload_aliases,
          supports_archive: StateHelpers.get_supports_archive(config, master_user?),
          template: template,
          loading: :initial,
          loading_type: :initial,
          has_initial_data?: false,
          records_result: AsyncResult.loading(),
          page: 1,
          has_more?: false,
          total_count: nil,
          total_pages: nil,
          filter_values: filter_mod.build_initial_values(filters),
          sort_fields: StateHelpers.get_default_sort(config, columns),
          archive_status: :active,
          relation_filter_state: %{},
          filter_counts: %{},
          selected_ids: MapSet.new(),
          excluded_ids: MapSet.new(),
          hidden_ids: MapSet.new(),
          select_all?: false,
          expanded_id: nil,
          expanded_data: nil,
          path_params: %{},
          fixed_filters: %{},
          base_path: nil,
          preserved_params: %{},
          saved_active_state: nil,
          saved_archived_state: nil,
          current_page_size: nil,
          dismissed_notices: MapSet.new(),
          loaded_records: [],
          next_offset: 0,
          removed_ids: MapSet.new(),
          shown_ids: MapSet.new(),
          freed: 0,
          after_keyset: nil,
          before_keyset: nil,
          first_page: 1,
          groups: %{}
        }

        with_state_options(state)
      end

      @spec with_state_options(State.t()) :: State.t()
      defp with_state_options(%State{static: static} = state) do
        filters =
          static.filters
          |> Enum.map(
            &MishkaGervaz.Table.Web.State.FilterBuilder.resolve_state_options(&1, state)
          )
          |> Enum.map(&StateHelpers.load_static_options(&1, state))

        %{state | static: %{static | filters: filters}}
      end

      @spec update(State.t(), keyword() | map()) :: State.t()
      def update(%State{} = state, updates), do: struct(state, updates)

      @spec apply_url_state(State.t(), map() | nil) :: State.t()
      def apply_url_state(%State{static: %{resource: resource}} = state, url_state) do
        StateHelpers.resolve_url_sync(resource, url_sync()).apply_url_state(state, url_state)
      end

      @doc """
      Hydrates relation filter state with human-readable labels for selected values.

      When state is restored from URL (e.g., `?author_id=abc-123`), we only have IDs.
      This function queries the database to resolve those IDs to `{label, value}` tuples
      so the UI can display proper labels (e.g., "John Smith") instead of raw UUIDs.

      Uses the DSL-configured RelationLoader module for database queries.

      ## Example

          # Before: filter_values has IDs but no labels
          state.filter_values = %{author_id: "abc-123"}
          state.relation_filter_state = %{}

          # After: relation_filter_state has resolved labels
          state.relation_filter_state = %{
            author_id: %{
              selected_options: [{"John Smith", "abc-123"}],
              options: [],
              has_more?: false,
              page: 1
            }
          }
      """
      @spec hydrate_relation_filter_labels(State.t()) :: State.t()
      def hydrate_relation_filter_labels(%State{} = state) do
        new_relation_filter_state =
          state.static.filters
          |> List.wrap()
          |> Enum.filter(&(&1.type == :relation))
          |> Enum.reduce(
            state.relation_filter_state || %{},
            &StateHelpers.hydrate_filter(&1, &2, state)
          )

        %{state | relation_filter_state: new_relation_filter_state}
      end

      @spec bidirectional_url_sync?(State.t()) :: boolean()
      def bidirectional_url_sync?(%State{static: %{resource: resource}} = state) do
        StateHelpers.resolve_url_sync(resource, url_sync()).bidirectional?(state)
      end

      @doc """
      Applies one mount's own presentation choices over the ones the resource declared.

      Five keys, all optional and all ignored when absent, so a mount that passes none is left
      unchanged:

        * `:template` — the template this mount starts with. A module, or the `name/0` of one the
          resource already knows.
        * `:switchable_templates` — what the switcher offers on this mount. An empty list, or one
          entry, turns the switcher off here (`template_switching_enabled?/1` asks for more than
          one); the resource's own list is untouched everywhere else.
        * `:url_sync` — `false` stops this mount pushing its state into the address bar. The
          `url_state` it was given still applies, `path_params` included; only the patch back is
          dropped. Every other mount keeps the resource's own setting.
        * `:ui_adapter` — the UI adapter this mount draws with, in place of the resource's
          `presentation ui_adapter`: a module, `:tailwind` or `:dynamic`. One resource shared by
          several libraries can then take each library's look where that library mounts it.
        * `:ui_adapter_opts` — that adapter's options, in place of the resource's.

      Call this at init only, since the reader may switch templates afterwards.
      """
      @spec apply_presentation(State.t(), map()) :: State.t()
      def apply_presentation(state, assigns) when is_map(assigns) do
        state
        |> override_switchables(Map.get(assigns, :switchable_templates))
        |> override_template(Map.get(assigns, :template))
        |> override_url_sync(Map.get(assigns, :url_sync))
        |> override_ui_adapter(Map.get(assigns, :ui_adapter))
        |> override_ui_adapter_opts(Map.get(assigns, :ui_adapter_opts))
      end

      def apply_presentation(state, _assigns), do: state

      @doc """
      Draws the view `view` of the resource's table (`view :name do … end`) instead of the table's
      own columns: its columns, their order and default sort, its base filter on every read, and
      its own empty state in `config.empty_state` when it sets one, and its `show_total` in
      `pagination_ui` when it sets one. Everything else stays the table's. `nil` leaves the state as it is.

      Raises `ArgumentError` when the resource declares no view of that name. Call this at init,
      before the URL state is applied, so a sort from the address is checked against the view's
      columns.
      """
      @spec apply_view(State.t(), atom() | nil) :: State.t()
      def apply_view(state, nil), do: state

      def apply_view(%State{static: %{resource: resource} = static} = state, view)
          when is_atom(view) do
        case Info.view(resource, view) do
          nil ->
            raise ArgumentError,
                  "#{inspect(resource)} declares no table view #{inspect(view)}; its views are " <>
                    inspect(resource |> Info.views() |> Map.keys())

          %{columns: view_columns} = view_config ->
            config =
              static.config
              |> Map.put(:columns, view_columns)
              |> Map.put(:view, view)
              |> put_view_empty_state(view_config)

            column_mod = Map.get(Info.state(resource), :column, column_builder())
            columns = column_mod.build(config, resource)

            view_static = %{
              static
              | config: config,
                columns: columns,
                sortable_columns: StateHelpers.get_sortable_columns(columns),
                sort_field_map: StateHelpers.build_sort_field_map(columns),
                pagination_ui: view_pagination_ui(static.pagination_ui, view_config),
                view: view
            }

            %{
              state
              | static: view_static,
                sort_fields: StateHelpers.get_default_sort(config, columns)
            }
        end
      end

      defp put_view_empty_state(config, %{empty_state: %{} = empty_state}),
        do: Map.put(config, :empty_state, empty_state)

      defp put_view_empty_state(config, _view_keeps_the_tables), do: config

      defp view_pagination_ui(%{} = ui, %{show_total: show_total}) when is_boolean(show_total),
        do: %{ui | show_total: show_total}

      defp view_pagination_ui(ui, _view_keeps_the_tables), do: ui

      defp override_url_sync(%{static: %{url_sync_config: config} = static} = state, false)
           when is_map(config),
           do: %{state | static: %{static | url_sync_config: Map.put(config, :enabled, false)}}

      defp override_url_sync(state, _other), do: state

      defp override_ui_adapter(state, nil), do: state

      defp override_ui_adapter(%State{static: static} = state, adapter) when is_atom(adapter) do
        presentation_mod = Map.get(Info.state(static.resource), :presentation, presentation())
        ui_adapter = presentation_mod.resolve_ui_adapter(%{presentation: %{ui_adapter: adapter}})
        %{state | static: %{static | ui_adapter: ui_adapter}}
      end

      defp override_ui_adapter(state, _other), do: state

      defp override_ui_adapter_opts(%State{static: static} = state, opts) when is_list(opts),
        do: %{state | static: %{static | ui_adapter_opts: opts}}

      defp override_ui_adapter_opts(state, _other), do: state

      defp override_switchables(state, nil), do: state

      defp override_switchables(state, templates) when is_list(templates),
        do: %{state | static: %{state.static | switchable_templates: templates}}

      defp override_switchables(state, _other), do: state

      defp override_template(state, nil), do: state

      defp override_template(state, template) when is_atom(template) do
        cond do
          template_module?(template) -> %{state | template: template}
          found = by_name(state, template) -> %{state | template: found}
          true -> state
        end
      end

      defp override_template(state, _other), do: state

      defp template_module?(module),
        do: Code.ensure_loaded?(module) and function_exported?(module, :render, 1)

      defp by_name(%State{static: %{switchable_templates: templates}}, name) do
        Enum.find(templates, &(&1.name() == name))
      end

      @spec switch_template(State.t(), atom()) ::
              {:ok, State.t()} | {:error, :template_not_allowed}
      def switch_template(%State{static: %{switchable_templates: []}} = _state, _template) do
        {:error, :template_not_allowed}
      end

      def switch_template(
            %State{static: %{switchable_templates: templates}} = state,
            template_name
          )
          when is_atom(template_name) do
        Enum.find(templates, &(&1 == template_name or &1.name() == template_name))
        |> case do
          nil -> {:error, :template_not_allowed}
          template -> {:ok, %{state | template: template}}
        end
      end

      @spec template_switching_enabled?(State.t()) :: boolean()
      def template_switching_enabled?(%State{static: %{switchable_templates: templates}}) do
        length(templates) > 1
      end

      @spec can_modify_record?(State.t(), map()) :: boolean()
      def can_modify_record?(
            %State{static: %{resource: resource}, master_user?: master_user?, current_user: user},
            record
          ) do
        StateHelpers.resolve_access(resource, access()).can_modify_record?(
          master_user?,
          user,
          record
        )
      end

      @spec record_visible?(State.t(), map()) :: boolean()
      def record_visible?(
            %State{
              static: %{resource: resource, config: config},
              master_user?: master_user?,
              current_user: user
            },
            record
          ) do
        StateHelpers.resolve_access(resource, access()).record_visible?(
          master_user?,
          config,
          user,
          record
        )
      end

      @spec get_action(State.t(), atom()) :: atom()
      def get_action(
            %State{static: %{resource: resource}, master_user?: master_user?},
            action_type
          ) do
        StateHelpers.resolve_access(resource, access()).get_action(
          resource,
          action_type,
          master_user?
        )
      end

      @spec get_preloads(State.t()) :: list(atom())
      def get_preloads(%State{static: %{resource: resource} = static, master_user?: master_user?}) do
        access_mod = StateHelpers.resolve_access(resource, access())
        preloads = access_mod.get_preloads(resource, master_user?)

        StateHelpers.view_preloads(preloads, resource, Map.get(static, :view), master_user?)
      end

      defoverridable column_builder: 0,
                     filter_builder: 0,
                     action_builder: 0,
                     presentation: 0,
                     url_sync: 0,
                     access: 0,
                     init: 3,
                     default_init: 3,
                     update: 2,
                     apply_url_state: 2,
                     hydrate_relation_filter_labels: 1,
                     bidirectional_url_sync?: 1,
                     apply_presentation: 2,
                     apply_view: 2,
                     switch_template: 2,
                     template_switching_enabled?: 1,
                     can_modify_record?: 2,
                     record_visible?: 2,
                     get_action: 2,
                     get_preloads: 1
    end
  end
end

defmodule MishkaGervaz.Table.Web.State.Default do
  @moduledoc false
  @dialyzer :no_opaque
  use MishkaGervaz.Table.Web.State
end
