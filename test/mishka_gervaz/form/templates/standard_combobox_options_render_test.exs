defmodule MishkaGervaz.Form.Templates.StandardComboboxOptionsRenderTest do
  @moduledoc """
  A `:combobox` field whose `options` is `fn state -> options end` suggests what the function gives
  for the form state it is drawn with, so a site admin is offered their own site's values and a
  master the ones of the site the form holds; a list or a zero-arity function is read once, at init.
  """
  use ExUnit.Case, async: true

  import MishkaGervaz.Test.FormWebHelpers
  import Phoenix.Component, only: [to_form: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.Form.Templates.Standard
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo
  alias MishkaGervaz.Test.Resources.AutoFieldsForm

  defp site_languages(%{master_user?: true, field_values: %{site_id: "site-b"}}),
    do: [{"DE", "de"}]

  defp site_languages(%{master_user?: true}), do: [{"DE", "de"}, {"FR", "fr"}]
  defp site_languages(%{current_user: %{site_id: "site-a"}}), do: [{"FR", "fr"}]

  defp render_combobox(options, state_opts) do
    base = FormInfo.field(AutoFieldsForm, :birthday)
    field = %{base | name: :language, type: :combobox, options: options, ui: %{}}

    state =
      build_state(
        [
          static_opts: [fields: [field], groups: []],
          mode: :create,
          form: to_form(%{}, as: :form),
          combobox_options: MishkaGervaz.Form.Web.State.Helpers.load_combobox_options([field])
        ] ++ state_opts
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

  test "a site admin is offered what the function gives for their site" do
    html =
      render_combobox(&site_languages/1,
        master_user?: false,
        current_user: %{id: "u-1", site_id: "site-a"}
      )

    assert html =~ "FR"
    refute html =~ "DE"
  end

  test "a master is offered what the function gives for the form's site, and every site before" do
    master = [master_user?: true, current_user: %{id: "u-2", site_id: nil}]

    every_site = render_combobox(&site_languages/1, master)
    assert every_site =~ "DE"
    assert every_site =~ "FR"

    one_site = render_combobox(&site_languages/1, master ++ [field_values: %{site_id: "site-b"}])
    assert one_site =~ "DE"
    refute one_site =~ "FR"
  end

  test "a list and a zero-arity function are suggested as before" do
    assert render_combobox([{"Spanish", "es"}], []) =~ "Spanish"
    assert render_combobox(fn -> [{"Italian", "it"}] end, []) =~ "Italian"
  end
end
