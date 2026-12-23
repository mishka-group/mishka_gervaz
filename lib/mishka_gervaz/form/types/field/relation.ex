defmodule MishkaGervaz.Form.Types.Field.Relation do
  @moduledoc """
  Relation field type for selecting related records in forms.

  Follows the same pattern as `MishkaGervaz.Table.Types.Filter.Relation`.

  ## Modes
  - `:static` - Load all options at once (default, for small datasets)
  - `:load_more` - Paginated with "Load more" button
  - `:search` - Searchable single select; a field that is not `required` shows a clear button (×)
    while a value is picked
  - `:search_multi` - Searchable multi select

  A relation with `options` and no `resource` offers those options; in a paged mode they are
  searched and paged in memory, 15 at a time when `page_size` is not set. For a plain value with a
  long list of choices, such as a country code, a `:select` in `:search` mode is the same picker
  (`MishkaGervaz.Form.Types.Field.Select`).

  ## Examples

      field :site_id, :relation do
        mode :static
        display_field :name
      end

      field :category_id, :relation do
        mode :search_multi
        search_field :name
        min_chars 1
      end

  ## Why the rendered ids carry the form's id

  Every DOM id this type hands the adapter is scoped by the id of the form component that is
  rendering it — `:table_id` (the adapter's name for "the scope this control belongs to") comes
  from `state_assigns.form_id`, and `:id` comes from the Phoenix form field, which already carries
  the form's id. A page may mount two `MishkaGervaz.Form.Web.Live` components whose resources
  share a field name — `/admin/dashboard/runtime/medias` mounts one for
  `MishkaCmsCore.Runtime.Media` and one for `MishkaCmsCore.Runtime.MediaCategory`, and both have a
  `site_id` relation. Scoped only by field name, both would render `search-select--site_id`, and
  morphdom — which matches by id before anything else — would be free to patch one form's dropdown
  with the other form's markup.

  See `MishkaGervaz.Form.Behaviours.FieldType`,
  `MishkaGervaz.Form.Types.Field`, and the table-side counterpart
  `MishkaGervaz.Table.Types.Filter.Relation`.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType
  use MishkaGervaz.Messages
  import MishkaGervaz.Helpers, only: [resolve_label: 1]

  @impl true
  def render(assigns, _config), do: assigns

  @impl true
  def parse_params(value, _config), do: value

  @impl true
  def default_ui, do: %{type: :relation}

  @doc """
  Renders the relation field input by building assigns and calling the UI adapter. A `:select` in
  `:search` mode (`MishkaGervaz.Form.Types.Field.Select.search?/1`) is drawn here too, as a
  relation in `:search` mode over its own options, its hidden input named `form[<field>]` so the
  pick is posted with the form.

  A `:search` picker of a field that is not `required` and not read-only hands the adapter
  `clearable: true`, so it draws its clear button (×) while a value is picked.

  Delegates to the appropriate UI adapter function based on mode:
  - `:static` → `ui.select/1`, with the empty choice `MishkaGervaz.Form.Types.Field.Select.prompt/1`
    gives the field
  - `:search` → `ui.search_select/1`
  - `:load_more` → `ui.load_more_select/1`
  - `:search_multi` → `ui.multi_select/1`

  The searchable modes hand the adapter the field's `ui` `empty_text`, resolved and translated as
  its placeholder is, for the line the open list reads when it holds no option, and its `ui`
  `no_match_text` the same way, for the line it reads while a typed search matches nothing; `nil`
  keeps the adapter's own words.

  `ui.select/1` is named after the form field, `form[<field>]`, and shows the field's value in
  `field_values`, or the form's value when `field_values` holds none.
  """
  @spec render_input(map(), map(), map(), module()) :: Phoenix.LiveView.Rendered.t()
  def render_input(field, rel_data, state_assigns, ui) do
    mode = Map.get(field, :mode, :static)
    assigns = build_assigns(field, rel_data, state_assigns, mode)

    case mode do
      :static -> ui.select(with_prompt(assigns, field))
      :search -> ui.search_select(assigns)
      :load_more -> ui.load_more_select(assigns)
      :search_multi -> ui.multi_select(assigns)
      _ -> ui.select(with_prompt(assigns, field))
    end
  end

  defp with_prompt(assigns, field),
    do: Map.put(assigns, :prompt, MishkaGervaz.Form.Types.Field.Select.prompt(field))

  defp build_assigns(field, rel_data, state_assigns, mode) do
    option_list = Map.get(rel_data, :options, [])
    readonly = state_assigns[:readonly] || false
    disabled = Map.get(field, :disabled, false) || readonly

    base = %{
      name: field.name,
      filter_name: field.name,
      field: state_assigns[:form_field],
      id: input_id(state_assigns, field),
      table_id: state_assigns[:form_id],
      options: option_list,
      placeholder: resolve_label(get_ui(field, :placeholder)) || placeholder(mode),
      empty_text: resolve_label(get_ui(field, :empty_text)),
      no_match_text: resolve_label(get_ui(field, :no_match_text)),
      icon: get_ui(field, :icon),
      has_more?: Map.get(rel_data, :has_more?, false),
      loading?: Map.get(rel_data, :loading?, false),
      dropdown_open?: if(readonly, do: false, else: Map.get(rel_data, :dropdown_open?, false)),
      disabled: disabled,
      myself: state_assigns[:myself],
      aria_invalid: state_assigns[:aria_invalid],
      aria_describedby: state_assigns[:aria_describedby]
    }

    merged =
      case mode do
        :search_multi ->
          Map.merge(base, %{
            selected: normalize_selected(state_assigns[:field_values], field.name),
            selected_options: Map.get(rel_data, :selected_options, []),
            show_selected: true,
            search_event: nil,
            min_chars: Map.get(field, :min_chars, 1),
            debounce: get_ui(field, :debounce, 300),
            search_term: Map.get(rel_data, :search_term)
          })

        m when m in [:search, :load_more] ->
          value = Map.get(state_assigns[:field_values] || %{}, field.name, "")

          Map.merge(base, %{
            name: picker_name(state_assigns, field),
            value: value,
            clearable: m == :search and not disabled and not Map.get(field, :required, false),
            selected_options: Map.get(rel_data, :selected_options, []),
            search_event: nil,
            min_chars: Map.get(field, :min_chars, 1),
            debounce: get_ui(field, :debounce, 300),
            search_term: Map.get(rel_data, :search_term),
            drawn: Map.get(rel_data, :drawn, 0)
          })

        _ ->
          Map.merge(base, %{
            name: select_name(state_assigns, field),
            value: select_value(state_assigns, field.name)
          })
      end

    Map.put(merged, :__changed__, Map.new(Map.keys(merged), &{&1, true}))
  end

  @doc """
  Whether `field` is a relation drawn as a plain select: `:static`, the default, or a mode this
  type does not know.

  The select posts its pick with the form's own params, as `form[<field>]`, and
  `MishkaGervaz.Form.Web.Events.put_select_picks/2` writes it into `state.field_values` on every
  `validate` and `save`.
  """
  @spec select_mode?(map()) :: boolean()
  def select_mode?(%{type: :relation} = field),
    do: Map.get(field, :mode, :static) not in [:search, :load_more, :search_multi]

  def select_mode?(_field), do: false

  # A search select posts its pick with the form's own params, `form[<field>]`, as a native select
  # does; a relation's pick reaches them from `field_values`.
  defp picker_name(state_assigns, %{type: :select} = field), do: select_name(state_assigns, field)
  defp picker_name(_state_assigns, field), do: field.name

  defp select_name(%{form_field: %{name: name}}, _field) when is_binary(name) and name != "",
    do: name

  defp select_name(_state_assigns, field), do: field.name

  defp select_value(state_assigns, name) do
    case Map.get(state_assigns[:field_values] || %{}, name) do
      value when value not in [nil, ""] -> value
      _ -> state_assigns[:current_value] || ""
    end
  end

  defp input_id(%{form_field: %{id: id}}, _field) when is_binary(id) and id != "", do: id

  defp input_id(%{form_id: form_id}, field) when is_binary(form_id),
    do: "#{form_id}-#{field.name}"

  defp input_id(_state_assigns, field), do: "form-#{field.name}"

  defp normalize_selected(field_values, field_name) do
    case Map.get(field_values || %{}, field_name) do
      nil -> []
      "" -> []
      values when is_list(values) -> Enum.reject(values, &(is_nil(&1) or &1 == ""))
      value -> [value]
    end
  end

  # A field's own placeholder, else a search box reads "Search..." and a select "Select...".
  defp placeholder(mode) when mode in [:search, :search_multi, :load_more],
    do: dgettext("mishka_gervaz", "Search...")

  defp placeholder(_mode), do: dgettext("mishka_gervaz", "Select...")

  defp get_ui(field, key, default \\ nil) do
    case Map.get(field, :ui) do
      ui when is_map(ui) -> Map.get(ui, key, default)
      _ -> default
    end
  end
end
