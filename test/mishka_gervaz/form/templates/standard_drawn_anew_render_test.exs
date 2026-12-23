defmodule MishkaGervaz.Form.Templates.StandardDrawnAnewRenderTest do
  @moduledoc """
  A form that starts over says so in the browser, so the input that has the focus takes the new value
  too. A redraw while someone types says nothing new, and leaves that input alone.
  """
  use ExUnit.Case, async: true

  import MishkaGervaz.Test.FormWebHelpers
  import Phoenix.Component, only: [to_form: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.Form.Templates.Standard
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo
  alias MishkaGervaz.Test.Resources.AutoFieldsForm

  defp drawn(changes) do
    state =
      build_state(
        static_opts: [fields: [FormInfo.field(AutoFieldsForm, :birthday)], groups: []],
        mode: :update,
        form: to_form(%{"birthday" => ""}, as: :form)
      )

    static = %{state.static | notices: []}
    state = Map.merge(%{state | static: static, loading: :loaded}, changes)

    html =
      render_component(&Standard.render/1, %{
        static: static,
        state: state,
        ui: MishkaGervaz.UIAdapters.Tailwind,
        myself: nil,
        uploads: %{}
      })

    assert html =~ ~s(phx-hook="MishkaGervaz.Form.Templates.Standard.DrawnAnew")
    [_all, mark] = Regex.run(~r/data-drawn="([^"]+)"/, html)
    mark
  end

  test "each start of the form has a mark of its own" do
    refute drawn(%{opened: 1}) == drawn(%{opened: 2})
  end

  test "a change typed into it keeps the mark" do
    assert drawn(%{opened: 1}) == drawn(%{opened: 1, dirty?: true, errors: %{birthday: ["no"]}})
  end
end
