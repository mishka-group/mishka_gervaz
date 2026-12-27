defmodule MishkaGervaz.Form.Web.State do
  @moduledoc """
  Single state struct for a MishkaGervaz form LiveView.

  All per-request form state lives on `t:t/0`. Every consumer of the form
  pipeline — events, the renderer, tests — reads from this struct and
  writes to it through `update/2`.

  ## Starting over

  `opened` counts the times the form has started over: opened again with `reset`, moved to another
  record, or returned to an empty form by a save. A live component drawn inside the form that keeps
  state of its own compares it with the count it last saw, and starts over with the form.

  ## Refused saves

  `failed_saves` counts the saves the form refused: the action's errors, a field type's, or a
  `before_save` that halted. A form mounted with `notify_failed` tells its page
  (`MishkaGervaz.Form.Web.Live`, "After a refused save").

  `failed_focus` is the refusal whose mark the template draws, a mark that moves the reader to the
  first field with an error. The form sets it to `failed_saves` in an update it sends itself after
  the refusal's reply: LiveView puts the focus back on the submit button when it applies a submit's
  reply, so a mark drawn in that reply would lose its focus to the button (and the scroll the
  button's focus makes in a drawer, whose submit row sticks to the body's bottom).

  ## Step moves

  `step_moves` counts the times a wizard or tabs form moved to another step after it was mounted:
  Next, Back, a tab, or a `step` the page passed. The template draws a mark named after the count,
  so each move focuses the first field of the step moved to.

  ## List rows

  `list_focus` counts, per `:string_list` field, the times Add was pressed: Add appends a row, or
  with the last row still empty adds none, and the template draws a mark named after the count that
  puts the cursor in the last row.

  ## Changes

  `dirty?` says whether the form holds changes. A typed change compares what the form holds
  (`MishkaGervaz.Form.Web.State.Helpers.held_values/1`) with `start_values`, what it held as the
  first change arrived, so a change put back, a box ticked and unticked again, holds none.
  `start_values` is `nil` until that first change and again once the form starts over.

  `picks` counts the picks made in the form's searched selects, comboboxes, calendars and searched keys,
  so a change posted before a pick was drawn does not undo it
  (`MishkaGervaz.Form.Web.Events.LatePicks`).

  `empty_files` holds, per upload, the names of the empty files the browser left out of its last
  drop or file picker choice, which the template names under the upload.

  ## Performance split

  State is partitioned into two halves:

  - `static` (`t:Static.t/0`) — configuration that never changes after
    `init/3`. Same struct reference for the lifetime of the form, which
    lets LiveView skip re-rendering nodes that depend only on it.
  - Dynamic fields — user-interaction state (form values, current step,
    relation options, errors, …) that drive re-renders.

  ## Sub-builders

  `init/3` composes its work from five overridable sub-builder modules.
  The DSL (`state do … end`) can override any of them per-resource, and
  the `use` macro accepts the same set as compile-time options.

  - `MishkaGervaz.Form.Web.State.FieldBuilder` — resolved field configs.
  - `MishkaGervaz.Form.Web.State.GroupBuilder` — group layout.
  - `MishkaGervaz.Form.Web.State.StepBuilder` — wizard / tabs step plan.
  - `MishkaGervaz.Form.Web.State.Presentation` — UI adapter, template,
    theme, features, debounce.
  - `MishkaGervaz.Form.Web.State.Access` — master gate, action mapping,
    preload selection.

  ## Override patterns

  Override the entire state module:

      defmodule MyApp.Form.State do
        use MishkaGervaz.Form.Web.State

        def init(id, resource, user) do
          state = super(id, resource, user)
          MishkaGervaz.Form.Web.State.update(state, mode: :update)
        end
      end

  Use `update/2` (or `struct/2`) to mutate fields — the struct shape is
  fixed and there is no `:custom_field`. To carry your own data, attach
  it to `state.static.config` (read-only, set at build time) or stage it
  on `state.field_values`.

  Override specific sub-builders:

      defmodule MyApp.Form.State do
        use MishkaGervaz.Form.Web.State,
          field: MyApp.Form.FieldBuilder,
          group: MyApp.Form.GroupBuilder
      end

  Or override via DSL:

      mishka_gervaz do
        form do
          state do
            field MyApp.Form.FieldBuilder
            group MyApp.Form.GroupBuilder
          end
        end
      end

  Override entire state module via DSL:

      mishka_gervaz do
        form do
          state module: MyApp.Form.CustomState
        end
      end

  See `MishkaGervaz.Form.Web.State.Helpers` (shared utilities exposed to
  the macro and to user overrides), `MishkaGervaz.Form.Web.Live`,
  `MishkaGervaz.Form.Web.Events`, `MishkaGervaz.Form.Web.DataLoader`,
  `MishkaGervaz.Form.Behaviours.Template`, and the table-side counterpart
  `MishkaGervaz.Table.Web.State`.
  """

  defmodule Static do
    @moduledoc """
    Static form configuration that never changes after initialization.

    Held on `MishkaGervaz.Form.Web.State`'s `:static` field as a separate
    struct so LiveView can skip re-rendering nodes that depend only on
    it — the reference stays identical across every dynamic update,
    enabling O(1) equality comparison.

    Populated once by `MishkaGervaz.Form.Web.State.Default.init/3`. See
    the parent module `MishkaGervaz.Form.Web.State` for the dynamic
    counterpart.
    """

    defstruct [
      :id,
      :resource,
      :stream_name,
      :config,
      :source,
      :fields,
      :groups,
      :steps,
      :uploads,
      :submit,
      :hooks,
      :ui_adapter,
      :ui_adapter_opts,
      :template,
      :theme,
      :features,
      :debounce,
      :preloads,
      :access,
      :layout_mode,
      :layout_columns,
      :layout_navigation,
      :header,
      :footer,
      :notices,
      submit_visible?: true,
      submit_external?: false,
      layout_free_next?: false,
      submit_alternatives: []
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            resource: module(),
            stream_name: atom(),
            config: map(),
            source: map() | nil,
            fields: list(map()),
            groups: list(map()),
            steps: list(map()),
            uploads: list(map()),
            submit: map(),
            hooks: map(),
            ui_adapter: module(),
            ui_adapter_opts: keyword(),
            template: module(),
            theme: map() | nil,
            features: list(atom()),
            debounce: integer() | nil,
            preloads: list(atom()),
            access: module(),
            layout_mode: :standard | :wizard | :tabs,
            layout_columns: 1 | 2 | 3 | 4,
            layout_navigation: :sequential | :free,
            layout_free_next?: boolean(),
            header: map() | nil,
            footer: map() | nil,
            notices: list(map()),
            submit_visible?: boolean(),
            submit_external?: boolean(),
            submit_alternatives: list(map())
          }
  end

  defstruct [
    :static,
    :current_user,
    :master_user?,
    :mode,
    :current_step,
    :step_states,
    :wizard_history,
    :form,
    :loading,
    :errors,
    :form_errors,
    :field_values,
    :relation_options,
    :combobox_options,
    :upload_state,
    :existing_files,
    :dirty?,
    :defaults,
    :preload_aliases,
    :dismissed_notices,
    :pickers,
    :opened,
    empty_files: %{},
    list_focus: %{},
    failed_saves: 0,
    failed_focus: 0,
    step_moves: 0,
    start_values: nil,
    picks: MishkaGervaz.LatePicks.none()
  ]

  @type loading_status :: :initial | :loading | :loaded | :error | :denied
  @type form_mode :: :create | :update

  @type t :: %__MODULE__{
          static: Static.t(),
          current_user: map() | nil,
          master_user?: boolean(),
          mode: form_mode(),
          current_step: atom() | nil,
          step_states: %{atom() => :pending | :active | :completed | :error},
          wizard_history: list(atom()),
          form: Phoenix.HTML.Form.t() | nil,
          loading: loading_status(),
          errors: map(),
          form_errors: list(String.t()),
          field_values: map(),
          relation_options: map(),
          combobox_options: %{atom() => list({String.t(), String.t()})},
          upload_state: map(),
          existing_files: %{atom() => list(map())},
          dirty?: boolean(),
          defaults: map() | nil,
          preload_aliases: %{atom() => atom()},
          dismissed_notices: MapSet.t(),
          pickers: %{atom() => Date.t()},
          opened: non_neg_integer(),
          empty_files: %{atom() => list(String.t())},
          list_focus: %{atom() => pos_integer()},
          failed_saves: non_neg_integer(),
          failed_focus: non_neg_integer(),
          step_moves: non_neg_integer(),
          start_values: map() | nil,
          picks: MishkaGervaz.LatePicks.t()
        }

  @spec init(String.t(), module(), map() | nil) :: t()
  defdelegate init(id, resource, current_user), to: __MODULE__.Default

  @spec default_init(String.t(), module(), map() | nil) :: t()
  defdelegate default_init(id, resource, current_user), to: __MODULE__.Default

  @spec update(t(), keyword() | map()) :: t()
  defdelegate update(state, updates), to: __MODULE__.Default

  @spec apply_presentation(t(), map()) :: t()
  @doc """
  Applies a mount's own presentation choices over the resource's — see the `__using__` version.
  """
  defdelegate apply_presentation(state, assigns), to: __MODULE__.Default

  @spec get_action(t(), atom()) :: atom()
  defdelegate get_action(state, action_type), to: __MODULE__.Default

  @spec get_preloads(t()) :: list(atom())
  defdelegate get_preloads(state), to: __MODULE__.Default

  @spec wizard_mode?(t()) :: boolean()
  defdelegate wizard_mode?(state), to: __MODULE__.Default

  @spec tabs_mode?(t()) :: boolean()
  defdelegate tabs_mode?(state), to: __MODULE__.Default

  @spec multi_step?(t()) :: boolean()
  defdelegate multi_step?(state), to: __MODULE__.Default

  @spec current_step_fields(t()) :: list(map())
  defdelegate current_step_fields(state), to: __MODULE__.Default

  @spec current_step_groups(t()) :: list(map())
  defdelegate current_step_groups(state), to: __MODULE__.Default

  defmodule Helpers do
    @moduledoc """
    Shared helpers for `MishkaGervaz.Form.Web.State`.

    A module that overrides `init/3` (via `use MishkaGervaz.Form.Web.State`)
    can call any helper here without redefining it; the macro itself
    imports them as `StateHelpers`.

    Two functional groups:

    - **Config getters** (`get_layout_mode/1`, `get_uploads/1`,
      `get_submit/1`, …) — pull a typed value out of the runtime
      `Info.config(resource)` map with sensible defaults.
    - **Step helpers** (`groups_for_step/3`) and **access**
      (`mode_allowed?/3`, `resolve_access/1`) — the bits of logic the
      macro and external callers (e.g. `Form.Web.Live`) both need.

    ## `mode_allowed?/3` — `:restricted` semantics

    The `:restricted` field on a `source` map (or a per-mode entry in
    `:access_rules`) accepts two shapes, and they behave differently:

    - `restricted: true` — applies the master gate. The mode is allowed
      only when `state.master_user?`.
    - `restricted: fn state -> boolean end` — the function is the final
      word; the master gate is not layered on top. Returning `true`
      means the user is restricted and the mode is denied, returning
      `false` allows the mode unconditionally.

    Use the boolean form unless the decision needs the whole state.

    See `MishkaGervaz.Form.Web.State`,
    `MishkaGervaz.Form.Web.State.Access.Default`, and
    `MishkaGervaz.Form.Web.Live`.
    """

    require Logger

    alias MishkaGervaz.Form.Web.DataLoader.RelationLoader

    import MishkaGervaz.Helpers, only: [module_to_snake: 2]

    @doc """
    The stream name derived from a resource when `identity do stream_name … end` is omitted.

        iex> generate_stream_name(MyApp.Blog.Post)
        :post_form_stream
    """
    @spec generate_stream_name(module()) :: atom()
    def generate_stream_name(resource) do
      resource |> module_to_snake("_form_stream") |> String.to_atom()
    end

    @doc """
    The form's layout mode, defaulting to `:standard` when the resource declares none.
    """
    @spec get_layout_mode(map()) :: :standard | :wizard | :tabs
    def get_layout_mode(%{layout: %{mode: mode}}) when mode in [:standard, :wizard, :tabs],
      do: mode

    def get_layout_mode(_config), do: :standard

    @doc """
    The grid width of the form, defaulting to a single column.

    A group may override it for itself with `ui do columns … end`.
    """
    @spec get_layout_columns(map()) :: 1 | 2 | 3 | 4
    def get_layout_columns(%{layout: %{columns: cols}}) when cols in [1, 2, 3, 4], do: cols
    def get_layout_columns(_config), do: 1

    @doc """
    How a wizard or tabs form moves between steps — `:sequential` (the default) or `:free`.
    """
    @spec get_layout_navigation(map()) :: :sequential | :free
    def get_layout_navigation(%{layout: %{navigation: nav}}) when nav in [:sequential, :free],
      do: nav

    def get_layout_navigation(_config), do: :sequential

    @doc """
    Whether free tabs draw Next (`free_next true` in the form's `layout`).
    """
    @spec get_layout_free_next(map()) :: boolean()
    def get_layout_free_next(%{layout: %{free_next: true}}), do: true
    def get_layout_free_next(_config), do: false

    @doc """
    The `uploads do upload … end` entries declared on the resource, or `[]`.
    """
    @spec get_uploads(map()) :: list(map())
    def get_uploads(%{uploads: uploads}) when is_list(uploads), do: uploads
    def get_uploads(_config), do: []

    @doc """
    The form's `layout do header … end` map, or `nil` when none is declared.
    """
    @spec get_header(map()) :: map() | nil
    def get_header(%{layout: %{header: header}}) when is_map(header), do: header
    def get_header(_config), do: nil

    @doc """
    The form's `layout do footer … end` map, or `nil` when none is declared.
    """
    @spec get_footer(map()) :: map() | nil
    def get_footer(%{layout: %{footer: footer}}) when is_map(footer), do: footer
    def get_footer(_config), do: nil

    @doc """
    Every `layout do notice … end` declared on the resource, in declaration order.
    """
    @spec get_notices(map()) :: list(map())
    def get_notices(%{layout: %{notices: notices}}) when is_list(notices), do: notices
    def get_notices(_config), do: []

    @doc """
    The resolved submit configuration — the buttons, their position and shared `ui`.

    Falls back to a full default block rather than `nil`, so a template can read
    `submit[:create][:label]` without guarding first.
    """
    @spec get_submit(map()) :: map()
    def get_submit(%{submit: submit}) when is_map(submit), do: submit

    def get_submit(_config) do
      %{
        create: %{label: "Create", disabled: false, restricted: false, visible: true},
        update: %{label: "Update", disabled: false, restricted: false, visible: true},
        cancel: %{label: "Cancel", disabled: false, restricted: false, visible: true},
        discard: nil,
        position: :bottom,
        ui: nil
      }
    end

    @doc """
    The form's lifecycle hooks as a map, or `%{}` when the resource declares none.
    """
    @spec get_hooks(map()) :: map()
    def get_hooks(%{hooks: hooks}) when is_map(hooks), do: hooks
    def get_hooks(_config), do: %{}

    @doc """
    The groups belonging to one wizard or tabs step, in the order they were declared.

    Returns every group when the step is unknown, which is what makes a `:standard` form — and a
    step name that no longer exists — render rather than come back empty.

        groups_for_step(state.static.groups, state.static.steps, state.current_step)
    """
    @spec groups_for_step(list(map()), list(map()), atom()) :: list(map())
    def groups_for_step(groups, steps, step_name) do
      case Enum.find(steps, &(&1.name == step_name)) do
        %{groups: step_group_names} when is_list(step_group_names) ->
          Enum.filter(groups, &(&1.name in step_group_names))

        _ ->
          groups
      end
    end

    @doc """
    The access module used to gate form modes.
    """
    @spec resolve_access(module()) :: module()
    def resolve_access(_resource) do
      MishkaGervaz.Form.Web.State.Access.Default
    end

    @doc """
    Whether the current reader may open the form in `mode` (`:create` or `:update`).

    Checks, in order: a per-mode `access` rule, a global `access fn mode, state -> … end` gate,
    then `source do restricted true end`. A form with no `source` at all is allowed. A per-mode
    rule written `access :update, false` denies that mode to everyone.

        if mode_allowed?(state.static.source, :create, state), do: DataLoader.new_record(socket, state)
    """
    @spec mode_allowed?(map() | nil, atom(), map()) :: boolean()
    def mode_allowed?(nil, _mode, _state), do: true

    def mode_allowed?(source, mode, state) do
      cond do
        rule = get_in(source, [:access_rules, mode]) ->
          cond do
            rule[:restricted] -> state.master_user?
            is_function(rule[:condition], 1) -> rule.condition.(state)
            is_boolean(rule[:condition]) -> rule.condition
            true -> true
          end

        is_function(source[:access_gate], 2) ->
          source.access_gate.(mode, state)

        source[:restricted] == true ->
          state.master_user?

        is_function(source[:restricted], 1) ->
          not source.restricted.(state)

        true ->
          true
      end
    end

    @doc """
    Whether the form draws `field` for this reader in its mode: not `restricted` for them
    (`restricted true` draws only for a master, `restricted fn state -> … end` hides it when it
    answers `true`, the rule of `MishkaGervaz.Helpers.accessible?/2`) and `show_on` either unset or
    the form's `state.mode`. Its `visible` is left out: it can change with what is typed. A field
    that is not drawn reads nothing: no label of its value and no options are looked up for it.

        drawn?(%{restricted: true, show_on: :create}, %{master_user?: false, mode: :create})
        #=> false
    """
    @spec drawn?(map(), map()) :: boolean()
    def drawn?(field, state) do
      Map.get(field, :show_on) in [nil, Map.get(state, :mode)] and
        MishkaGervaz.Helpers.accessible?(Map.delete(field, :visible), state)
    end

    @doc """
    Whether `field` is drawn read-only and left out of what the form saves.

    True when the field declares `readonly true` or `readonly fn state -> … end` says so, or when
    `taken_by_action?/2` is false.

        if field_readonly?(field, state), do: Map.delete(params, to_string(field.name)), else: params
    """
    @spec field_readonly?(map(), map()) :: boolean()
    def field_readonly?(field, state),
      do: declared_readonly?(field, state) or not taken_by_action?(field, state)

    @doc """
    Whether the action `state.form` saves with accepts `field` or takes it as an argument.

    A `virtual` field is always taken. When `state.form` is not an `AshPhoenix.Form`, or its action
    is not on its resource, the answer is `true` and the field is left as declared.
    """
    @spec taken_by_action?(map(), map()) :: boolean()
    def taken_by_action?(%{virtual: true}, _state), do: true

    def taken_by_action?(%{name: name}, state) do
      case saving_action(state) do
        nil -> true
        action -> name in action.accept or Enum.any?(action.arguments, &(&1.name == name))
      end
    end

    def taken_by_action?(_field, _state), do: true

    defp saving_action(%{
           form: %Phoenix.HTML.Form{source: %AshPhoenix.Form{resource: resource, action: action}}
         })
         when is_atom(resource) and is_atom(action) do
      case Ash.Resource.Info.action(resource, action) do
        %{accept: accept} = found when is_list(accept) -> found
        _ -> nil
      end
    end

    defp saving_action(_state), do: nil

    defp declared_readonly?(%{readonly: readonly}, state) when is_function(readonly, 1),
      do: readonly.(state)

    defp declared_readonly?(%{readonly: true}, _state), do: true
    defp declared_readonly?(_field, _state), do: false

    @doc """
    What the form holds, in a shape two moments of the same form compare by: each field's value,
    the existing files of each upload, and the files an upload took in that are not saved yet.

    A field that declares `marks_dirty false` is left out, so its value is no change. So is an
    `:upload` field: a save hands the chosen files to the form's values, where they stay when it is
    refused, and a file taken off after that is no change any more. The file itself is one while it
    waits in its upload (`MishkaGervaz.Form.Web.UploadHelpers.pending?/2`).

    A field's value is the form's own, but for the fields whose value gervaz keeps in
    `state.field_values` (a relation's picks, a search select's pick and a date or datetime
    calendar's pick, the ones `MishkaGervaz.Helpers.merge_picked_values/2` puts into every
    change), which are read from there. A value a page gave in `defaults` is read from the form, so a change typed over it
    counts.

    A value is read the way a browser sends it, so the start and a change that puts it back compare
    equal: `nil`, `""` and an empty list are all empty, a list drops its empty entries, a map (a
    key map, a row of a key list) is read by its keys as text and drops its empty values, so a
    row added and left empty is empty, atoms, numbers and decimals read as their text, and a select that draws no empty choice holds the
    option it shows first while the form holds nothing for it
    (`MishkaGervaz.Form.Types.Field.Select.first_value/2`).
    """
    @spec held_values(map()) :: map()
    def held_values(%{form: %Phoenix.HTML.Form{}, static: %{fields: fields}} = state)
        when is_list(fields) do
      values =
        fields
        |> Enum.reject(&(match?(%{marks_dirty: false}, &1) or match?(%{type: :upload}, &1)))
        |> Map.new(&{&1.name, held_value(state, &1)})

      %{
        values: values,
        existing_files: state.existing_files || %{},
        uploaded: uploaded(state.upload_state)
      }
    end

    def held_values(_state), do: nil

    @doc "What the form holds for one `field`, read as `held_values/1` reads it."
    @spec held_value(map(), map()) :: term()
    def held_value(%{form: %Phoenix.HTML.Form{} = form} = state, %{name: name} = field) do
      value =
        case {field, state.field_values || %{}} do
          {%{type: type}, %{^name => picked}} when type in [:relation, :date, :datetime] ->
            picked

          {%{type: :select, mode: :search}, %{^name => picked}} ->
            picked

          _form_own ->
            Phoenix.HTML.Form.input_value(form, name)
        end

      shown(field, held(value), state)
    end

    def held_value(_state, _field), do: nil

    @doc "Whether the built form holds `value` for `field`, both read as `held_value/2` reads them."
    @spec holds?(map(), map(), term()) :: boolean()
    def holds?(%{form: %Phoenix.HTML.Form{}} = state, field, value),
      do: held_value(state, field) == shown(field, held(value), state)

    def holds?(_state, _field, _value), do: false

    # The files an upload took in and the form has not saved yet, by their names.
    defp uploaded(upload_state) when is_map(upload_state) do
      for {key, [_ | _] = files} <- upload_state,
          into: %{},
          do: {key, Enum.map(files, &(Map.get(&1, :client_name) || &1))}
    end

    defp uploaded(_none), do: %{}

    defp shown(%{type: :select} = field, nil, state),
      do: held(MishkaGervaz.Form.Types.Field.Select.first_value(field, state))

    defp shown(_field, value, _state), do: value

    defp held(value) when value in [nil, "", [], "__nil__"], do: nil

    defp held(values) when is_list(values) do
      case values |> Enum.map(&held/1) |> Enum.reject(&is_nil/1) do
        [] -> nil
        kept -> kept
      end
    end

    defp held(value) when is_boolean(value), do: to_string(value)
    defp held(value) when is_atom(value), do: Atom.to_string(value)
    defp held(value) when is_number(value), do: to_string(value)
    defp held(%Decimal{} = value), do: Decimal.to_string(value, :normal)

    defp held(%{} = map) when not is_struct(map) do
      kept =
        map
        |> Enum.map(fn {key, value} -> {to_string(key), held(value)} end)
        |> Enum.reject(fn {_key, value} -> is_nil(value) end)

      if kept == [], do: nil, else: Map.new(kept)
    end

    defp held(value), do: value

    @doc false
    @spec load_static_relation_options(list(map()), map() | nil, boolean()) :: map()
    def load_static_relation_options(fields, current_user, master_user? \\ false) do
      label_state = %{current_user: current_user, master_user?: master_user?}

      fields
      |> Enum.filter(&static_relation?/1)
      |> Task.async_stream(
        MishkaGervaz.Messages.in_caller_locale(
          &{&1.name, load_relation(&1, current_user, label_state)}
        ),
        timeout: :infinity,
        ordered: false,
        on_timeout: :kill_task
      )
      |> Enum.reduce(%{}, fn
        {:ok, {name, {:ok, payload}}}, acc -> Map.put(acc, name, payload)
        {:ok, {_name, :error}}, acc -> acc
        {:exit, _reason}, acc -> acc
      end)
    end

    defp load_relation(field, current_user, label_state) do
      case Ash.read(field.resource, actor: current_user, authorize?: false, page: false) do
        {:ok, records} ->
          {:ok, build_relation_payload(field, records, label_state)}

        {:error, reason} ->
          Logger.warning(
            "[mishka_gervaz] static relation options for field " <>
              "#{inspect(field.name)} (resource #{inspect(field.resource)}) " <>
              "failed to load: #{inspect(reason)}"
          )

          :error
      end
    end

    @doc false
    @spec load_combobox_options(list(map())) :: %{atom() => list()}
    def load_combobox_options(fields) do
      fields
      |> Enum.filter(fn f ->
        f.type == :combobox and f.options != nil and not is_function(f.options, 1)
      end)
      |> Enum.reduce(%{}, fn field, acc ->
        Map.put(acc, field.name, MishkaGervaz.Helpers.resolve_translated_options(field.options))
      end)
    end

    @doc false
    @spec prepend_nil_option(list(), term()) :: list()
    def prepend_nil_option(options, nil), do: options
    def prepend_nil_option(options, false), do: options
    def prepend_nil_option(options, true), do: [{"(None)", "__nil__"} | options]

    def prepend_nil_option(options, label) when is_binary(label) do
      [{MishkaGervaz.Helpers.resolve_label(label), "__nil__"} | options]
    end

    def prepend_nil_option(options, label) when is_function(label, 0) do
      [{MishkaGervaz.Helpers.resolve_label(label), "__nil__"} | options]
    end

    defp static_relation?(%{type: :relation, resource: resource} = field)
         when not is_nil(resource) do
      (Map.get(field, :mode) || :static) == :static
    end

    defp static_relation?(_field), do: false

    defp build_relation_payload(field, records, label_state) do
      display_field = RelationLoader.resolve_display_field(field, field.resource)

      options =
        records
        |> Enum.map(fn record ->
          {RelationLoader.get_display_value(record, display_field, label_state),
           to_string(record.id)}
        end)
        |> prepend_nil_option(field.include_nil)

      %{
        options: options,
        has_more?: false,
        page: 1,
        selected_options: [],
        dropdown_open?: false
      }
    end
  end

  defmacro __using__(opts) do
    quote bind_quoted: [opts: opts] do
      alias MishkaGervaz.Form.Web.State
      alias MishkaGervaz.Form.Web.State.Static
      alias MishkaGervaz.Form.Web.State.Helpers, as: StateHelpers
      alias MishkaGervaz.Resource.Info.Form, as: Info

      @__field_builder__ Keyword.get(
                           opts,
                           :field,
                           MishkaGervaz.Form.Web.State.FieldBuilder.Default
                         )
      @__group_builder__ Keyword.get(
                           opts,
                           :group,
                           MishkaGervaz.Form.Web.State.GroupBuilder.Default
                         )
      @__step_builder__ Keyword.get(
                          opts,
                          :step,
                          MishkaGervaz.Form.Web.State.StepBuilder.Default
                        )
      @__presentation__ Keyword.get(
                          opts,
                          :presentation,
                          MishkaGervaz.Form.Web.State.Presentation.Default
                        )
      @__access__ Keyword.get(
                    opts,
                    :access,
                    MishkaGervaz.Form.Web.State.Access.Default
                  )

      @spec field_builder() :: module()
      def field_builder, do: @__field_builder__

      @spec group_builder() :: module()
      def group_builder, do: @__group_builder__

      @spec step_builder() :: module()
      def step_builder, do: @__step_builder__

      @spec presentation() :: module()
      def presentation, do: @__presentation__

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
        modules = resolve_dsl_modules(dsl_state)
        master_user? = modules.access.master_user?(current_user)

        fields = modules.field.build(config, resource)

        groups =
          config
          |> modules.group.build(resource)
          |> modules.group.assign_fields_to_groups(fields)

        steps = modules.step.build(config, resource)
        static = build_static(id, resource, config, modules, fields, groups, steps, master_user?)
        {current_step, step_states} = initial_step_state(static.layout_mode, steps, modules.step)

        %State{
          static: static,
          current_user: current_user,
          master_user?: master_user?,
          mode: :create,
          current_step: current_step,
          step_states: step_states,
          wizard_history: if(current_step, do: [current_step], else: []),
          form: nil,
          loading: :initial,
          errors: %{},
          form_errors: [],
          field_values: %{},
          relation_options:
            StateHelpers.load_static_relation_options(fields, current_user, master_user?),
          combobox_options: StateHelpers.load_combobox_options(fields),
          upload_state: %{},
          existing_files: %{},
          dirty?: false,
          defaults: nil,
          preload_aliases: Info.preload_aliases(resource, master_user?),
          dismissed_notices: MapSet.new(),
          pickers: %{},
          opened: 0,
          empty_files: %{},
          list_focus: %{},
          failed_saves: 0,
          failed_focus: 0,
          step_moves: 0,
          start_values: nil
        }
      end

      @spec resolve_dsl_modules(map()) :: %{
              field: module(),
              group: module(),
              step: module(),
              presentation: module(),
              access: module()
            }
      defp resolve_dsl_modules(dsl_state) do
        %{
          field: Map.get(dsl_state, :field, field_builder()),
          group: Map.get(dsl_state, :group, group_builder()),
          step: Map.get(dsl_state, :step, step_builder()),
          presentation: Map.get(dsl_state, :presentation, presentation()),
          access: Map.get(dsl_state, :access, access())
        }
      end

      @spec build_static(
              String.t(),
              module(),
              map(),
              map(),
              list(map()),
              list(map()),
              list(map()),
              boolean()
            ) :: Static.t()
      defp build_static(id, resource, config, modules, fields, groups, steps, master_user?) do
        presentation_mod = modules.presentation

        %Static{
          id: id,
          resource: resource,
          stream_name: Info.stream_name(resource) || StateHelpers.generate_stream_name(resource),
          config: config,
          source: config[:source],
          fields: fields,
          groups: groups,
          steps: steps,
          uploads: StateHelpers.get_uploads(config),
          submit: StateHelpers.get_submit(config),
          hooks: StateHelpers.get_hooks(config),
          ui_adapter: presentation_mod.resolve_ui_adapter(config),
          ui_adapter_opts: presentation_mod.get_ui_adapter_opts(config),
          template: presentation_mod.resolve_template(config),
          theme: presentation_mod.get_theme(config),
          features: presentation_mod.get_features(config),
          debounce: presentation_mod.get_debounce(config),
          preloads: modules.access.get_preloads(resource, master_user?),
          access: modules.access,
          layout_mode: StateHelpers.get_layout_mode(config),
          layout_columns: StateHelpers.get_layout_columns(config),
          layout_navigation: StateHelpers.get_layout_navigation(config),
          layout_free_next?: StateHelpers.get_layout_free_next(config),
          header: StateHelpers.get_header(config),
          footer: StateHelpers.get_footer(config),
          notices: StateHelpers.get_notices(config)
        }
      end

      @spec initial_step_state(atom(), list(map()), module()) :: {atom() | nil, map()}
      defp initial_step_state(mode, steps, step_mod) when mode in [:wizard, :tabs] do
        {step_mod.initial_step(steps), step_mod.initial_step_states(steps)}
      end

      defp initial_step_state(_mode, _steps, _step_mod), do: {nil, %{}}

      @spec update(State.t(), keyword() | map()) :: State.t()
      def update(%State{} = state, updates), do: struct(state, updates)

      @doc """
      Applies a mount's own presentation choices over the ones the resource declared.

      Six keys, all optional, all ignored when absent or `nil`:

        * `:hidden_fields` — the fields this mount does not draw. The value still reaches the save:
          `drop_protected_fields/2` only looks at fields that are still declared, and
          `merge_defaults/2` then fills any param a hidden field would have carried. Pair this with
          `defaults` for anything the action requires, or the save arrives without it.
        * `:submit` — `false` draws no submit row while creating; `:external` draws none while
          creating or while editing, for a page that draws the form's buttons itself (a header whose
          buttons carry `form="<form id>"`). The `save` event is still accepted, so a form with no
          button of its own can be submitted by something else: a dropzone that fires on drop, a
          keystroke, a control the parent draws. `false` keeps the row over a loaded record, since a
          record that can be changed and not saved is a trap; `:external` is the page's word that
          it draws the way to save.
        * `:submit_alternatives` — other ways to create this record, offered from a caret beside the
          submit button. Each is a map with `:id`, `:label` and an optional `:description`, and then
          either

            * `:navigate` — a path. The item is a link, so it leaves without submitting: no
              validation, no record.
            * `:name` and `:value` — the item is a submit button of this same form, so the browser
              sends the pair with every field and the alternative reaches `before_save` as an
              ordinary param.

          Offered only while creating; nothing is shown over a loaded record.
        * `:navigation` — `:sequential` or `:free`, in place of the `navigation` the resource's
          `layout` declares, so one resource can be a step-by-step `:tabs` form while a record is
          made and free tabs once it exists. `:free` on a `:wizard` form, or any other value,
          raises an `ArgumentError`.
        * `:ui_adapter` — the UI adapter this mount draws with, in place of the resource's
          `presentation ui_adapter`: a module or `:tailwind`. One resource shared by several
          libraries can then take each library's look where that library mounts it.
        * `:ui_adapter_opts` — that adapter's options, in place of the resource's.

      Applied at init, like its table-side counterpart. `MishkaGervaz.Form.Web.Live` applies a
      `:navigation` that changes later too.
      """
      @spec apply_presentation(State.t(), map()) :: State.t()
      def apply_presentation(%State{} = state, assigns) when is_map(assigns) do
        state
        |> hide_fields(Map.get(assigns, :hidden_fields))
        |> hide_submit(Map.get(assigns, :submit))
        |> offer_alternatives(Map.get(assigns, :submit_alternatives))
        |> navigate(Map.get(assigns, :navigation))
        |> override_ui_adapter(Map.get(assigns, :ui_adapter))
        |> override_ui_adapter_opts(Map.get(assigns, :ui_adapter_opts))
      end

      def apply_presentation(state, _assigns), do: state

      defp override_ui_adapter(%State{static: static} = state, adapter)
           when is_atom(adapter) and not is_nil(adapter) do
        presentation_mod = resolve_dsl_modules(Info.state(static.resource)).presentation
        ui_adapter = presentation_mod.resolve_ui_adapter(%{presentation: %{ui_adapter: adapter}})
        %{state | static: %{static | ui_adapter: ui_adapter}}
      end

      defp override_ui_adapter(state, _other), do: state

      defp override_ui_adapter_opts(%State{static: static} = state, opts) when is_list(opts),
        do: %{state | static: %{static | ui_adapter_opts: opts}}

      defp override_ui_adapter_opts(state, _other), do: state

      defp hide_fields(state, names) when is_list(names) and names != [] do
        hidden = MapSet.new(names)
        keep_name = &(not MapSet.member?(hidden, &1))
        keep_field = &keep_name.(&1.name)

        groups =
          Enum.map(state.static.groups, fn group ->
            group
            |> Map.update(:fields, [], fn fields -> Enum.filter(fields, keep_name) end)
            |> Map.update(:resolved_fields, [], fn fields -> Enum.filter(fields, keep_field) end)
          end)

        %{
          state
          | static: %{
              state.static
              | fields: Enum.filter(state.static.fields, keep_field),
                groups: groups
            }
        }
      end

      defp hide_fields(state, _names), do: state

      defp hide_submit(state, false),
        do: %{state | static: %{state.static | submit_visible?: false}}

      defp hide_submit(state, :external),
        do: %{state | static: %{state.static | submit_visible?: false, submit_external?: true}}

      defp hide_submit(state, _other), do: state

      defp offer_alternatives(state, alternatives)
           when is_list(alternatives) and alternatives != [],
           do: %{state | static: %{state.static | submit_alternatives: alternatives}}

      defp offer_alternatives(state, _none), do: state

      defp navigate(state, nil), do: state

      defp navigate(%{static: %{layout_mode: :wizard, id: id}}, :free),
        do:
          raise(ArgumentError,
            message:
              "the form #{inspect(id)} is a :wizard, whose navigation is :sequential; " <>
                "a form with navigation :free is a :tabs form"
          )

      defp navigate(state, navigation) when navigation in [:sequential, :free],
        do: %{state | static: %{state.static | layout_navigation: navigation}}

      defp navigate(%{static: %{id: id}}, navigation),
        do:
          raise(ArgumentError,
            message:
              "the form #{inspect(id)} was given the navigation #{inspect(navigation)}, " <>
                "it takes :sequential or :free"
          )

      @spec get_action(State.t(), atom()) :: atom()
      def get_action(
            %State{
              static: %{resource: resource, access: access_mod},
              master_user?: master_user?
            },
            action_type
          ) do
        access_mod.get_action(resource, action_type, master_user?)
      end

      @spec get_preloads(State.t()) :: list(atom())
      def get_preloads(%State{
            static: %{resource: resource, access: access_mod},
            master_user?: master_user?
          }) do
        access_mod.get_preloads(resource, master_user?)
      end

      @spec wizard_mode?(State.t()) :: boolean()
      def wizard_mode?(%State{static: %{layout_mode: :wizard}}), do: true
      def wizard_mode?(_), do: false

      @spec tabs_mode?(State.t()) :: boolean()
      def tabs_mode?(%State{static: %{layout_mode: :tabs}}), do: true
      def tabs_mode?(_), do: false

      @spec multi_step?(State.t()) :: boolean()
      def multi_step?(%State{static: %{layout_mode: mode}}) when mode in [:wizard, :tabs],
        do: true

      def multi_step?(_), do: false

      @spec current_step_fields(State.t()) :: list(map())
      def current_step_fields(%State{current_step: nil, static: %{fields: fields}}), do: fields

      def current_step_fields(%State{
            current_step: step_name,
            static: %{groups: groups, steps: steps, fields: fields}
          }) do
        step_groups = StateHelpers.groups_for_step(groups, steps, step_name)
        step_field_names = Enum.flat_map(step_groups, &Map.get(&1, :fields, []))
        field_names = MapSet.new(step_field_names)

        if MapSet.size(field_names) == 0 do
          fields
        else
          Enum.filter(fields, &MapSet.member?(field_names, &1.name))
        end
      end

      @spec current_step_groups(State.t()) :: list(map())
      def current_step_groups(%State{current_step: nil, static: %{groups: groups}}), do: groups

      def current_step_groups(%State{
            current_step: step_name,
            static: %{groups: groups, steps: steps}
          }) do
        StateHelpers.groups_for_step(groups, steps, step_name)
      end

      defoverridable field_builder: 0,
                     group_builder: 0,
                     step_builder: 0,
                     presentation: 0,
                     access: 0,
                     init: 3,
                     default_init: 3,
                     update: 2,
                     apply_presentation: 2,
                     get_action: 2,
                     get_preloads: 1,
                     wizard_mode?: 1,
                     tabs_mode?: 1,
                     multi_step?: 1,
                     current_step_fields: 1,
                     current_step_groups: 1
    end
  end
end

defmodule MishkaGervaz.Form.Web.State.Default do
  @moduledoc false
  use MishkaGervaz.Form.Web.State
end
