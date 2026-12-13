defmodule MishkaGervaz.Form.Types.Field.Combobox do
  @moduledoc """
  Combobox field type: text input with dropdown suggestions.

  Combines free text entry with pre-loaded option suggestions.
  Users can type any value or select from the suggestion list. A typed value is trimmed and kept as
  typed; one that holds an HTML tag is refused as a `:text` field's is
  (`MishkaGervaz.Form.Types.Field.Text.plain_text/1`).

  A list or a zero-arity function is resolved once at form initialization (not on every render),
  making it efficient for database-backed suggestion lists.

  ## Example

      field :category, :combobox do
        options fn -> MyApp.Catalog.category_options() end
      end

  A one-arity function takes the form state and is read each time the field is drawn, so the
  suggestions can follow who fills the form and what it holds: `state.current_user`,
  `state.master_user?` and `state.field_values` (a master's picked `site_id`, say). It runs on every
  draw, so read what it needs from the state or a cache rather than querying. Its options are
  returned as it gives them, labels untranslated.

      field :language, :combobox do
        options fn
          %{master_user?: true, field_values: %{site_id: site_id}} when is_binary(site_id) ->
            MyApp.Languages.options(site_id)

          %{master_user?: true} ->
            MyApp.Languages.options_of_every_site()

          %{current_user: %{site_id: site_id}} ->
            MyApp.Languages.options(site_id)
        end
      end

  See `MishkaGervaz.Form.Behaviours.FieldType` and `MishkaGervaz.Form.Types.Field`.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  @impl true
  def render(assigns, _config), do: assigns

  @impl true
  def validate(value, _config), do: MishkaGervaz.Form.Types.Field.Text.plain_text(value)

  @impl true
  def parse_params(value, _config), do: value

  @impl true
  def sanitize(value, _config) when is_binary(value), do: String.trim(value)

  def sanitize(value, _config), do: value

  @impl true
  def default_ui, do: %{type: :combobox}
end
