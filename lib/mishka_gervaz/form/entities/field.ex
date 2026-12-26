defmodule MishkaGervaz.Form.Entities.Field do
  @moduledoc """
  Form field — name, type, validation, access predicates, and an
  optional `ui` sub-entity for label / placeholder / styling plus an
  optional `preload` sub-entity for relation field eager-loading.

  Field type is either a built-in token (`:text`, `:textarea`, `:select`,
  `:relation`, `:nested`, etc.) or a module implementing
  `MishkaGervaz.Form.Behaviours.FieldType`. When omitted, type is
  inferred from the matching Ash attribute. Visibility (`visible` /
  `restricted`) follows the standard predicate convention shared with
  groups, headers, footers, and notices.

  ## Example

      fields do
        field :title, :text do
          required true
          position :first

          ui do
            label "Title"
            placeholder "Enter title..."
            span 2
          end
        end

        field :user_id, :relation do
          mode :search
          display_field :email
          search_field :email

          preload do
            always [:role]
          end
        end
      end

  See `MishkaGervaz.Form.Dsl.Fields` for the surrounding section,
  `MishkaGervaz.Form.Entities.Field.Ui` for the `ui` sub-entity,
  `MishkaGervaz.Form.Entities.Field.Preload` for the `preload`
  sub-entity, `MishkaGervaz.Form.Entities.NestedField` for sub-field
  declarations inside a `:nested` field, and
  `MishkaGervaz.Form.Behaviours.FieldType` for custom field types.
  """

  alias MishkaGervaz.Form.Entities.Schema
  alias MishkaGervaz.Helpers

  @type position :: integer() | :first | :last | {:before, atom()} | {:after, atom()}

  @type bound ::
          number()
          | Decimal.t()
          | Date.t()
          | DateTime.t()
          | NaiveDateTime.t()
          | (-> Date.t() | DateTime.t() | NaiveDateTime.t() | number() | Decimal.t() | nil)
          | (map() -> Date.t() | DateTime.t() | NaiveDateTime.t() | number() | Decimal.t() | nil)

  @type t :: %__MODULE__{
          name: atom(),
          type: atom() | module(),
          source: atom() | nil,
          required: boolean(),
          visible: boolean() | (map() -> boolean()),
          show_on: :create | :update | nil,
          restricted: boolean() | (map() -> boolean()),
          default: any(),
          depends_on: atom() | nil,
          virtual: boolean(),
          resource: module() | nil,
          derive_value: (struct() -> any()) | nil,
          options: list() | (-> list()) | (map() -> list()) | nil,
          display_field:
            atom()
            | (struct() -> String.t())
            | (struct(), map() -> String.t())
            | nil,
          search_field: atom() | nil,
          value_field: atom() | nil,
          readonly: boolean() | (map() -> boolean()),
          live_errors: boolean(),
          marks_dirty: boolean(),
          mode: :static | :load_more | :search | :search_multi,
          page_size: pos_integer() | nil,
          load_action: atom() | {atom(), atom()} | nil,
          load: (Ash.Query.t(), map() -> Ash.Query.t()) | nil,
          position: position() | nil,
          include_nil: boolean() | String.t() | (-> String.t()),
          min: bound() | nil,
          max: bound() | nil,
          today: Date.t() | (-> Date.t()) | (map() -> Date.t()) | nil,
          min_chars: integer() | nil,
          max_length: pos_integer() | nil,
          empty: term(),
          auto_fields: boolean(),
          nested_fields: list(),
          add_label: String.t() | nil,
          remove_label: String.t() | nil,
          movable: boolean(),
          row_label:
            atom()
            | (map() -> String.t() | nil)
            | (map(), non_neg_integer() -> String.t() | nil)
            | nil,
          ui: __MODULE__.Ui.t() | nil,
          preload: __MODULE__.Preload.t() | nil,
          type_module: module() | nil,
          __spark_metadata__: map() | nil
        }

  defstruct [
    :name,
    :__identifier__,
    :source,
    type: nil,
    required: false,
    visible: true,
    show_on: nil,
    restricted: false,
    default: nil,
    depends_on: nil,
    virtual: false,
    resource: nil,
    derive_value: nil,
    options: nil,
    display_field: nil,
    search_field: nil,
    value_field: nil,
    readonly: false,
    live_errors: false,
    marks_dirty: true,
    mode: :static,
    page_size: nil,
    load_action: nil,
    load: nil,
    position: nil,
    include_nil: false,
    min: nil,
    max: nil,
    today: nil,
    min_chars: nil,
    max_length: nil,
    empty: nil,
    auto_fields: false,
    nested_fields: [],
    _nested_field_entities: [],
    add_label: nil,
    remove_label: nil,
    movable: false,
    row_label: nil,
    ui: nil,
    preload: nil,
    type_module: nil,
    __spark_metadata__: nil
  ]

  @builtin_field_types [
    :text,
    :password,
    :textarea,
    :number,
    :checkbox,
    :date,
    :time,
    :datetime,
    :select,
    :multi_select,
    :relation,
    :json,
    :key_map,
    :key_list,
    :nested,
    :array_of_maps,
    :string_list,
    :file,
    :hidden,
    :toggle,
    :range,
    :upload,
    :combobox,
    :choice_cards,
    :segmented
  ]

  @opt_schema [
                name: [
                  type: :atom,
                  required: true,
                  doc: "Field identifier."
                ],
                type: [
                  type:
                    {:or,
                     [
                       {:in, [nil | @builtin_field_types]},
                       {:behaviour, MishkaGervaz.Form.Behaviours.FieldType}
                     ]},
                  default: nil,
                  doc:
                    "Field type. Built-in atom, custom module implementing FieldType behaviour, or nil for auto-detection from Ash attribute."
                ],
                source: [
                  type: :atom,
                  doc: "Data source attribute. Defaults to field name."
                ],
                required: [
                  type: :boolean,
                  default: false,
                  doc: "Whether the field is required."
                ],
                show_on: [
                  type: {:in, [:create, :update]},
                  doc: "Only show on specific action mode."
                ],
                default: [
                  type: :any,
                  doc:
                    "The value a create form starts with: drawn in the field's input and saved when it is left. A value the mount's `defaults` gives the field is saved instead. A `:select` with a default draws no empty choice."
                ],
                depends_on: [
                  type: :atom,
                  doc: "Field this depends on (for cascading selects)."
                ],
                virtual: [
                  type: :boolean,
                  default: false,
                  doc: "Virtual field (not in resource attributes)."
                ],
                resource: [
                  type: {:behaviour, Ash.Resource},
                  doc: "Resource module for virtual or relation fields."
                ],
                derive_value: [
                  type: {:fun, 1},
                  doc:
                    "Derives the field's value from the record on edit: `fn record -> value end`. A virtual field's input starts with it, so a number and a unit derived from one stored value draw what the record holds; a `:relation` field takes it as its selection when the record leaves the field `nil`."
                ],
                options: [
                  type: {:or, [{:list, :any}, {:fun, 0}, {:fun, 1}]},
                  doc: """
                  Static options or function returning options.

                  A `:relation` field with no `resource` may take `fn state -> options end`: it is
                  read with the form state each time the field's options load — at init, on search,
                  and when a `depends_on` parent changes — so it can offer what the parent's value
                  (`state.field_values`) allows. Such a field loads at init even while its parent is
                  empty or out of reach; the function decides what an empty parent means.

                  A `:key_map` or `:key_list` field may take `fn state -> keys end`: it is read with
                  the form state each time the field is drawn and each time its params are read, so
                  the keys can follow `state.defaults`. See `MishkaGervaz.Form.Types.Field.KeyMap`.

                  A `:select` or `:multi_select` field may take `fn state -> options end`: it is
                  read with the form state each time the field is drawn, so the options can follow
                  what the form holds (`state.form`, `state.defaults`, `state.current_user`). It
                  runs on every draw, so read what it needs from the state or a cache rather than
                  querying. Its options are returned as it gives them, labels untranslated.

                  A `:combobox` field may take `fn state -> options end` as well: it is read with
                  the form state each time the field is drawn, so its suggestions can follow who
                  fills the form and what it holds (a master's picked `state.field_values.site_id`).
                  A list or a zero-arity function is read once, at init. See
                  `MishkaGervaz.Form.Types.Field.Combobox`.

                  A `:choice_cards` or `:segmented` field takes the same list or functions, and each
                  option may also be a keyword list or map with `:label`, `:value`, `:description`
                  (a second line under the label), `:icon` and `:disabled` (`true` draws the
                  option where it is seen but cannot be picked). See
                  `MishkaGervaz.Helpers.choice_options/1`.
                  """
                ],
                display_field: [
                  type: {:or, [:atom, {:fun, 1}, {:fun, 2}]},
                  doc:
                    "What a relation option reads as: an attribute, `fn record -> label end`, or `fn record, state -> label end` given the form state. A record whose attribute is `nil` reads as its id."
                ],
                search_field: [
                  type: :atom,
                  doc: "Field to search on for autocomplete."
                ],
                value_field: [
                  type: :atom,
                  doc:
                    "Attribute to store from selected record instead of :id. For relation fields that need a non-primary-key value."
                ],
                readonly: [
                  type: {:or, [:boolean, {:fun, 1}]},
                  default: false,
                  doc: "Render as read-only. Boolean or `fn state -> boolean end`."
                ],
                marks_dirty: [
                  type: :boolean,
                  default: true,
                  doc:
                    "Whether another value here makes the form hold changes. `false` for a choice that only opens other fields, such as the kind of a new record: a person who picked one and typed nothing is not asked \"Discard your changes?\", and `notify_dirty` tells the page nothing. The value is saved as any other."
                ],
                live_errors: [
                  type: :boolean,
                  default: false,
                  doc:
                    "Show this field's own errors as it is typed, before the first save of a new record, once it holds a value: a check that helps while typing, such as the shape of an IBAN. Other fields still wait for the save."
                ],
                mode: [
                  type: {:in, [:static, :load_more, :search, :search_multi]},
                  default: :static,
                  doc: """
                  How a `:relation` or `:select` field offers its options.

                  A `:relation` reads them all at once (`:static`, drawn as a select), a page at a
                  time (`:load_more`), or a page at a time with a search box (`:search` for one
                  pick, `:search_multi` for many).

                  A `:select` is a native select with `:static`. With `:search` it is drawn and
                  works as a `:relation` in `:search` mode, over its own `options` (a list or a
                  function, as a native select takes): the options whose label holds what is
                  typed, without regard to case, a page of `page_size` at a time with Load more,
                  the picked option kept with its label, and the value posted with the form. Use it
                  for a list too long for a native select, such as countries or currencies. See
                  `MishkaGervaz.Form.Types.Field.Select`.
                  """
                ],
                page_size: [
                  type: :pos_integer,
                  doc:
                    "How many options a page of a paged field shows before its Load more: the records of a `:relation` in `:load_more`, `:search` or `:search_multi` mode, 20 when not set, and the options of a picker over its own `options` (a `:select` in `:search` mode, or a `:relation` with `options` and no `resource` in one of those modes), 15 when not set. A `:multi_select` shows this many choices, and every picked one, and a \"+N more\" press shows the rest; all of them when not set."
                ],
                load_action: [
                  type: {:or, [:atom, {:tuple, [:atom, :atom]}]},
                  doc:
                    "Action to use for loading options. Atom or `{master_action, tenant_action}` tuple. If the action has pagination, it must set `required?: false`."
                ],
                load: [
                  type: {:fun, 2},
                  doc:
                    "Scopes the query that loads the field's options: `fn query, state -> query`."
                ],
                position: [
                  type: :any,
                  doc:
                    "Field position (integer, :first, :last, {:before, :field}, {:after, :field})."
                ],
                include_nil: [
                  type: {:or, [:boolean, :string, {:fun, 0}]},
                  default: false,
                  doc:
                    "Include nil option in select. String or `fn -> gettext(...) end` sets label. A search picker shows it on the first page of the unsearched list, never among a typed search's matches."
                ],
                min: [
                  type:
                    {:or,
                     [
                       :integer,
                       :float,
                       {:struct, Decimal},
                       {:struct, Date},
                       {:struct, DateTime},
                       {:struct, NaiveDateTime},
                       {:fun, 0},
                       {:fun, 1}
                     ]},
                  doc:
                    "Minimum value for number/range fields: an integer, a float or a `Decimal`, so `min Decimal.new(\"0.50\")` bounds a price. For `:date` and `:datetime` fields, the earliest day or time the picker offers and the save takes: a `Date`, `DateTime` or `NaiveDateTime`. A function is read each time the form draws or checks it: `fn -> DateTime.utc_now() end`, or `fn state -> value end` given the form state as `visible` is (`mode`, `current_user`, `master_user?`, `form`, `field_values`), so `fn %{mode: :create} -> DateTime.utc_now(); _state -> nil end` bounds only a new record. `nil` is no bound. Left out on a number or range field, it is the `min` constraint of the field's attribute, when it has one."
                ],
                max: [
                  type:
                    {:or,
                     [
                       :integer,
                       :float,
                       {:struct, Decimal},
                       {:struct, Date},
                       {:struct, DateTime},
                       {:struct, NaiveDateTime},
                       {:fun, 0},
                       {:fun, 1}
                     ]},
                  doc:
                    "Maximum value for number/range fields. For `:date` and `:datetime` fields, the latest day or time the picker offers and the save takes. Given as `min` is; a `Date` takes in the whole day. Left out on a number or range field, it is the `max` constraint of the field's attribute, when it has one."
                ],
                today: [
                  type: {:or, [{:struct, Date}, {:fun, 0}, {:fun, 1}]},
                  doc:
                    "The day the calendar of a `:date` or `:datetime` field marks as today, and opens on while it is empty. A `Date`, `fn -> day end`, or `fn state -> day end` given the form state as `min` is, for a form about a place whose day is not the application's. The day on the application's clock when not set, UTC unless it names one (`MishkaGervaz.Clock`)."
                ],
                max_length: [
                  type: :pos_integer,
                  doc:
                    "The most characters a `:text`, `:textarea`, `:email`, `:password`, `:url` or `:tel` field takes, drawn as the input's `maxlength` so the browser stops there; for a `:string_list`, the most items it holds, and its Add button is off at that count. Left out, it is the `max_length` constraint of the field's attribute, when it has one."
                ],
                empty: [
                  type: :any,
                  doc:
                    "For a `:json` field, the value it draws as a blank box (`[]` or `%{}`), so a field whose attribute defaults to an empty list or map reads as empty instead of `[]`; a blank box is posted as an empty value, which the attribute must take. Left out, only `nil` is blank."
                ],
                min_chars: [
                  type: :integer,
                  doc: "Minimum characters before search triggers."
                ],
                auto_fields: [
                  type: :boolean,
                  default: false,
                  doc:
                    "When true with explicit nested_field entries, auto-detect remaining fields from the resource and merge with overrides."
                ],
                nested_fields: [
                  type: {:list, :any},
                  default: [],
                  doc: "Fields for nested/embedded forms."
                ],
                add_label: [
                  type: {:or, [:string, {:fun, 0}]},
                  doc:
                    "Label for add button in array/nested/string_list fields. String or `fn -> gettext(...) end`."
                ],
                remove_label: [
                  type: {:or, [:string, {:fun, 0}]},
                  doc:
                    "Label for remove button in array/nested/string_list fields. String or `fn -> gettext(...) end`."
                ],
                movable: [
                  type: :boolean,
                  default: false,
                  doc:
                    "Whether the rows of a `:nested` list can be put in another order: each row's head gets a \"Move up\" and a \"Move down\" button, one place a press, by mouse, touch or keyboard, and the focus follows the row. The rows are saved in the order they stand. A read-only field draws none."
                ],
                row_label: [
                  type: {:or, [:atom, {:fun, 1}, {:fun, 2}]},
                  doc: """
                  What the head of each row of a `:key_list` or `:nested` field reads, in place of
                  the row's number (a `:nested` row otherwise reads the field's name and number). A key's name, `row_label :currency`, reads that key's value, so a list of
                  amounts shows "USD" and "EUR" rather than "1" and "2". Or `fn row -> label end`, or
                  `fn row, index -> label end` with the row's index from 0; the row arrives with
                  string keys, whether it was posted or read off a saved record. A row whose label
                  is `nil` or blank, a row just added, reads "New" until its key is chosen; every
                  row reads its number when `row_label` is not set.
                  The label also names the row's group for a screen reader. See
                  `MishkaGervaz.Form.Types.Field.KeyList.row_label/3`.
                  """
                ]
              ] ++ Schema.access_predicates()

  @doc false
  def opt_schema, do: @opt_schema

  @doc """
  Transform the field after DSL compilation.

  Sets defaults, resolves the type_module, and extracts nested entities.
  """
  def transform(%__MODULE__{} = field) do
    field =
      field
      |> maybe_set_virtual()
      |> Helpers.extract_singleton_entity(:ui)
      |> Helpers.extract_singleton_entity(:preload)
      |> extract_nested_field_entities()
      |> promote_ui_labels()
      |> maybe_set_source()
      |> resolve_type_module()

    {:ok, field}
  end

  def transform(field), do: {:ok, field}

  defp maybe_set_virtual(%{type: :upload} = field), do: %{field | virtual: true}
  defp maybe_set_virtual(field), do: field

  defp extract_nested_field_entities(%{_nested_field_entities: entities} = field)
       when is_list(entities) and entities != [] do
    %{field | nested_fields: entities, _nested_field_entities: []}
  end

  defp extract_nested_field_entities(field), do: field

  defp promote_ui_labels(%{ui: %{add_label: _, remove_label: _} = ui} = field) do
    field
    |> maybe_promote(:add_label, ui.add_label)
    |> maybe_promote(:remove_label, ui.remove_label)
  end

  defp promote_ui_labels(field), do: field

  defp maybe_promote(field, key, ui_val) do
    if ui_val && !Map.get(field, key), do: Map.put(field, key, ui_val), else: field
  end

  defp maybe_set_source(%{source: nil, name: name} = field), do: %{field | source: name}
  defp maybe_set_source(field), do: field

  defp resolve_type_module(%{type: type} = field) when not is_nil(type) do
    type_module = MishkaGervaz.Form.Types.Field.get_or_passthrough(type)
    %{field | type_module: type_module}
  end

  defp resolve_type_module(field), do: field
