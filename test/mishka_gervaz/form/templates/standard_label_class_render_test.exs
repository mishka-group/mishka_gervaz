defmodule MishkaGervaz.Form.Templates.StandardLabelClassRenderTest do
  @moduledoc """
  The classes of a field's label: a field's `ui` `label_class`, else the form's `theme`
  `label_class`, else the UI adapter's own, with the rest of the field's wrapper unchanged. A
  field's `ui` `wrapper_class` is its wrapper's.
  """
  use ExUnit.Case, async: true

  import MishkaGervaz.Test.FormWebHelpers
  import Phoenix.Component, only: [to_form: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.Form.Templates.Standard
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo
  alias MishkaGervaz.Test.Resources.FormPost
  alias MishkaGervaz.UIAdapters.Tailwind

  defp render_doc(field, theme) do
    state =
      build_state(
        static_opts: [fields: [field], groups: []],
        mode: :create,
        form: to_form(%{}, as: :form)
      )

    static = %{state.static | notices: [], theme: theme}

    doc =
      render_component(&Standard.render/1, %{
        static: static,
        state: %{state | static: static},
        ui: Tailwind,
        myself: nil,
        uploads: %{}
      })
      |> LazyHTML.from_fragment()

    doc
  end

  defp classes(doc, selector) do
    [class] = doc |> LazyHTML.query(selector) |> LazyHTML.attribute("class")
    String.split(class)
  end

  defp label_classes(field, theme),
    do: field |> render_doc(theme) |> classes("label#form_title-label")

  defp title(ui \\ []) do
    field = FormInfo.field(FormPost, :title)
    %{field | ui: Enum.into(ui, field.ui)}
  end

  test "a label without a class of its own wears the adapter's" do
    assert "text-[10.5px]" in label_classes(title(), nil)
  end

  test "the form's theme label_class takes the adapter's place" do
    assert label_classes(title(), %{label_class: "text-xs font-bold"}) == ["text-xs", "font-bold"]
  end

  test "a field's own label_class wins over the theme's" do
    assert label_classes(title(label_class: "text-sm"), %{label_class: "text-xs"}) == ["text-sm"]
  end

  test "a field's wrapper_class is its wrapper's, its label and help unchanged" do
    doc = render_doc(title(wrapper_class: "grid gap-1"), nil)

    assert classes(doc, "div:has(> label#form_title-label)") == ["grid", "gap-1"]
    assert "text-[10.5px]" in classes(doc, "label#form_title-label")
  end

  test "a wrapper without a class of its own wears the adapter's" do
    assert "flex-col" in classes(render_doc(title(), nil), "div:has(> label#form_title-label)")
  end

  test "an adapter's own label class keeps the rest of the stock wrapper" do
    doc =
      render_component(&Tailwind.field_wrapper/1, %{
        label: "Title",
        label_id: "title-label",
        label_class: "text-xs font-bold",
        errors: ["is required"],
        description: "Shown on the page",
        inner_block: []
      })
      |> LazyHTML.from_fragment()

    assert doc |> LazyHTML.query("#title-label") |> LazyHTML.attribute("class") == [
             "text-xs font-bold"
           ]

    assert doc |> LazyHTML.query(~s|[data-role="gervaz-field-description"]|) |> Enum.count() ==
             1

    assert LazyHTML.text(doc) =~ "is required"
  end
end
