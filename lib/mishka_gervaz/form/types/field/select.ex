defmodule MishkaGervaz.Form.Types.Field.Select do
  @moduledoc """
  Single-select dropdown field type. Trims string values on sanitize.

  ## Example

      field :status, :select do
        options [{"Draft", :draft}, {"Published", :published}]
        include_nil "Any"
      end

  ## Blank choice

  A select draws an empty choice ahead of its options according to the field:

    * `ui placeholder` set - the empty choice is labelled with it, required or not
    * `required true`, or a `default` set - no empty choice
    * otherwise - an empty choice labelled "Select..."

  ## A long list: `mode :search`

  A native select of a few hundred options, such as countries or currencies, is hard to use.
  With `mode :search` the field is drawn and works as a `:relation` field in `:search` mode does,
  over its own `options`, with no resource behind it:

      field :country, :select do
        mode :search
        page_size 15
        options fn state -> state.defaults.country_options end
      end

    * the same search box and list, `MishkaGervaz.UIAdapters.Tailwind.search_select/1` with its
      `.SearchSelect` hook, and the same events of
      `MishkaGervaz.Form.Web.Events.RelationHandler`
    * what is typed is searched in the option labels, without regard to case; a group is kept whole
      when its own label holds it, as `MishkaGervaz.Form.Web.DataLoader.RelationLoader.matching_options/2`
      says
    * the list shows `page_size` options at a time (15 when not set) with Load more
    * the picked option keeps its value and its label, a record's value and a mount's `defaults`
      included, and its value is posted with the form's own params (`form[<field>]`)
    * a click outside a shut list changes nothing, as for a relation
    * a field that is not `required` draws a clear button (×) while a value is picked

  `options` takes what a native select takes, a list or a function of no arguments or of the form
  state; a bare value is its own label. `include_nil` adds its empty choice ahead of the first page
  of the list no typed search narrows (a search lists only its matches, so Down and Enter pick one),
  and `ui` `placeholder` and `empty_text` are the box's and the empty list's words, `no_match_text`
  the list's while a typed search matches nothing. A `required` field shows no empty choice and no
  clear button.

  See `MishkaGervaz.Form.Behaviours.FieldType` and `MishkaGervaz.Form.Types.Field`.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType
  use MishkaGervaz.Messages
  import MishkaGervaz.Helpers, only: [resolve_label: 1]

  @impl true
  def render(assigns, _config), do: assigns

  @impl true
  def validate(value, _config), do: {:ok, value}

  @impl true
  def parse_params(value, _config), do: value

  @impl true
  def sanitize(value, _config) when is_binary(value), do: String.trim(value)
  def sanitize(value, _config), do: value

  @impl true
  def default_ui, do: %{type: :select}

  @doc """
  Whether `field` is a `:select` drawn as a search picker, `mode :search` (see the moduledoc).
  """
  @spec search?(map()) :: boolean()
  def search?(%{type: :select, mode: :search}), do: true
  def search?(_field), do: false

  @doc """
  The label of the empty choice a form select draws ahead of its options, or `nil` when it draws
  none.

  Takes the field map (`ui`, `required` and `default` are read from it) and returns the `ui`
  placeholder when one is set, `nil` for a required field or one with a default, and the
  translated "Select..." for any other.
  """
  @spec prompt(map()) :: String.t() | nil
  def prompt(field) do
    cond do
      placeholder = placeholder(field) -> placeholder
      Map.get(field, :required) == true -> nil
      not is_nil(Map.get(field, :default)) -> nil
      true -> dgettext("mishka_gervaz", "Select...")
    end
  end

  @doc """
  The value a select that draws no empty choice (`prompt/1` is `nil`) shows while its form holds
  nothing for it, and so the value a browser sends for it: its first option's, the first of the
  first group when the options are grouped. A select that draws an empty choice, has no
  options, or is a search picker (`search?/1`, which shows nothing until a pick), gives `nil`.

  Options are the field's `options`, a list or a function of the form state.
  """
  @spec first_value(map(), map()) :: term()
  def first_value(%{mode: :search}, _state), do: nil

  def first_value(field, state) do
    case prompt(field) do
      nil -> field |> Map.get(:options) |> options(state) |> first_option_value()
      _prompt -> nil
    end
  end

  defp options(options, state) when is_function(options, 1), do: options.(state)
  defp options(options, _state) when is_list(options), do: options
  defp options(_options, _state), do: []

  defp first_option_value([{_group, [first | _]} | _rest]) when is_tuple(first) or is_list(first),
    do: first_option_value([first])

  defp first_option_value([{_label, value} | _rest]), do: value

  defp first_option_value([option | _rest]) when is_list(option) and option != [] do
    case Keyword.keyword?(option) do
      true -> option[:value] || option[:label]
      false -> to_string(option)
    end
  end

  defp first_option_value([%{value: value} | _rest]), do: value
  defp first_option_value([value | _rest]), do: value
  defp first_option_value(_none), do: nil

  defp placeholder(%{ui: %{placeholder: placeholder}}) when not is_nil(placeholder),
    do: resolve_label(placeholder)

  defp placeholder(_field), do: nil
end
