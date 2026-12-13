defmodule MishkaGervaz.Form.Types.Field.Json do
  @moduledoc """
  JSON editor field type.

  Validates string and structured input against the field's `ash_type`
  (`:map` / `Ash.Type.Map` accepts only objects; `{:array, _}` accepts only
  arrays). On `parse_params/2`, JSON strings are decoded to native terms;
  invalid JSON falls through unchanged so the validator can surface the
  error message.

  ## Example

      field :schema, :json do
        ui do
          rows 8
          placeholder ~S([\{"@type": "BlogPosting"\}])
        end
      end

  A placeholder is read as an MF2 message when the form is translated, so each brace of a JSON
  example is escaped with a backslash; the field shows `[{"@type": "BlogPosting"}]`.

  See `MishkaGervaz.Form.Behaviours.FieldType` and `MishkaGervaz.Form.Types.Field`.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType
  use MishkaGervaz.Messages

  @impl true
  def render(assigns, _config), do: assigns

  @impl true
  def validate(value, config) when is_map(value) or is_list(value) do
    ash_type = Map.get(config || %{}, :ash_type)

    cond do
      map_type?(ash_type) and not is_map(value) ->
        {:error, dgettext_noop("errors", "must be a JSON object")}

      array_type?(ash_type) and not is_list(value) ->
        {:error, dgettext_noop("errors", "must be a JSON array")}

      true ->
        {:ok, value}
    end
  end

  def validate(value, config) when is_binary(value) and value != "" do
    ash_type = Map.get(config || %{}, :ash_type)

    case Jason.decode(value) do
      {:ok, decoded} ->
        cond do
          map_type?(ash_type) and not is_map(decoded) ->
            {:error, dgettext_noop("errors", "must be a JSON object")}

          array_type?(ash_type) and not is_list(decoded) ->
            {:error, dgettext_noop("errors", "must be a JSON array")}

          true ->
            {:ok, value}
        end

      {:error, _} ->
        {:error, dgettext_noop("errors", "must be valid JSON")}
    end
  end

  def validate(value, _config), do: {:ok, value}

  @impl true
  def parse_params(value, _config) when is_binary(value) and value != "" do
    case Jason.decode(value) do
      {:ok, parsed} -> parsed
      {:error, _} -> value
    end
  end

  # A blank box of a field with an `empty` value posts that value, as it was drawn from it.
  def parse_params("", %{empty: empty}) when not is_nil(empty), do: empty
  def parse_params(value, _config), do: value

  @impl true
  def sanitize(value, _config), do: value

  @impl true
  def default_ui, do: %{type: :json}

  defp map_type?(:map), do: true
  defp map_type?(Ash.Type.Map), do: true
  defp map_type?(_), do: false

  defp array_type?({:array, _}), do: true
  defp array_type?(_), do: false
end