end

defmodule MishkaGervaz.Form.Entities.Field.Ui do
  @moduledoc """
  UI/presentation configuration for a `MishkaGervaz.Form.Entities.Field`
  — label, placeholder, description, icon, CSS classes, debounce
  override, grid span, plus add/remove labels for repeater controls.

  `empty_text` is the line a searchable list reads when it holds no
  option, for a `:relation` field in `:search` (a search select),
  `:search_multi` or `:load_more` mode, and for a `:select` in `:search` mode.
  `no_match_text` is the line the same list reads while a typed search
  matches nothing; `empty_text` when not set:

      field :category_id, :relation do
        mode :search_multi

        ui do
          empty_text fn -> gettext("No categories yet") end
          no_match_text fn -> gettext("No category matches") end
        end
      end

  The `extra` map is the escape hatch for template-specific options
  that don't deserve a first-class schema key.
  """

  @type t :: %__MODULE__{
          label: String.t() | (-> String.t()) | nil,
          placeholder: String.t() | nil,
          description: String.t() | (-> String.t()) | (map() -> String.t()) | nil,
          note: String.t() | (-> String.t()) | nil,
          icon: String.t() | nil,
          class: String.t() | nil,
          wrapper_class: String.t() | nil,
          label_class: String.t() | nil,
          debounce: integer() | nil,
          span: pos_integer() | nil,
          rows: integer() | nil,
          step: number() | nil,
          first_day_of_week:
            :monday | :tuesday | :wednesday | :thursday | :friday | :saturday | :sunday | nil,
          autocomplete: String.t() | nil,
          prefix: String.t() | (-> String.t()) | nil,
          suffix: String.t() | (-> String.t()) | nil,
          add_label: String.t() | (-> String.t()) | nil,
          remove_label: String.t() | (-> String.t()) | nil,
          disabled_prompt: String.t() | (-> String.t()) | nil,
          empty_text: String.t() | (-> String.t()) | nil,
          no_match_text: String.t() | (-> String.t()) | nil,
          extra: map() | (map() -> map()),
          __spark_metadata__: map() | nil
        }

  defstruct label: nil,
            placeholder: nil,
            description: nil,
            note: nil,
            icon: nil,
            class: nil,
            wrapper_class: nil,
            label_class: nil,
            debounce: nil,
            span: nil,
            rows: nil,
            step: nil,
            first_day_of_week: nil,
            autocomplete: nil,
            prefix: nil,
            suffix: nil,
            add_label: nil,
            remove_label: nil,
            disabled_prompt: nil,
            empty_text: nil,
            no_match_text: nil,
            extra: %{},
            __spark_metadata__: nil

  @opt_schema [
    label: [
      type: {:or, [:string, {:fun, 0}]},
      doc: "Field label. String or `fn -> gettext(...) end` for i18n."
    ],
    placeholder: [
      type: {:or, [:string, {:fun, 0}]},
      doc: "Placeholder text. String or `fn -> gettext(...) end` for i18n."
    ],
    description: [
      type: {:or, [:string, {:fun, 0}, {:fun, 1}]},
      doc:
        "Help text below the field, drawn under any field type. String, `fn -> gettext(...) end` for i18n, or `fn state -> text end` given the form state each time the field is drawn, so the help can name what the mount's `defaults` hold (`\"Up to $12.00.\"`)."
    ],
    note: [
      type: {:or, [:string, {:fun, 0}]},
      doc:
        "Text beside a `:toggle` or `:checkbox` field's control, inside its label, so a click on it flips the control: what switching it on does. String or `fn -> gettext(...) end`."
    ],
    icon: [
      type: :string,
      doc: "Icon name (e.g. hero icon)."
    ],
    class: [
      type: :string,
      doc:
        "The classes of the field's control (its input, select, toggle…), in place of the `field_class` of the form's `presentation` `theme` and of the UI adapter's own."
    ],
    wrapper_class: [
      type: :string,
      doc:
        "The classes of the field's wrapper, the box holding its label, control, errors and help, in place of the UI adapter's own (`field_wrapper/1`'s `:class`)."
    ],
    label_class: [
      type: :string,
      doc:
        "The classes of the field's label, in place of the `label_class` of the form's `presentation` `theme` and of the UI adapter's own. The rest of the field's wrapper is unchanged."
    ],
    debounce: [
      type: :integer,
      doc: "Debounce milliseconds for validation."
    ],
    span: [
      type: :pos_integer,
      doc: "Grid column span (1-4); wider than its grid, it takes the grid's columns."
    ],
    rows: [
      type: :integer,
      doc: "Number of rows for textarea."
    ],
    step: [
      type: {:or, [:integer, :float]},
      doc:
        "Step value for a `:range` field. A `:number` field is drawn as a text input and takes no step. For a `:datetime` or `:time` field, the minutes between the times its picker offers (`15` gives :00, :15, :30 and :45)."
    ],
    first_day_of_week: [
      type: {:in, [:monday, :tuesday, :wednesday, :thursday, :friday, :saturday, :sunday]},
      doc:
        "The day a `:date` or `:datetime` field's calendar starts each week on. Monday when not set."
    ],
    autocomplete: [
      type: :string,
      doc: "HTML autocomplete attribute value."
    ],
    prefix: [
      type: {:or, [:string, {:fun, 0}]},
      doc:
        "A unit drawn at the start of a `:text`, `:password` or `:number` field's input, such as `\"USD\"` or `\"https://\"`. Only shown: it is not part of the value. String or `fn -> gettext(...) end`."
    ],
    suffix: [
      type: {:or, [:string, {:fun, 0}]},
      doc:
        "A unit drawn at the end of a `:text`, `:password` or `:number` field's input, such as `\"%\"` or `\"days\"`. Only shown: it is not part of the value. String or `fn -> gettext(...) end`."
    ],
    add_label: [
      type: {:or, [:string, {:fun, 0}]},
      doc:
        "Label for add button in array/nested/string_list fields. String or `fn -> gettext(...) end`."
    ],
    remove_label: [
      type: {:or, [:string, {:fun, 0}]},
      doc:
        "Label for remove button in array/nested/string_list fields. String or `fn -> gettext(...) end`."
    ],
    disabled_prompt: [
      type: {:or, [:string, {:fun, 0}]},
      doc: "Prompt text shown when field is disabled."
    ],
    empty_text: [
      type: {:or, [:string, {:fun, 0}]},
      doc:
        "The line the open list of a `:relation` field in `:search` (a search select), `:search_multi` or `:load_more` mode, or of a `:select` in `:search` mode, reads when it holds no option, such as `\"No categories yet\"`. String or `fn -> gettext(...) end`. \"No records found\" when not set."
    ],
    no_match_text: [
      type: {:or, [:string, {:fun, 0}]},
      doc:
        "The line the same open list as `empty_text`'s reads while a typed search matches nothing, such as `\"No category matches\"`, so `empty_text` can say there is nothing to pick at all. String or `fn -> gettext(...) end`. `empty_text` when not set."
    ],
    extra: [
      type: {:or, [:map, {:fun, 1}]},
      default: %{},
      doc:
        "Additional options for the field type, handed to the UI adapter as `extra`. A map, or `fn state -> map end` read each time the field is drawn, so an option may follow what the form holds, such as a code field's language taken from another field (`state.form.params[\"language\"]`). Only a field of one value takes a function; a `:nested` field's extra stays a map."
    ]
  ]

  @doc false
  def opt_schema, do: @opt_schema

  @doc false
  def transform(ui), do: {:ok, ui}
