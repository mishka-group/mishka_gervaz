defmodule MishkaGervaz.Form.Types.Field.Date do
  @moduledoc """
  Date picker field type. Validates ISO-8601 date strings.

  `min` and `max` bound the days the picker offers and the save takes, as they do for
  `MishkaGervaz.Form.Types.Field.DateTime`.

  Its calendar marks today, which is the day in UTC. `today` names another, such as the day of the
  place the form is about; the day the calendar opens on follows it.

  ## Example

      field :published_on, :date do
        min fn -> Date.utc_today() end
        today fn state -> MyApp.today_of(state.current_user) end
        ui do label "Publish date" end
      end

  See `MishkaGervaz.Form.Behaviours.FieldType` and `MishkaGervaz.Form.Types.Field`.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType
  use MishkaGervaz.Messages

  alias MishkaGervaz.Form.Types.Field.DateTime, as: DateTimeField

  @impl true
  def render(assigns, _config), do: assigns

  @impl true
  def validate(value, config) when is_binary(value) and value != "" do
    case Date.from_iso8601(value) do
      {:ok, day} ->
        DateTimeField.within(value, NaiveDateTime.new!(day, ~T[00:00:00]), config, :date)

      {:error, _} ->
        {:error, dgettext_noop("errors", "must be a valid date")}
    end
  end

  def validate(%Date{} = day, config),
    do: DateTimeField.within(day, NaiveDateTime.new!(day, ~T[00:00:00]), config, :date)

  def validate(value, _config), do: {:ok, value}

  @impl true
  def parse_params(value, _config), do: value

  @impl true
  def sanitize(value, _config) when is_binary(value), do: String.trim(value)
  def sanitize(value, _config), do: value

  @impl true
  def default_ui, do: %{type: :date}
end
