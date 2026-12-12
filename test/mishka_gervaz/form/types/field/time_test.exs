defmodule MishkaGervaz.Form.Types.Field.TimeTest do
  @moduledoc "Direct tests for the `:time` field type and its input."
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.Form.Types.Field.Time, as: TimeField
  alias MishkaGervaz.UIAdapters.Tailwind

  doctest TimeField

  test "a browser's hours and minutes are a time; anything else is refused in words" do
    assert TimeField.validate("22:00", %{}) == {:ok, "22:00"}
    assert TimeField.validate("07:30:15", %{}) == {:ok, "07:30:15"}
    assert TimeField.validate("25:00", %{}) == {:error, "must be a valid time"}
    assert TimeField.validate("noon", %{}) == {:error, "must be a valid time"}
    assert TimeField.validate("", %{}) == {:ok, ""}
    assert TimeField.validate(nil, %{}) == {:ok, nil}
  end

  test "what the browser sends is completed to the shape a :time attribute takes" do
    assert TimeField.parse_params("22:00", %{}) == "22:00:00"
    assert TimeField.sanitize(" 07:05 ", %{}) == "07:05:00"
    assert {:ok, ~T[22:00:00]} = Ash.Type.cast_input(:time, TimeField.parse_params("22:00", %{}))
  end

  test "an Ash :time attribute is drawn as a :time field" do
    assert MishkaGervaz.Form.Types.Field.infer_from_ash_type(%{type: Ash.Type.Time}) == TimeField
    assert MishkaGervaz.Form.Types.Field.get(:time) == TimeField
    assert TimeField.default_ui() == %{type: :time}
  end

  test "the input is the browser's time input, with the hours and minutes and the step in seconds" do
    html =
      render_component(&Tailwind.time_input/1,
        name: "form[from]",
        id: "from",
        value: "22:00",
        step: 15
      )

    [input] = html |> LazyHTML.from_fragment() |> LazyHTML.query("input") |> Enum.to_list()

    assert LazyHTML.attribute(input, "type") == ["time"]
    assert LazyHTML.attribute(input, "value") == ["22:00"]
    assert LazyHTML.attribute(input, "step") == ["900"]
  end
end
