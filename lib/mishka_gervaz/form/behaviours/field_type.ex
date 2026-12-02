defmodule MishkaGervaz.Form.Behaviours.FieldType do
  @moduledoc """
  Behaviour for form field type renderers.

  A field type is a module that knows how to render an input, sanitize and
  parse incoming params, validate the resulting value, and supply a default
  UI configuration. The DSL accepts either a built-in token (`:text`,
  `:textarea`, `:select`, …) or a module implementing this behaviour.

  ## Example

      defmodule MyApp.FieldTypes.Color do
        @behaviour MishkaGervaz.Form.Behaviours.FieldType
        use Phoenix.Component

        @impl true
        def render(assigns, _config) do
          ~H\"\"\"
          <input type="color" name={@name} value={@value} />
          \"\"\"
        end

        @impl true
        def sanitize(value, _config), do: value

        @impl true
        def parse_params(value, _config), do: value

        @impl true
        def validate(value, _config), do: {:ok, value}

        @impl true
        def default_ui, do: %{type: :color}
      end

  Then use in DSL:

      field :background_color, MyApp.FieldTypes.Color

  Built-in implementations live under `MishkaGervaz.Form.Types.Field.*`
  (e.g. `MishkaGervaz.Form.Types.Field.Hidden`,
  `MishkaGervaz.Form.Types.Field.Relation`) and serve as reference
  implementations.

  See `MishkaGervaz.Form.Behaviours.Template`,
  `MishkaGervaz.Form.Entities.Field`, and the `MishkaGervaz.Form.Types.Field`
  directory.
  """

  @typedoc "Phoenix LiveView assigns map passed to `render/2`."
  @type assigns :: map()

  @typedoc "Field configuration map produced by the DSL."
  @type config :: map()

  @typedoc "Result of a Phoenix render."
  @type rendered :: Phoenix.LiveView.Rendered.t()

  @doc """
  Render the form field input.

  The Standard template calls it for a field whose type is this module, inside the field's label
  and errors. The built-in types are drawn by the template itself.

  ## Parameters

  - `assigns` — Phoenix assigns with field data: `:name`, `:id` and `:value` of the input,
    `:placeholder`, `:disabled`, `:module` (the form's UI adapter) and the form's own assigns
  - `config`  — field configuration map from the DSL
  """
  @callback render(assigns(), config()) :: rendered()

  @doc """
  Validate a field value.

  Returns `{:ok, value}` for valid values or `{:error, message}` for invalid. It runs on each change
  and on save: `message` is shown under the field, and a save it refuses writes nothing. A message
  with `%{key}` placeholders is given as `{:error, {message, vars}}`, filled from `vars` after it is
  translated, as an Ash error's is.

  A message that is a phrase, such as `"must be %{max} or less"`, is joined to the field's label
  ("Seats must be 10 or less"); one that ends a sentence is shown as written. When the action also
  refuses the field in a sentence of its own, that sentence is shown instead; a phrase the action
  gives for it, such as Ash's own `"is invalid"`, gives way to this message.
  """
  @callback validate(value :: any(), config()) ::
              {:ok, any()} | {:error, String.t() | {String.t(), keyword()}}

  @doc """
  Parse a raw parameter value into the expected type.
  """
  @callback parse_params(raw_value :: any(), config()) :: any()

  @doc """
  Sanitize a raw parameter value for this field type.

  Called before validation/submission. It tidies a value, such as trimming the spaces around a
  text field's, and never changes what a person meant: a value the field cannot take is refused
  by `validate/2` with a message, so it stays in the field as typed. Textarea / json / nested
  fields pass through unchanged.
  """
  @callback sanitize(value :: any(), config()) :: any()

  @doc """
  Return the default UI configuration for this field type.
  """
  @callback default_ui() :: map()

  @doc """
  `true` when `render/2` draws one input per key of a map, as a `:key_map` does, and draws each
  key's errors under it.

  An error the action adds on one key, worded as Ash words an error inside a map
  (`field: :url, path: [:settings]`, or `field: "url"`), then reaches `render/2` in
  `assigns.key_errors`, a map from the key's name as a string to its messages, each joined to the
  key's label from `options` (`MishkaGervaz.Form.Types.Field.KeyMap.keys/2`), and is not drawn
  under the whole field. A type that leaves it out, or returns `false`, has such errors drawn
  under the whole field, each joined to its key's name. Draw one with the adapter's `field_error`:

      <MishkaGervaz.Helpers.dynamic_component
        :if={@key_errors[row.name]}
        module={@module}
        function={:field_error}
        errors={@key_errors[row.name]}
      />
  """
  @callback key_errors?() :: boolean()

  @optional_callbacks [validate: 2, parse_params: 2, sanitize: 2, default_ui: 0, key_errors?: 0]
end
