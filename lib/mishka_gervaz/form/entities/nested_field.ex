defmodule MishkaGervaz.Form.Entities.NestedField do
  @moduledoc """
  Sub-field declaration inside a `:nested` form field — used for
  embedded resources and constrained `{:array, :map}` attributes.

  Lets you customize each sub-field's type, required-ness, default,
  position, options, and UI without re-declaring the entire embedded
  shape. Sub-fields not explicitly declared are auto-detected when the
  parent field has `auto_fields true`.

  ## Example

      field :items, :nested do
        nested_field :name, :text do
          required true

          ui do
            label "Item name"
            placeholder "e.g. Widget"
          end
        end

        nested_field :count, :number do
          position :last

          ui do
            label "Quantity"
          end
        end
      end

  A sub-field can be drawn in some rows and not others: `visible` takes a function of the row.

      field :rules, :nested do
        nested_field :op, :select do
          options [{"is equal to", "eq"}, {"is empty", "empty"}]
        end

        nested_field :value, :text do
          visible fn row -> row["op"] != "empty" end
        end
      end

  See `MishkaGervaz.Form.Entities.Field` for the parent field,
  `MishkaGervaz.Form.Dsl.Fields` for the surrounding DSL, and
  `MishkaGervaz.Form.Entities.NestedField.Ui` for the `ui` sub-entity.
  """

  alias MishkaGervaz.Helpers

  @builtin_field_types [
    :text,
    :textarea,
    :number,
    :checkbox,
    :date,
    :datetime,
    :select,
    :hidden,
    :toggle,
    :range,
    :json,
    :key_map,
    :key_list
  ]

  @type position :: integer() | :first | :last | {:before, atom()} | {:after, atom()}

  @type t :: %__MODULE__{
          name: atom(),
          type: atom() | nil,
          required: boolean() | nil,
          visible: boolean() | (map() -> boolean()),
          readonly: boolean(),
          default: any(),
          options: list() | nil,
          position: position() | nil,
          ui: __MODULE__.Ui.t() | nil,
          __spark_metadata__: map() | nil
        }

  defstruct [
    :name,
    :__identifier__,
    type: nil,
    required: nil,
    visible: true,
    readonly: false,
    default: nil,
    options: nil,
    position: nil,
    ui: nil,
    __spark_metadata__: nil
  ]

  @opt_schema [
    name: [
      type: :atom,
      required: true,
      doc: "Sub-field name. Must match an attribute on the embedded resource."
    ],
    type: [
      type: {:in, [nil | @builtin_field_types]},
      default: nil,
      doc: "Sub-field type. Nil for auto-detection from embedded attribute."
    ],
    required: [
      type: :boolean,
      doc: "Override required. Nil to auto-detect from `allow_nil?`."
    ],
    visible: [
      type: {:or, [:boolean, {:fun, 1}]},
      default: true,
      doc:
        "Whether this sub-field is drawn. `true` or `false` for every row, or `fn row -> boolean end` " <>
          "to decide per row: the row arrives with string keys and its current values, whether " <>
          "posted or read off a saved record, so `visible fn row -> row[\"op\"] != \"empty\" end` " <>
          "hides the field in a row whose `op` takes no value and draws it again once it does. A " <>
          "sub-field hidden in a row is left out of that row's required check and posts nothing."
    ],
    readonly: [
      type: :boolean,
      default: false,
      doc: "Render as read-only."
    ],
    default: [
      type: :any,
      doc: "Default value for this sub-field."
    ],
    options: [
      type: {:list, :any},
      doc:
        "What this sub-field may contain: the choices for a `:select`, or the declared keys for a " <>
          "`:key_map` or `:key_list` (each `[name:, type:, label:, placeholder:]`)."
    ],
    position: [
      type: :any,
      doc:
        "Position in the nested field list (integer, :first, :last, {:before, :field}, {:after, :field})."
    ]
  ]

  @doc false
  def opt_schema, do: @opt_schema

  @doc false
  def transform(%__MODULE__{} = nested_field) do
    {:ok, Helpers.extract_singleton_entity(nested_field, :ui)}
  end

  def transform(nested_field), do: {:ok, nested_field}
end

defmodule MishkaGervaz.Form.Entities.NestedField.Ui do
  @moduledoc """
  UI/presentation configuration for a
  `MishkaGervaz.Form.Entities.NestedField` — label, placeholder,
  description, CSS class, rows (for textarea sub-fields), grid span,
  and the add/remove button labels a `:key_list` sub-field draws.
  """

  @type t :: %__MODULE__{
          label: String.t() | (-> String.t()) | nil,
          placeholder: String.t() | nil,
          description: String.t() | nil,
          class: String.t() | nil,
          rows: integer() | nil,
          span: pos_integer() | nil,
          add_label: String.t() | (-> String.t()) | nil,
          remove_label: String.t() | (-> String.t()) | nil,
          extra: map(),
          __spark_metadata__: map() | nil
        }

  defstruct label: nil,
            placeholder: nil,
            description: nil,
            class: nil,
            rows: nil,
            span: nil,
            add_label: nil,
            remove_label: nil,
            extra: %{},
            __spark_metadata__: nil

  @opt_schema [
    label: [
      type: {:or, [:string, {:fun, 0}]},
      doc: "Sub-field label. String or `fn -> gettext(...) end`."
    ],
    placeholder: [
      type: {:or, [:string, {:fun, 0}]},
      doc: "Placeholder text. String or `fn -> gettext(...) end` for i18n."
    ],
    description: [
      type: :string,
      doc: "Help text."
    ],
    class: [
      type: :string,
      doc: "CSS classes for this sub-field input."
    ],
    rows: [
      type: :integer,
      doc: "Number of rows for textarea sub-fields."
    ],
    span: [
      type: :pos_integer,
      doc: "Grid column span (1-2)."
    ],
    add_label: [
      type: {:or, [:string, {:fun, 0}]},
      doc: "Label of the button that adds a row to a `:key_list` sub-field."
    ],
    remove_label: [
      type: {:or, [:string, {:fun, 0}]},
      doc: "Label of the button that removes one row of a `:key_list` sub-field."
    ],
    extra: [
      type: :map,
      default: %{},
      doc: "Additional options."
    ]
  ]

  @doc false
  def opt_schema, do: @opt_schema

  @doc false
  def transform(ui), do: {:ok, ui}
end
