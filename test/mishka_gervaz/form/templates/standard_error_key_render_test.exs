defmodule MishkaGervaz.Form.Templates.StandardErrorKeyRenderTest do
  @moduledoc """
  An error on a key of a field that does not draw its keys is shown with the field's own errors. The
  key names it when it reads as a word, and stays out of it when it is an id or a path.
  """
  use ExUnit.Case, async: true

  import MishkaGervaz.Test.FormWebHelpers
  import Phoenix.Component, only: [to_form: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.Form.Templates.Standard
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo
  alias MishkaGervaz.Test.Resources.AutoFieldsForm

  defp shown(key, message) do
    state =
      build_state(
        static_opts: [fields: [FormInfo.field(AutoFieldsForm, :birthday)], groups: []],
        mode: :update,
        form: to_form(%{"birthday" => ""}, as: :form),
        errors: %{birthday: [{key, message}]}
      )

    static = %{state.static | notices: []}

    render_component(&Standard.render/1, %{
      static: static,
      state: %{state | static: static},
      ui: MishkaGervaz.UIAdapters.Tailwind,
      myself: nil,
      uploads: %{}
    })
  end

  test "a key that is a word names its message" do
    assert shown("tax_number", "is too long") =~ "Tax number is too long"
    assert shown(:straße, "is too long") =~ "Straße is too long"
  end

  test "an id or a path is not shown" do
    id = "0193e1a0-0000-7000-8000-000000000001.sku"
    html = shown(id, "SKU is there twice")
    assert html =~ "SKU is there twice"
    refute html =~ "0193"
    refute shown("N1.price", "Price is too high") =~ "N1"
  end
end
