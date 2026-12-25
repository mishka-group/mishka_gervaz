defmodule MishkaGervaz.Form.Web.DataLoader.RelationLoader do
  @moduledoc """
  Loads options for relation/select fields in forms.

  Follows the same pattern as `MishkaGervaz.Table.Web.DataLoader.RelationLoader`.

  ## Modes

  - `:static` - Load all options at once (`page: false`)
  - `:load_more` - Paginated with load more button
  - `:search` - Search with pagination (single select)
  - `:search_multi` - Search with pagination (multi select)

  A field with no `resource` reads its own `options` (`field_options/2`): a `:relation` given
  `options`, or a `:select` in `:search` mode. In a paged mode they are searched in memory and
  shown a page at a time (`page_of/3`, 15 options when `page_size` is not set).

  ## Action Resolution

  For master users, tries `:master_read` → `:read_any` → `:read`.
  For tenant users, uses `:read` with the user's `site_id` as tenant.

  ## User Override

      defmodule MyApp.Form.RelationLoader do
        use MishkaGervaz.Form.Web.DataLoader.RelationLoader

        def load_options(field, state, opts) do
          super(field, state, opts)
        end
      end

  Top-level helpers (`load_all_options/4`, `load_paginated_options/6`,
  `build_options/4`, `prepend_nil_option/2`, `nil_choice/3`, `resolve_display_field/2`,
  `resolve_load_action/3`, `get_tenant/1`, `maybe_apply_search/2`,
  `maybe_apply_custom_load/3`, `read_selected/4`, `read_left_out/5`,
  `resolve_selected_fallback/7`) are public
  so user overrides can reuse them — they live outside the `__using__`
  macro to avoid per-consumer compile cost.

  See `MishkaGervaz.Form.Web.DataLoader`,
  `MishkaGervaz.Form.Web.DataLoader.Helpers`,
  `MishkaGervaz.Form.Web.State`, and the sibling sub-builders
  `RecordLoader`, `TenantResolver`, `HookRunner`. The table-side
  counterpart is `MishkaGervaz.Table.Web.DataLoader.RelationLoader`.
  """

  alias MishkaGervaz.Form.Web.State

  require Ash.Query

  @doc false
  def load_all_options(field, state, resource, display_field) do
    action = resolve_load_action(field, state, resource)
    actor = state.current_user
    tenant = get_tenant(state)
    load_fn = Map.get(field, :load)
    vf = Map.get(field, :value_field)

    query =
      resource
      |> Ash.Query.new()
      |> maybe_apply_custom_load(load_fn, state)

    opts = [action: action, actor: actor, authorize?: false, page: false]
    opts = if tenant, do: Keyword.put(opts, :tenant, tenant), else: opts

    case Ash.read(query, opts) do
      {:ok, records} ->
        options = build_options(records, display_field, field[:include_nil], vf, state)
        {:ok, options, false}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc false
  def load_paginated_options(field, state, resource, display_field, page, search) do
    action = resolve_load_action(field, state, resource)
    actor = state.current_user
    tenant = get_tenant(state)
    page_size = Map.get(field, :page_size) || 20
    load_fn = Map.get(field, :load)
    vf = Map.get(field, :value_field)

    query =
      resource
      |> Ash.Query.new()
      |> maybe_apply_search(search)
      |> maybe_apply_custom_load(load_fn, state)

    page_opts = [limit: page_size + 1, offset: (page - 1) * page_size]

    opts = [action: action, actor: actor, authorize?: false, page: page_opts]
    opts = if tenant, do: Keyword.put(opts, :tenant, tenant), else: opts

    include_nil = nil_choice(field, page, search)

    case Ash.read(query, opts) do
      {:ok, %{results: records}} ->
        has_more? = length(records) > page_size
        actual = if has_more?, do: Enum.take(records, page_size), else: records
        options = build_options(actual, display_field, include_nil, vf, state)
        {:ok, options, has_more?}

      {:ok, records} when is_list(records) ->
        has_more? = length(records) > page_size
        actual = if has_more?, do: Enum.take(records, page_size), else: records
        options = build_options(actual, display_field, include_nil, vf, state)
        {:ok, options, has_more?}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc false
  def build_options(
        records,
        display_field,
        include_nil \\ false,
        value_field \\ nil,
        state \\ nil
      ) do
    base =
      Enum.map(records, fn record ->
        {get_display_value(record, display_field, state), get_record_value(record, value_field)}
      end)

    prepend_nil_option(base, include_nil)
  end

  @doc """
  A resource-less field's own options: its list, its zero-arity function's list, or — for
  `fn state -> options end` — what the form state makes of them now. A bare value a function gives
  is its own label, `{"USD", "USD"}`, as a list's is.
  """
  @spec field_options(map(), map()) :: list()
  def field_options(%{options: options}, state) when is_function(options, 1),
    do: labelled(options.(state))

  def field_options(%{options: options}, _state),
    do: options |> MishkaGervaz.Helpers.resolve_translated_options() |> labelled()

  def field_options(_field, _state), do: []

  defp labelled(options) when is_list(options) do
    Enum.map(options, fn
      option when is_binary(option) or (is_atom(option) and not is_nil(option)) ->
        {to_string(option), option}

      option ->
        option
    end)
  end

  defp labelled(_options), do: []

  @doc """
  Whether a resource-less field's options are shown a page at a time: a field in `:search`,
  `:search_multi` or `:load_more` mode, a `:select` in `:search` mode among them. A `:static` one
  is drawn as a select that holds them all.
  """
  @spec paged?(map()) :: boolean()
  def paged?(field), do: Map.get(field, :mode) in [:search, :search_multi, :load_more]

  @doc """
  Page `page` (from 1) of a resource-less field's `options`: `{options, more?}`, `page_size`
  options (15 when not set) counted one by one, a group's options inside it, the group drawn again
  around those of it a page holds. A field that is not `paged?/1` gives them all.
  """
  @spec page_of(list(), map(), pos_integer()) :: {list(), boolean()}
  def page_of(options, field, page) do
    case paged?(field) do
      true ->
        size = Map.get(field, :page_size) || 15
        flat = Enum.flat_map(options, &leaves/1)
        shown = flat |> Enum.drop((page - 1) * size) |> Enum.take(size)
        {regroup(shown), length(flat) > page * size}

      false ->
        {options, false}
    end
  end

  defp leaves({group_label, opts}) when is_list(opts), do: Enum.map(opts, &{group_label, &1})
  defp leaves(option), do: [{nil, option}]

  defp regroup(leaves) do
    leaves
    |> Enum.chunk_by(&elem(&1, 0))
    |> Enum.flat_map(fn
      [{nil, _option} | _rest] = chunk -> Enum.map(chunk, &elem(&1, 1))
      [{group_label, _option} | _rest] = chunk -> [{group_label, Enum.map(chunk, &elem(&1, 1))}]
    end)
  end

  @doc """
  The options of the pages shown so far with the `more` of the next page after them: a group the
  page before ended in goes on with its options under the one heading.
  """
  @spec append_page(list(), list()) :: list()
  def append_page(shown, []), do: shown
  def append_page([], more), do: more

  def append_page(shown, [{group_label, opts} | rest] = more) when is_list(opts) do
    case List.last(shown) do
      {^group_label, held} when is_list(held) ->
        List.replace_at(shown, -1, {group_label, held ++ opts}) ++ rest

      _other ->
        shown ++ more
    end
  end

  def append_page(shown, more), do: shown ++ more

  @doc """
  The options whose label holds `search_term` as a person sees both
  (`MishkaGervaz.Helpers.search_text/1`). A group `{group_label, [options]}` is kept whole when
  its own label holds it, else with the options that do, and left out when none does.
  """
  @spec matching_options(list(), String.t()) :: list()
  def matching_options(options, search_term) do
    term = MishkaGervaz.Helpers.search_text(search_term)
    holds? = &String.contains?(MishkaGervaz.Helpers.search_text(&1), term)

    Enum.flat_map(options, fn
      {group_label, opts} when is_list(opts) ->
        kept =
          if holds?.(group_label),
            do: opts,
            else: Enum.filter(opts, fn {label, _} -> holds?.(label) end)

        if kept == [], do: [], else: [{group_label, kept}]

      {label, _value} = option ->
        if holds?.(label), do: [option], else: []
    end)
  end

  @doc """
  The options flattened, a grouped one labelled `"Group · Label"` as it reads once picked.
  """
  @spec flat_options(list()) :: list({String.t(), any()})
  def flat_options(options) do
    Enum.flat_map(options, fn
      {group_label, opts} when is_list(opts) ->
        for {label, value} <- opts, do: {"#{group_label} · #{label}", value}

      option ->
        [option]
    end)
  end

  @doc false
  def prepend_nil_option(options, nil), do: options
  def prepend_nil_option(options, false), do: options
  def prepend_nil_option(options, true), do: [{"(None)", "__nil__"} | options]

  def prepend_nil_option(options, label) when is_binary(label) do
    [{MishkaGervaz.Helpers.resolve_label(label), "__nil__"} | options]
  end

  def prepend_nil_option(options, label) when is_function(label, 0) do
    [{MishkaGervaz.Helpers.resolve_label(label), "__nil__"} | options]
  end

  @doc """
  The `include_nil` a page of options leads with: the field's own on the first page of a list no
  typed search narrows, and none on a later page or while a search narrows it. The matches then
  come first, so Down and Enter after typing pick one of them, never the empty choice; clearing the
  search brings the empty choice back.
  """
  @spec nil_choice(map(), pos_integer(), {atom(), String.t() | nil} | String.t() | nil) ::
          boolean() | String.t() | (-> String.t())
  def nil_choice(field, 1, {_search_field, term}), do: nil_choice(field, 1, term)
  def nil_choice(field, 1, term) when term in [nil, ""], do: field[:include_nil]
  def nil_choice(_field, _page, _search), do: false

  @doc false
  def get_record_value(record, nil), do: to_string(record.id)

  def get_record_value(record, field_name) when is_atom(field_name) do
    case Map.get(record, field_name) do
      nil -> to_string(record.id)
      val -> to_string(val)
    end
  end

  @doc """
  A record's option label, by its `display_field` as `MishkaGervaz.Helpers.resolve_label/3` reads it:
  an attribute, `fn record -> label end`, or `fn record, state -> label end` given the form state. An
  attribute the record leaves `nil` reads as the record's id.

      iex> MishkaGervaz.Form.Web.DataLoader.RelationLoader.get_display_value(
      ...>   %{id: "v-1", version_name: nil},
      ...>   :version_name
      ...> )
      "v-1"
  """
  @spec get_display_value(map(), atom() | function(), map() | nil) :: String.t()
  def get_display_value(record, display_field, state \\ nil)

  def get_display_value(record, display_field, state)
      when is_atom(display_field) or is_function(display_field, 1) or
             is_function(display_field, 2),
      do: MishkaGervaz.Helpers.resolve_label(record, display_field, state)

  def get_display_value(record, _display_field, _state), do: to_string(record.id)

  @doc false
  def resolve_display_field(%{display_field: field}, _resource)
      when is_function(field, 1) or is_function(field, 2) or
             (is_atom(field) and not is_nil(field)) do
    field
  end

  def resolve_display_field(_field, resource)
      when is_atom(resource) and not is_nil(resource) do
    attrs = Ash.Resource.Info.attributes(resource)

    Enum.find_value([:name, :title, :label], :id, fn name ->
      if Enum.any?(attrs, &(&1.name == name)), do: name
    end)
  rescue
    _ -> :name
  end

  def resolve_display_field(_, _), do: :name

  @doc false
  @spec maybe_apply_search(Ash.Query.t(), tuple() | nil) :: Ash.Query.t()
  def maybe_apply_search(query, nil), do: query

  def maybe_apply_search(query, {field, term}) when is_binary(term) and term != "" do
    Ash.Query.filter(query, contains(^Ash.Expr.ref(field), ^Ash.CiString.new(term)))
  end

  def maybe_apply_search(query, _), do: query

  @doc false
  def maybe_apply_custom_load(query, nil, _state), do: query

  def maybe_apply_custom_load(query, load_fn, state) when is_function(load_fn, 2) do
    load_fn.(query, state)
  end

  def maybe_apply_custom_load(query, _load_fn, _state), do: query

  @doc false
  @spec read_selected(map(), State.t(), list(String.t()), function() | nil) ::
          {:ok, list({String.t(), String.t()})} | {:error, term()}
  def read_selected(field, state, selected_ids, load_fn) do
    resource = Map.get(field, :resource)
    display_field = resolve_display_field(field, resource)
    vf = Map.get(field, :value_field)
    action = resolve_load_action(field, state, resource)
    tenant = get_tenant(state)

    query =
      resource
      |> Ash.Query.new()
      |> Ash.Query.filter_input(%{(vf || :id) => %{in: selected_ids}})
      |> maybe_apply_custom_load(load_fn, state)

    opts = [action: action, actor: state.current_user, authorize?: false, page: false]
    opts = if tenant, do: Keyword.put(opts, :tenant, tenant), else: opts

    case Ash.read(query, opts) do
      {:ok, records} ->
        {:ok, build_options(records, display_field, false, vf, state)}

      {:error, %Ash.Error.Invalid{errors: errors} = error} ->
        if Enum.any?(errors, &match?(%Ash.Error.Invalid.PaginationRequired{}, &1)),
          do:
            resolve_selected_fallback(
              selected_ids,
              resource,
              action,
              tenant,
              state,
              display_field,
              vf
            ),
          else: {:error, error}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc false
  @spec read_left_out(
          map(),
          State.t(),
          list(String.t()),
          list({String.t(), String.t()}),
          function() | nil
        ) :: {:ok, list({String.t(), String.t()})} | {:error, term()}
  def read_left_out(_field, _state, _selected_ids, matched, nil), do: {:ok, matched}

  def read_left_out(field, state, selected_ids, matched, _load_fn) do
    case selected_ids -- Enum.map(matched, &elem(&1, 1)) do
      [] ->
        {:ok, matched}

      left_out ->
        with {:ok, more} <- read_selected(field, state, left_out, nil), do: {:ok, matched ++ more}
    end
  end

  @doc false
  def resolve_selected_fallback(
        selected_ids,
        resource,
        action,
        tenant,
        state,
        display_field,
        vf
      ) do
    get_opts = [action: action, actor: state.current_user, authorize?: false]
    get_opts = if tenant, do: Keyword.put(get_opts, :tenant, tenant), else: get_opts

    matched =
      if vf do
        Enum.map(selected_ids, fn val ->
          query =
            resource
            |> Ash.Query.new()
            |> Ash.Query.filter_input(%{vf => val})

          read_opts = Keyword.put(get_opts, :page, limit: 1)

          case Ash.read(query, read_opts) do
            {:ok, %{results: [record | _]}} ->
              {get_display_value(record, display_field, state), get_record_value(record, vf)}

            {:ok, [record | _]} ->
              {get_display_value(record, display_field, state), get_record_value(record, vf)}

            _ ->
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)
      else
        Enum.map(selected_ids, fn id ->
          case Ash.get(resource, id, get_opts) do
            {:ok, record} ->
              {get_display_value(record, display_field, state), to_string(record.id)}

            _ ->
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)
      end

    {:ok, matched}
  end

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

  def resolve_load_action(_field, %{master_user?: true}, resource) do
    actions = Ash.Resource.Info.actions(resource)

    cond do
      Enum.any?(actions, &(&1.name == :master_read)) -> :master_read
      Enum.any?(actions, &(&1.name == :read_any)) -> :read_any
      true -> :read
    end
  end

  def resolve_load_action(_field, _state, _resource), do: :read

  @doc false
  @spec get_tenant(map()) :: any()
  def get_tenant(%{master_user?: true}), do: nil
  def get_tenant(%{current_user: user}), do: MishkaGervaz.Helpers.user_tenant(user)
  def get_tenant(_), do: nil

  defmacro __using__(_opts) do
    quote do
      alias MishkaGervaz.Form.Web.State
      require Ash.Query

      import MishkaGervaz.Form.Web.DataLoader.RelationLoader,
        only: [
          load_all_options: 4,
          load_paginated_options: 6,
          resolve_display_field: 2,
          resolve_load_action: 3,
          get_tenant: 1,
          maybe_apply_custom_load: 3,
          get_display_value: 2,
          get_display_value: 3,
          get_record_value: 2,
          resolve_selected_fallback: 7,
          read_selected: 4,
          read_left_out: 5,
          field_options: 2,
          prepend_nil_option: 2,
          nil_choice: 3,
          matching_options: 2,
          flat_options: 1,
          page_of: 3
        ]

      @spec load_options(map(), State.t(), keyword()) ::
              {:ok, list({String.t(), String.t()}), boolean()} | {:error, term()}
      def load_options(field, state, opts \\ []) do
        resource = Map.get(field, :resource)

        case resource do
          nil ->
            page = Keyword.get(opts, :page, 1)
            {shown, more?} = field |> field_options(state) |> page_of(field, page)
            {:ok, prepend_nil_option(shown, nil_choice(field, page, nil)), more?}

          resource when is_atom(resource) ->
            page = Keyword.get(opts, :page, 1)
            display_field = resolve_display_field(field, resource)

            case Map.get(field, :mode, :static) do
              :static -> load_all_options(field, state, resource, display_field)
              _ -> load_paginated_options(field, state, resource, display_field, page, nil)
            end
        end
      end

      @spec search_options(map(), State.t(), String.t(), keyword()) ::
              {:ok, list({String.t(), String.t()}), boolean()} | {:error, term()}
      def search_options(field, state, search_term, opts \\ []) do
        resource = Map.get(field, :resource)

        case resource do
          nil ->
            page = Keyword.get(opts, :page, 1)

            {shown, more?} =
              field
              |> field_options(state)
              |> matching_options(search_term)
              |> page_of(field, page)

            {:ok, prepend_nil_option(shown, nil_choice(field, page, search_term)), more?}

          resource when is_atom(resource) ->
            page = Keyword.get(opts, :page, 1)
            display_field = resolve_display_field(field, resource)

            search_field =
              cond do
                field[:search_field] -> field[:search_field]
                is_atom(display_field) -> display_field
                true -> :name
              end

            load_paginated_options(
              field,
              state,
              resource,
              display_field,
              page,
              {search_field, search_term}
            )
        end
      end

      @doc """
      The `{label, value}` of each picked record, read by id (or `value_field`) for the field's
      chips and selected options.

      The field's `load` scopes the read, so what it loads for a label is there. A picked record
      it leaves out of the options is read again without it, so it still shows by its label: one
      more query, only when the `load` leaves one out.
      """
      @spec resolve_selected(map(), State.t(), list(String.t())) ::
              {:ok, list({String.t(), String.t()})} | {:error, term()}
      def resolve_selected(_field, _state, []), do: {:ok, []}
      def resolve_selected(_field, _state, nil), do: {:ok, []}

      def resolve_selected(field, state, selected_ids) when is_list(selected_ids) do
        case Map.get(field, :resource) do
          nil ->
            matched =
              field
              |> field_options(state)
              |> flat_options()
              |> Enum.filter(fn {_, value} -> to_string(value) in selected_ids end)

            {:ok, matched}

          resource when is_atom(resource) ->
            load_fn = Map.get(field, :load)

            with {:ok, matched} <- read_selected(field, state, selected_ids, load_fn) do
              read_left_out(field, state, selected_ids, matched, load_fn)
            end
        end
      end

      defoverridable load_options: 2,
                     load_options: 3,
                     search_options: 3,
                     search_options: 4,
                     resolve_selected: 3
    end
  end
end

defmodule MishkaGervaz.Form.Web.DataLoader.RelationLoader.Default do
  @moduledoc false
  use MishkaGervaz.Form.Web.DataLoader.RelationLoader
end
