defmodule MishkaGervaz.Form.Templates.StandardStateExtraRenderTest do
  @moduledoc """
  A field whose `ui.extra` is `fn state -> map end` hands the UI adapter what the function gives
  for the form state it is drawn with, so an option (a code field's language, a text's direction)
  follows another field's value with no reload; a map stays as it is.
  """
  use ExUnit.Case, async: true

  import MishkaGervaz.Test.FormWebHelpers
  import Phoenix.Component, only: [to_form: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.Form.Templates.Standard
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo
  alias MishkaGervaz.Test.Resources.AutoFieldsForm

  defp direction(%{form: %{params: %{"direction" => direction}}}), do: %{dir: direction}
  defp direction(_state), do: %{dir: "ltr"}

  defp render_textarea(extra, params) do
    base = FormInfo.field(AutoFieldsForm, :birthday)

    field = %{base | type: :textarea, ui: %{extra: extra}}

    state =
      build_state(
        static_opts: [fields: [field], groups: []],
        mode: :create,
        form: to_form(params, as: :form)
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

  test "a function's extra is read for the form state each time the field is drawn" do
    assert render_textarea(&direction/1, %{}) =~ ~s(dir="ltr")
    assert render_textarea(&direction/1, %{"direction" => "rtl"}) =~ ~s(dir="rtl")
  end

  test "a map's extra is handed on as it is, and a function that gives no map hands on none" do
    assert render_textarea(%{dir: "rtl"}, %{}) =~ ~s(dir="rtl")
    assert render_textarea(fn _state -> nil end, %{}) =~ ~s(dir="auto")
  end

  test "the form DSL takes extra as a function of the state" do
    %{ui: %{extra: extra}} = FormInfo.field(MishkaGervaz.Test.Resources.ReadonlyFnForm, :content)

    assert extra.(%{form: %{params: %{"language" => "elixir"}}}) == %{code: "elixir"}
    assert extra.(%{form: %{params: %{}}}) == %{code: "lua"}
  end
end
