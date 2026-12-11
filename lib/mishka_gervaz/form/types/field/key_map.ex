defmodule MishkaGervaz.Form.Types.Field.KeyMap do
  @moduledoc """
  Map field type whose keys are declared, drawn as one control per key.

  Use it for a constrained-map column whose shape is fixed and small — a Phoenix attribute's
  `opts`, a set of feature switches, a pair of coordinates. Use `:json` instead when the keys are
  not known ahead of time.

  Each declared key is rendered through the form's UI adapter in the control its `:type` asks for,
  and the field hands back a plain map with string keys.

  ## Example

  As a field of its own, over a `:map` column:

      field :settings, :key_map do
        options [
          [name: :theme, type: :select, options: ~w(light dark), label: "Theme"],
          [name: :compact, type: :toggle, label: "Compact"]
        ]
      end

  Or as a sub-field of a nested row, which is where a Phoenix attribute's `opts` lives:

      nested_field :opts, :key_map do
        options [
          [name: :required, type: :toggle, label: "Required"],
          [name: :default, type: :text, label: "Default", placeholder: "e.g. medium"],
          [name: :doc, type: :text, label: "What it is for"]
        ]
      end

  ## Declaring keys

  Keys are read from `options`, the same place a `:select` keeps the list it offers. Each key is a
  keyword list or a map:

  | Key            | Required      | Meaning                                                     |
  |----------------|---------------|-------------------------------------------------------------|
  | `:name`        | yes           | the key written into the map                                 |
  | `:type`        | no (`:text`)  | `:text`, `:textarea`, `:toggle`, `:checkbox`, `:number`, `:select`, `:json`, `:password` |
  | `:label`       | no            | shown above the control; humanized from `:name` otherwise    |
  | `:placeholder` | no            | placeholder text, or the empty option's label on a `:select`, "Choose" when unset or one of its options |
  | `:options`     | for `:select` | the choices, as `{label, value}` pairs or bare values        |
  | `:mode`        | no (`:static`) | `:search` draws a `:select` key as a search picker, for a long list such as currencies (see below) |
  | `:page_size`   | no (15)       | the options a page of a `:search` key's list shows            |
  | `:required`    | no (`false`)  | marks the key's label as a required field's label is marked  |
  | `:span`        | no (1)        | `2` gives the key the whole row from `sm` up, as a `:textarea` always has: a `:search` key whose options are long lines reads them on one line each |

  ## A long list in a key: `mode: :search`

  A `:select` key with `mode: :search` is drawn as the search picker of a `:select` field in
  `:search` mode (`MishkaGervaz.Form.Types.Field.Select`), in a top-level `:key_map` field and in
  each row of a top-level `:key_list` field: the options whose label holds what is typed, without
  regard to case, `page_size` at a time with Load more, the picked option shown by its label, and
  its value posted with the row as the native select's is. A key that is not `:required` draws the
  clear button while a value is picked. Its events are
  `MishkaGervaz.Form.Web.Events.KeyPickerHandler`'s. A key list inside a `:nested` row draws a
  native select.

      field :currency_options, :key_list do
        options [
          [name: :currency, type: :select, mode: :search, options: ~w(USD EUR GBP JPY)],
          [name: :amount, type: :number]
        ]
      end

  ## Keys from the form state

  A field of its own may take `options fn state -> keys end` in place of a list. The form reads it
  with its state each time the field is drawn and each time its params are read, so one form can
  draw different keys for different openings. A page that opens one create form per source passes
  the source in `defaults`, and each source supplies its keys as data:

      field :settings, :key_map do
        options fn state -> MyApp.Sources.keys(state.defaults[:source]) end
      end

      send_update(MishkaGervaz.Form.Web.Live,
        id: "connection-form",
        defaults: %{source: "wordpress"},
        reset: true
      )

  A key the function no longer names is dropped from what the form saves. A sub-field of a nested
  row takes a list only.

  ## A password key

  `:password` draws the key through the UI adapter's `password_input`, with `autocomplete="off"`.
  What the key holds is never written back into the page: the control starts empty each time the
  form opens, the browser keeps what is typed into it while the form is open, and a key left empty
  is dropped like any blank key, so a form that edits a record asks for it again.

  ## A key that may hold a map or a list

  `:json` is a text control for a key whose value is usually text but may be a map, a list, a number
  or a boolean — a Phoenix attribute's `default`, which is `"medium"` on one attribute and `%{}` on
  another. A text control cannot draw a map at all, and one drawn as text would be saved back as
  text, so the attribute that wanted `%{}` would get the string `"%{}"`. A `:json` key is shown and
  read as the `:json` field type shows and reads its value (`MishkaGervaz.Form.Types.Field.Json`): a
  map or a list is shown as JSON, and what is typed is read as JSON when it is JSON (`{}`, `[1]`,
  `5`, `true`) and kept as text when it is not (`medium`).

  ## An error on one key

  An error the action adds on one key, worded as Ash words an error inside a map, on the key with
  the map as its path, is drawn under that key's own input, joined to the key's label ("Address
  must start with http"), while typing with `live_errors true` and after a refused save:

      Ash.Changeset.add_error(changeset,
        Ash.Error.Changes.InvalidAttribute.exception(
          field: :url,
          path: [:settings],
          message: "must start with http"
        )
      )

  An error on the field itself (`field: :settings`) is drawn under the whole field.

  ## Blank keys are dropped

  A key left blank is omitted from the stored map rather than written as `""`, and a toggle left
  off is omitted rather than written as `false`, so "not set" stays distinct from "set to nothing".

  Each key is cast to its declared type before blanks are dropped, as a nested row's sub-fields
  are (`MishkaGervaz.Form.Types.Field.Nested`): a `:toggle` or `:checkbox` key is a boolean, a
  `:number` key an integer or a float, and a `:json` key the value its JSON spells. So a key map
  posts `%{"timeout_ms" => 750, "follow" => true}`, whether it is a field of its own or a nested
  row's.

  See `MishkaGervaz.Form.Behaviours.FieldType`, `MishkaGervaz.Form.Types.Field`, and
  `MishkaGervaz.Form.Types.Field.KeyList` for the repeating version.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  @typedoc "One declared key, as written in `options`."
  @type key :: keyword() | map()

  @impl true
  def render(assigns, _config), do: assigns

  @impl true
  def parse_params(value, config) when is_map(value) and not is_struct(value) do
    for key <- keys(config),
        raw = Map.get(value, to_string(key.name), Map.get(value, key.name)),
        not is_nil(raw),
        cast = cast(raw, key),
        not blank?(cast),
        into: %{},
        do: {to_string(key.name), cast}
  end

  def parse_params(value, _config), do: value

  @impl true
  def default_ui, do: %{type: :key_map}

  @doc """
  The declared keys, normalised to maps with `:name`, `:type`, `:label`, `:placeholder`,
  `:options`, `:mode`, `:page_size`, `:required` and `:span`.

  Reads `:keys` if the config carries one, `:options` otherwise. Keys with no `:name` are dropped,
  and so is `fn state -> keys end`, which only `keys/2` can read.

      iex> MishkaGervaz.Form.Types.Field.KeyMap.keys(%{options: [[name: :doc]]})
      [
        %{
          name: :doc,
          type: :text,
          label: nil,
          placeholder: nil,
          options: [],
          mode: :static,
          page_size: nil,
          required: false,
          span: 1
        }
      ]
  """
  @spec keys(map() | keyword() | nil) :: [map()]
  def keys(config) do
    config
    |> fetch(:keys)
    |> case do
      nil -> fetch(config, :options)
      declared -> declared
    end
    |> List.wrap()
    |> Enum.map(&normalise/1)
    |> Enum.reject(&is_nil(&1.name))
  end

  @doc """
  `keys/1`, with `options fn state -> keys end` read with the form `state`.
  """
  @spec keys(map() | keyword() | nil, map()) :: [map()]
  def keys(config, state) do
    case fetch(config, :options) do
      declare when is_function(declare, 1) -> keys(%{options: declare.(state)})
      _declared -> keys(config)
    end
  end

  defp normalise(key) when is_list(key), do: key |> Map.new() |> normalise()

  defp normalise(%{} = key) do
    %{
      name: key[:name] || key["name"],
      type: key[:type] || key["type"] || :text,
      label: key[:label] || key["label"],
      placeholder: key[:placeholder] || key["placeholder"],
      options: key[:options] || key["options"] || [],
      mode: key[:mode] || key["mode"] || :static,
      page_size: key[:page_size] || key["page_size"],
      required: (key[:required] || key["required"]) == true,
      span: if((key[:span] || key["span"]) == 2, do: 2, else: 1)
    }
  end

  defp normalise(_other), do: %{name: nil}

  defp fetch(config, key) when is_map(config), do: Map.get(config, key)
  defp fetch(config, key) when is_list(config), do: Keyword.get(config, key)
  defp fetch(_config, _key), do: nil

  # A `:json` key is read as the `:json` field type reads its text (`MishkaGervaz.Form.Types.Field.Json`):
  # JSON becomes the value it spells, and text that is not JSON is kept as it came.
  defp cast(raw, %{type: :json}), do: MishkaGervaz.Form.Types.Field.Json.parse_params(raw, %{})

  # A toggle, a checkbox or a number is read as a nested row reads it
  # (`MishkaGervaz.Form.Types.Field.Nested`), so a key map posts `true` and `750`, not `"true"` and
  # `"750"`, and a toggle left off is `false` and dropped.
  defp cast(raw, %{type: type} = key) when type in [:checkbox, :toggle, :number],
    do: MishkaGervaz.Form.Types.Field.Nested.cast_value(raw, key)

  defp cast(raw, _key), do: raw

  defp blank?(nil), do: true
  defp blank?(false), do: true
  defp blank?(value) when is_binary(value), do: String.trim(value) == ""
  defp blank?(_value), do: false
end
