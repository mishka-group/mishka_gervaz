defmodule MishkaGervaz.Test.Web.KeyRows do
  @moduledoc """
  A field type of its own for tests: one text input per key of its `options`, as a page draws a
  `:key_map` in its own look, each row marked `data-key`. It says `key_errors?/0`, so it draws the
  errors of each key under the key's own row.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component

  alias MishkaGervaz.Form.Types.Field.KeyMap

  @impl true
  def render(assigns, config) do
    assigns =
      assigns
      |> assign(:keys, Enum.map(KeyMap.keys(config, assigns.state), &to_string(&1.name)))
      |> assign_new(:key_errors, fn -> %{} end)

    ~H"""
    <div :for={key <- @keys} data-key={key}>
      <input type="text" id={"#{@id}_#{key}"} name={"#{@name}[#{key}]"} />
      <MishkaGervaz.Helpers.dynamic_component
        :if={@key_errors[key]}
        module={@module}
        function={:field_error}
        errors={@key_errors[key]}
      />
    </div>
    """
  end

  @impl true
  def parse_params(value, config), do: KeyMap.parse_params(value, config)

  @impl true
  def key_errors?, do: true
end
