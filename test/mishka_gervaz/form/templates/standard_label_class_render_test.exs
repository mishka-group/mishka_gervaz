defmodule MishkaGervaz.Form.Templates.StandardLabelClassRenderTest do
  @moduledoc """
  The classes of a field's label: a field's `ui` `label_class`, else the form's `theme`
  `label_class`, else the UI adapter's own, with the rest of the field's wrapper unchanged. A
  field's `ui` `wrapper_class` is its wrapper's, its `ui` `class` (else the theme's `field_class`)
  its control's, the theme's `error_class` its error box's and the theme's `form_class` the
  `<form>`'s.
  """
  use ExUnit.Case, async: true

  import MishkaGervaz.Test.FormWebHelpers
  import Phoenix.Component, only: [to_form: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.Form.Templates.Standard
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo
  alias MishkaGervaz.Test.Resources.FormPost
  alias MishkaGervaz.UIAdapters.Tailwind

  defp render_doc(field, theme, errors \\ %{}) do
    state =
      build_state(
        static_opts: [fields: [field], groups: []],
        mode: :create,
        form: to_form(%{}, as: :form)
      )

    state = %{state | errors: errors}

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
    %{field | ui: Enum.into(ui, Map.put(field.ui, :class, nil))}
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

  test "a field's ui class is its control's, in place of the theme's field_class and the adapter's" do
    control = fn field, theme -> field |> render_doc(theme) |> classes("input#form_title") end

    assert "rounded-[11px]" in control.(title(), nil)

    themed = control.(title(), %{field_class: "border-2"})
    assert "border-2" in themed
    refute "rounded-[11px]" in themed

    own = control.(title(class: "w-1/2"), %{field_class: "border-2"})
    assert "w-1/2" in own
    refute "border-2" in own
  end

  test "the theme's error_class is the box of a field's error messages" do
    errors = %{title: ["is required"]}

    assert classes(render_doc(title(), nil, errors), "div:has(> p > .hero-exclamation-circle)") ==
             ["mt-1"]

    assert classes(
             render_doc(title(), %{error_class: "mt-2 ps-1"}, errors),
             "div:has(> p > .hero-exclamation-circle)"
           ) == ["mt-2", "ps-1"]
  end

  test "the theme's form_class is the form's" do
    assert classes(render_doc(title(), %{form_class: "max-w-2xl"}), "form") == ["max-w-2xl"]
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
