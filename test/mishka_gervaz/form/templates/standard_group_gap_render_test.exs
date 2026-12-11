defmodule MishkaGervaz.Form.Templates.StandardGroupGapRenderTest do
  @moduledoc """
  A form's groups stand apart by the gap the rows of a group keep, so the first label of a group
  never touches the last field of the group above it: on a plain form, and inside each step of a
  wizard.
  """
  use ExUnit.Case, async: true

  import MishkaGervaz.Test.FormWebHelpers
  import Phoenix.Component, only: [to_form: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.Form.Templates.Standard

  defp render_form(static_opts) do
    state =
      build_state(static_opts: static_opts, mode: :create, form: to_form(%{}, as: :form))

    static = %{state.static | notices: []}

    html =
      render_component(&Standard.render/1, %{
        static: static,
        state: %{state | static: static},
        ui: MishkaGervaz.UIAdapters.Tailwind,
        myself: nil,
        uploads: %{}
      })

    LazyHTML.from_fragment(html)
  end

  defp spaced_groups(html) do
    html
    |> LazyHTML.query(~s|[data-role="gervaz-form-groups"].space-y-4 > [data-group]|)
    |> Enum.map(&(&1 |> LazyHTML.attribute("data-group") |> hd()))
  end

  test "the groups of a form stand apart by the gap of its rows" do
    assert render_form(groups: default_groups()) |> spaced_groups() == ["general", "settings"]
  end

  test "the groups of a wizard's step stand apart the same way" do
    html =
      render_form(
        groups: default_groups(),
        steps: [%{name: :one, groups: [:general, :settings]}],
        layout_mode: :wizard
      )

    assert spaced_groups(html) == ["general", "settings"]

    assert html
           |> LazyHTML.query(~s|[data-step="one"][data-role="gervaz-form-groups"]|)
           |> Enum.count() == 1
  end
end