end

defmodule MishkaGervaz.Form.Entities.Field.Preload do
  @moduledoc """
  Three-tier preload configuration for a relation `Field`.

  Supports separate preload lists for all users (`always`), master
  users (`master`), and tenant users (`tenant`), allowing fine-grained
  control over which relationships are eagerly loaded based on the
  current user's access level. Each list accepts atoms or
  `{source, alias}` tuples — the `:always` list is always read; the
  `:master` and `:tenant` lists are merged in based on
  `state.master_user?`.

  Mirrors the resource-level `MishkaGervaz.Form.Dsl.Source`
  preload block but scoped to a single relation field.
  """

  @preload_item_type {:or, [:atom, {:tuple, [:atom, :atom]}]}

  @type t :: %__MODULE__{
          always: [atom() | {atom(), atom()}],
          master: [atom() | {atom(), atom()}],
          tenant: [atom() | {atom(), atom()}],
          __spark_metadata__: map() | nil
        }

  defstruct always: [],
            master: [],
            tenant: [],
            __spark_metadata__: nil

  @opt_schema [
    always: [
      type: {:list, @preload_item_type},
      default: [],
      doc: "Always preload these relationships."
    ],
    master: [
      type: {:list, @preload_item_type},
      default: [],
      doc: "Additional preloads for master users."
    ],
    tenant: [
      type: {:list, @preload_item_type},
      default: [],
      doc: "Additional preloads for tenant users."
    ]
  ]

  @doc false
  def opt_schema, do: @opt_schema

  @doc false
  def transform(preload), do: {:ok, preload}
end
