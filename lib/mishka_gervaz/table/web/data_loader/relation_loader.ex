defmodule MishkaGervaz.Table.Web.DataLoader.RelationLoader do
  @moduledoc """
  Handles paginated loading of relation filter options.

  Provides support for different loading modes:
  - `:static` - Load all options at once
  - `:load_more` - Initial page with load more capability
  - `:search` - Search with pagination (single select)
  - `:search_multi` - Search with pagination (multi select)

  ## A fixed list instead of a resource

  A `:relation` filter with no relationship or `resource` behind it that declares `options` — a
  list, or a zero-arity function returning one — is served from that list: loaded whole, searched by
  label or value in memory, and its selection read back from it. It is how a list the database does not hold as rows —
  the languages a site publishes — gets the searchable multi-select:

      filter :language, :relation do
        mode :search_multi
        options fn -> [{"EN", "en"}, {"AR", "ar"}] end
      end

  ## Usage

      # Load initial options
      {:ok, result} = RelationLoader.load_options(filter, state, page: 1)

      # Search options
      {:ok, result} = RelationLoader.search_options(filter, state, "search term", page: 1)

  ## Override

      defmodule MyApp.Table.RelationLoader do
        use MishkaGervaz.Table.Web.DataLoader.RelationLoader

        def load_options(filter, state, opts) do
          # Custom loading logic
          super(filter, state, opts)
        end
      end

  See `MishkaGervaz.Table.Web.DataLoader`,
  `MishkaGervaz.Table.Web.DataLoader.Helpers`,
  `MishkaGervaz.Table.Types.Filter.Relation`,
  and the sibling sub-builders `QueryBuilder`, `FilterParser`,
  `PaginationHandler`, `TenantResolver`, `HookRunner`.
  """

  require Ash.Query

  @type load_result :: %{
          options: list({String.t(), any()}),
          page: pos_integer(),
          has_more?: boolean(),
          total_count: pos_integer() | nil
        }

  @type filter :: map()
  @type state :: map()

  @callback load_options(filter(), state(), keyword()) :: {:ok, load_result()} | {:error, term()}
  @callback search_options(filter(), state(), String.t(), keyword()) ::
              {:ok, load_result()} | {:error, term()}
  @callback load_more_options(filter(), state(), keyword()) ::
              {:ok, load_result()} | {:error, term()}
  @callback resolve_selected(filter(), state(), list()) ::
              {:ok, list({String.t(), any()})} | {:error, term()}
  @callback load_with_selected(filter(), state(), list(), keyword()) ::
              {:ok, load_result()} | {:error, term()}

  @doc """
  The `include_nil` a page of options leads with: the filter's own on the first page of a list no
  typed search narrows, and none on a later page or while a search narrows it. The matches then
  come first, so Down and Enter after typing pick one of them, never the empty choice; clearing the
  search brings the empty choice back.
  """
  @spec nil_choice(map(), pos_integer(), {atom(), String.t() | nil} | String.t() | nil) ::
          boolean() | String.t()
  def nil_choice(filter, 1, {_search_field, term}), do: nil_choice(filter, 1, term)
  def nil_choice(filter, 1, term) when term in [nil, ""], do: filter[:include_nil]
  def nil_choice(_filter, _page, _search), do: false

  @doc false
  @spec get_nil_option(map()) :: list({String.t(), String.t()})
  def get_nil_option(%{include_nil: label}) when is_binary(label), do: [{label, "__nil__"}]
  def get_nil_option(%{include_nil: true}), do: [{"(None)", "__nil__"}]
  def get_nil_option(_), do: []

  @doc false
  @spec load_all_options(map(), map(), module(), atom() | (struct() -> String.t())) ::
          {:ok, map()} | {:error, term()}
  def load_all_options(filter, state, resource, display_field) do
    action = resolve_load_action(filter, state, resource)
    actor = state.current_user
    tenant = get_tenant(state)

    query =
      resource
      |> Ash.Query.new()
      |> maybe_apply_custom_load(filter, state)

    opts = [action: action, actor: actor, authorize?: false, page: false]
    opts = if tenant, do: Keyword.put(opts, :tenant, tenant), else: opts

    case Ash.read(query, opts) do
      {:ok, records} ->
        options = build_options(records, display_field, filter[:include_nil], state)
        {:ok, %{options: options, page: 1, has_more?: false, total_count: length(records)}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc false
  @spec load_paginated_options(
          map(),
          map(),
          module(),
          atom() | (struct() -> String.t()),
          pos_integer(),
          tuple() | nil
        ) :: {:ok, map()} | {:error, term()}
  def load_paginated_options(filter, state, resource, display_field, page, search) do
    actor = state.current_user
    tenant = get_tenant(state)
    page_size = filter[:page_size] || 20

    action = resolve_load_action(filter, state, resource)

    query =
      resource
      |> Ash.Query.new()
      |> maybe_apply_search(search)
      |> maybe_apply_custom_load(filter, state)

    page_opts = [limit: page_size + 1, offset: (page - 1) * page_size]

    opts = [action: action, actor: actor, authorize?: false, page: page_opts]
    opts = if tenant, do: Keyword.put(opts, :tenant, tenant), else: opts

    include_nil = nil_choice(filter, page, search)

    case Ash.read(query, opts) do
      {:ok, %{results: records} = page_result} ->
        has_more? = length(records) > page_size
        actual_records = if has_more?, do: Enum.take(records, page_size), else: records
        options = build_options(actual_records, display_field, include_nil, state)

        {:ok,
         %{
           options: options,
           page: page,
           has_more?: has_more?,
           total_count: Map.get(page_result, :count)
         }}

      {:ok, records} when is_list(records) ->
        has_more? = length(records) > page_size
        actual_records = if has_more?, do: Enum.take(records, page_size), else: records
        options = build_options(actual_records, display_field, include_nil, state)

        {:ok, %{options: options, page: page, has_more?: has_more?, total_count: nil}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc false
  @spec maybe_apply_search(Ash.Query.t(), tuple() | nil) :: Ash.Query.t()
  def maybe_apply_search(query, nil), do: query

  def maybe_apply_search(query, {field, term}) when is_binary(term) and term != "" do
    Ash.Query.filter(query, contains(^Ash.Expr.ref(field), ^Ash.CiString.new(term)))
  end

  def maybe_apply_search(query, _), do: query

  @doc false
  @spec maybe_apply_custom_load(Ash.Query.t(), map(), map()) :: Ash.Query.t()
  def maybe_apply_custom_load(query, %{load: load_fn} = filter, state)
      when is_function(load_fn, 2) do
    query
    |> load_fn.(state)
    |> maybe_apply_preloads(filter, state)
  end

  def maybe_apply_custom_load(query, filter, state) do
    maybe_apply_preloads(query, filter, state)
  end

  @doc false
  @spec maybe_apply_preloads(Ash.Query.t(), map(), map()) :: Ash.Query.t()
  def maybe_apply_preloads(query, %{preload: preload}, state) when is_struct(preload) do
    preloads = build_preloads(preload, state)
    if preloads == [], do: query, else: Ash.Query.load(query, preloads)
  end

  def maybe_apply_preloads(query, %{preload: [preload_struct | _]}, state)
      when is_struct(preload_struct) do
    preloads = build_preloads(preload_struct, state)
    if preloads == [], do: query, else: Ash.Query.load(query, preloads)
  end

  def maybe_apply_preloads(query, _, _), do: query

  @doc false
  @spec build_preloads(struct(), map()) :: list()
  def build_preloads(preload, state) do
    always = preload.always || []
    user_specific = if state.master_user?, do: preload.master, else: preload.tenant
    user_specific = user_specific || []

    (always ++ user_specific)
    |> List.flatten()
    |> Enum.uniq()
  end

  @doc false
  @spec build_preloads_list(map(), map()) :: list()
  def build_preloads_list(%{preload: preload}, state) when is_struct(preload) do
    build_preloads(preload, state)
  end

  def build_preloads_list(%{preload: [preload_struct | _]}, state)
      when is_struct(preload_struct) do
    build_preloads(preload_struct, state)
  end

  def build_preloads_list(_, _), do: []

  @doc false
  @spec build_options(
          list(struct()),
          atom() | (struct() -> String.t()) | (struct(), map() -> String.t()),
          boolean() | String.t() | nil,
          map()
        ) :: list({String.t(), String.t()})
  def build_options(records, display_field, include_nil, state) do
    base_options =
      Enum.map(records, fn record ->
        label = get_display_value(record, display_field, state)
        {label, to_string(record.id)}
      end)

    prepend_nil_option(base_options, include_nil)
  end

  @doc false
  @spec prepend_nil_option(list(), boolean() | String.t() | nil) :: list()
  def prepend_nil_option(options, nil), do: options
  def prepend_nil_option(options, false), do: options
  def prepend_nil_option(options, true), do: [{"(None)", "__nil__"} | options]

  def prepend_nil_option(options, label) when is_binary(label) do
    [{MishkaGervaz.Helpers.resolve_label(label), "__nil__"} | options]
  end

  @doc false
  @spec get_display_value(
          struct(),
          atom() | (struct() -> String.t()) | (struct(), map() -> String.t()),
          map()
        ) ::
          String.t()
  def get_display_value(record, display_field, state) do
    MishkaGervaz.Helpers.resolve_label(record, display_field, state)
  end

  @doc """
  The filter's own option list, normalized to `{label, value}` — or `nil` when a relationship or a
  `resource` supplies its options. A relation filter's `options` alone says nothing: the table fills
  it with the options it loaded from the relationship.
  """
  @spec static_options(map(), map()) :: list({String.t(), any()}) | nil
  def static_options(filter, state) do
    table_resource = get_in(state, [Access.key(:static, %{}), Access.key(:resource)])

    case MishkaGervaz.Helpers.relation_target_resource(filter, table_resource) do
      nil -> own_options(filter)
      _resource -> nil
    end
  end

  defp own_options(%{options: options}) when is_function(options, 0),
    do: own_options(%{options: options.()})

  defp own_options(%{options: options}) when is_list(options) do
    Enum.map(options, fn
      {label, value} -> {to_string(label), value}
      [label: label, value: value] -> {to_string(label), value}
      value -> {to_string(value), value}
    end)
  end

  defp own_options(_filter), do: nil

  @doc """
  A page of a static option list: all of it, led by the filter's `include_nil` choice, or the
  options whose label or value contains `term` as a person sees them
  (`MishkaGervaz.Helpers.search_text/1`), with no empty choice before them.
  """
  @spec static_page(map(), list({String.t(), any()}), String.t() | nil) :: map()
  def static_page(filter, options, term) when term in [nil, ""] do
    %{
      options: get_nil_option(filter) ++ options,
      page: 1,
      has_more?: false,
      total_count: length(options)
    }
  end

  def static_page(_filter, options, term) do
    term = MishkaGervaz.Helpers.search_text(term)
    matching = Enum.filter(options, &static_match?(&1, term))
    %{options: matching, page: 1, has_more?: false, total_count: length(matching)}
  end

  defp static_match?({label, value}, term),
    do:
      String.contains?(MishkaGervaz.Helpers.search_text(label), term) or
        String.contains?(MishkaGervaz.Helpers.search_text(value), term)

  @doc false
  @spec resolve_resource(map(), map()) :: module()
  def resolve_resource(%{resource: resource}, _state) when not is_nil(resource), do: resource

  def resolve_resource(%{name: name, source: source}, %{static: %{resource: table_resource}}) do
    field_name = source || name
    relationships = Ash.Resource.Info.relationships(table_resource)

    case Enum.find(relationships, &(&1.source_attribute == field_name)) do
      %{destination: dest} -> dest
      nil -> raise "Cannot resolve resource for filter #{name}"
    end
  end

  @doc false
  @spec resolve_display_field(map(), module()) ::
          atom() | (struct() -> String.t()) | (struct(), map() -> String.t())
  def resolve_display_field(%{display_field: field}, _resource)
      when is_function(field, 1) or is_function(field, 2) or
             (is_atom(field) and not is_nil(field)) do
    field
  end

  def resolve_display_field(_filter, resource) do
    attrs = Ash.Resource.Info.attributes(resource)

    Enum.find_value([:name, :title, :label], :id, fn field ->
      if Enum.any?(attrs, &(&1.name == field)), do: field
    end)
  end

  @doc false
  @spec get_tenant(map()) :: any()
  def get_tenant(%{master_user?: true}), do: nil
  def get_tenant(%{current_user: user}), do: MishkaGervaz.Helpers.user_tenant(user)
  def get_tenant(_), do: nil

  @doc false
  @spec resolve_load_action(map(), map(), module()) :: atom()
  def resolve_load_action(
        %{load_action: {master_action, _tenant_action}},
        %{master_user?: true},
        _resource
      ) do
    master_action
  end

  def resolve_load_action(%{load_action: {_master_action, tenant_action}}, _state, _resource) do
    tenant_action
  end

  def resolve_load_action(%{load_action: :read}, %{master_user?: true}, resource) do
    actions = Ash.Resource.Info.actions(resource)

    cond do
      Enum.any?(actions, &(&1.name == :master_read)) -> :master_read
      Enum.any?(actions, &(&1.name == :read_any)) -> :read_any
      true -> :read
    end
  end

  def resolve_load_action(%{load_action: action}, _state, _resource)
      when is_atom(action) and not is_nil(action) do
    action
  end

  def resolve_load_action(_filter, %{master_user?: true}, resource) do
    actions = Ash.Resource.Info.actions(resource)

    cond do
      Enum.any?(actions, &(&1.name == :master_read)) -> :master_read
      Enum.any?(actions, &(&1.name == :read_any)) -> :read_any
      true -> :read
    end
  end

  def resolve_load_action(_filter, _state, _resource) do
    :read
  end

  defmacro __using__(_opts) do
    quote do
      @behaviour MishkaGervaz.Table.Web.DataLoader.RelationLoader
      require Ash.Query

      import MishkaGervaz.Table.Web.DataLoader.RelationLoader,
        only: [
          get_nil_option: 1,
          nil_choice: 3,
          load_all_options: 4,
          load_paginated_options: 6,
          maybe_apply_custom_load: 3,
          build_preloads_list: 2,
          get_display_value: 3,
          resolve_resource: 2,
          resolve_display_field: 2,
          get_tenant: 1,
          resolve_load_action: 3,
          static_options: 2,
          static_page: 3
        ]

      @impl true
      @spec load_options(map(), map(), keyword()) :: {:ok, map()} | {:error, term()}
      def load_options(filter, state, opts \\ []) do
        case static_options(filter, state) do
          nil ->
            page = Keyword.get(opts, :page, 1)
            resource = resolve_resource(filter, state)
            display_field = resolve_display_field(filter, resource)

            case filter.mode do
              :static -> load_all_options(filter, state, resource, display_field)
              _ -> load_paginated_options(filter, state, resource, display_field, page, nil)
            end

          options ->
            {:ok, static_page(filter, options, nil)}
        end
      end

      @impl true
      @spec search_options(map(), map(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
      def search_options(filter, state, search_term, opts \\ []) do
        case static_options(filter, state) do
          nil ->
            page = Keyword.get(opts, :page, 1)
            resource = resolve_resource(filter, state)
            display_field = resolve_display_field(filter, resource)

            search_field =
              cond do
                filter[:search_field] -> filter[:search_field]
                is_atom(display_field) -> display_field
                true -> :name
              end

            load_paginated_options(
              filter,
              state,
              resource,
              display_field,
              page,
              {search_field, search_term}
            )

          options ->
            {:ok, static_page(filter, options, search_term)}
        end
      end

      @impl true
      @spec load_more_options(map(), map(), keyword()) :: {:ok, map()} | {:error, term()}
      def load_more_options(filter, state, opts \\ []) do
        case static_options(filter, state) do
          nil ->
            page = Keyword.get(opts, :page, 1)
            resource = resolve_resource(filter, state)
            display_field = resolve_display_field(filter, resource)

            load_paginated_options(filter, state, resource, display_field, page, nil)

          _whole_list_already_loaded ->
            {:ok, %{options: [], page: 1, has_more?: false, total_count: 0}}
        end
      end

      @impl true
      @spec resolve_selected(map(), map(), list()) ::
              {:ok, list({String.t(), any()})} | {:error, term()}
      def resolve_selected(_filter, _state, []), do: {:ok, []}
      def resolve_selected(_filter, _state, nil), do: {:ok, []}

      def resolve_selected(filter, state, selected_ids) when is_list(selected_ids) do
        case static_options(filter, state) do
          nil ->
            resolve_selected_records(filter, state, selected_ids)

          options ->
            wanted = Enum.map(selected_ids, &to_string/1)

            {nil_selected, _real} =
              Enum.split_with(selected_ids, &(&1 == "__nil__" or &1 == :nil_value))

            nil_options = if nil_selected != [], do: get_nil_option(filter), else: []
            {:ok, nil_options ++ Enum.filter(options, &(to_string(elem(&1, 1)) in wanted))}
        end
      end

      defp resolve_selected_records(filter, state, selected_ids) do
        {nil_selected, real_ids} =
          Enum.split_with(selected_ids, &(&1 == "__nil__" or &1 == :nil_value))

        resource = resolve_resource(filter, state)
        display_field = resolve_display_field(filter, resource)
        action = resolve_load_action(filter, state, resource)
        actor = state.current_user
        tenant = get_tenant(state)

        nil_options = if nil_selected != [], do: get_nil_option(filter), else: []

        case real_ids do
          [] ->
            {:ok, nil_options}

          ids ->
            query =
              resource
              |> Ash.Query.new()
              |> Ash.Query.filter_input(%{id: %{in: ids}})
              |> maybe_apply_custom_load(filter, state)

            opts = [action: action, actor: actor, authorize?: false, page: false]
            opts = if tenant, do: Keyword.put(opts, :tenant, tenant), else: opts

            case Ash.read(query, opts) do
              {:ok, records} ->
                options =
                  Enum.map(records, fn record ->
                    {get_display_value(record, display_field, state), to_string(record.id)}
                  end)

                {:ok, nil_options ++ options}

              {:error, %Ash.Error.Invalid{errors: errors}} = error ->
                has_pagination_error =
                  Enum.any?(errors, fn
                    %Ash.Error.Invalid.PaginationRequired{} -> true
                    _ -> false
                  end)

                if has_pagination_error do
                  preloads = build_preloads_list(filter, state)
                  get_opts = [action: action, actor: actor, authorize?: false, load: preloads]
                  get_opts = if tenant, do: Keyword.put(get_opts, :tenant, tenant), else: get_opts

                  options =
                    ids
                    |> Enum.map(fn id ->
                      case Ash.get(resource, id, get_opts) do
                        {:ok, record} ->
                          {get_display_value(record, display_field, state), to_string(record.id)}

                        _ ->
                          nil
                      end
                    end)
                    |> Enum.reject(&is_nil/1)

                  {:ok, nil_options ++ options}
                else
                  error
                end

              {:error, reason} ->
                {:error, reason}
            end
        end
      end

      @impl true
      @spec load_with_selected(map(), map(), list(), keyword()) :: {:ok, map()} | {:error, term()}
      def load_with_selected(filter, state, selected_ids, opts \\ []) do
        with {:ok, selected_options} <- resolve_selected(filter, state, selected_ids),
             {:ok, result} <- load_options(filter, state, opts) do
          selected_values = Enum.map(selected_options, fn {_, v} -> v end)

          filtered_options =
            Enum.reject(result.options, fn {_, v} -> to_string(v) in selected_values end)

          merged_options = selected_options ++ filtered_options

          {:ok, %{result | options: merged_options}}
        end
      end

      defoverridable load_options: 2,
                     load_options: 3,
                     search_options: 3,
                     search_options: 4,
                     load_more_options: 2,
                     load_more_options: 3,
                     resolve_selected: 3,
                     load_with_selected: 3,
                     load_with_selected: 4
    end
  end
end

defmodule MishkaGervaz.Table.Web.DataLoader.RelationLoader.Default do
  @moduledoc false
  use MishkaGervaz.Table.Web.DataLoader.RelationLoader
end
