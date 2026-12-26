defmodule MishkaGervaz.UIAdapters.TailwindTest do
  @moduledoc """
  Tests for `MishkaGervaz.UIAdapters.Tailwind.select/1` — flat options stay flat
  `<option>`s; a `{group_label, [opts]}` entry becomes an `<optgroup>` — and for the row action
  buttons, which dim while their click is pending, for the copy button, which shows the copied
  state from the `data-copied` attribute the host's hook sets, and for the tab strip of a `:tabs`
  form, which scrolls the shown tab into view.
  """
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.UIAdapters.Tailwind

  defp select(assigns) do
    base = %{name: :resource, value: nil, prompt: "All"}
    render_component(&Tailwind.select/1, Map.merge(base, assigns))
  end

  describe "checkbox/1" do
    # The classes of the label and of its box.
    defp box_classes(assigns) do
      label =
        (&Tailwind.checkbox/1)
        |> render_component(Map.merge(%{name: "all", value: "all", label: "Select all"}, assigns))
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("label")

      for part <- [label, LazyHTML.query(label, "input[type=checkbox]")],
          [classes] = LazyHTML.attribute(part, "class"),
          do: String.split(classes)
    end

    test "a shut one is dimmed with its words and has one cursor, whatever its class names" do
      [label, box] = box_classes(%{disabled: true, class: "size-4 cursor-pointer"})

      assert "opacity-60" in label
      assert "cursor-not-allowed!" in label
      assert "cursor-not-allowed!" in box
    end

    test "an open one keeps the look it is given" do
      [label, box] = box_classes(%{class: "size-4 cursor-pointer"})

      refute "opacity-60" in label
      refute "cursor-not-allowed!" in label
      assert box == ["size-4", "cursor-pointer"]
    end
  end

  describe "select/1 empty choice" do
    defp bare_select(assigns) do
      render_component(
        &Tailwind.select/1,
        Map.merge(%{name: :status, value: nil, options: [{"Draft", "draft"}]}, assigns)
      )
    end

    test "a select given no prompt draws no empty choice" do
      html = bare_select(%{})

      refute html =~ ~s(<option value="">)
      refute html =~ ">All<"
    end

    test "a filter select given no prompt is All" do
      html = bare_select(%{variant: :filter})

      assert html =~ ~r/<option value="">\s*All\s*<\/option>/
    end

    test "an explicit prompt is honoured, filter or not" do
      assert bare_select(%{prompt: "Pick one"}) =~ ~r/<option value="">\s*Pick one\s*<\/option>/

      assert bare_select(%{prompt: "Pick one", variant: :filter}) =~
               ~r/<option value="">\s*Pick one\s*<\/option>/
    end

    test "a nil prompt draws no empty choice, filter or not" do
      refute bare_select(%{prompt: nil, variant: :filter}) =~ ~s(<option value="">)
    end
  end

  describe "select/1 grouped options" do
    test "flat options render plain <option> and no <optgroup>" do
      html = select(%{options: [{"Active", "active"}, {"Archived", "archived"}]})

      assert html =~ ~s(<option value="active")
      assert html =~ "Active"
      assert html =~ ~s(<option value="archived")
      refute html =~ "<optgroup"
    end

    test "grouped options render an <optgroup> per group with nested <option>" do
      html =
        select(%{
          options: [
            {"Mishka Blog", [{"Tag", "Elixir.MishkaBlog.Tag"}]},
            {"Mishka Document", [{"Tag", "Elixir.MishkaDocument.Tag"}]}
          ]
        })

      assert html =~ ~s(<optgroup label="Mishka Blog">)
      assert html =~ ~s(<optgroup label="Mishka Document">)
      # same display label, but distinct values under their own groups
      assert html =~ ~s(<option value="Elixir.MishkaBlog.Tag")
      assert html =~ ~s(<option value="Elixir.MishkaDocument.Tag")
    end

    test "flat and grouped entries can be mixed" do
      html =
        select(%{
          options: [
            {"All jobs", "__job__"},
            {"Mishka Blog", [{"Blog Post", "Elixir.MishkaBlog.BlogPost"}]}
          ]
        })

      assert html =~ ~s(<option value="__job__")
      assert html =~ ~s(<optgroup label="Mishka Blog">)
      assert html =~ ~s(<option value="Elixir.MishkaBlog.BlogPost")
    end

    test "the matching value is marked selected, flat or inside a group" do
      flat = select(%{value: "active", options: [{"Active", "active"}, {"Archived", "archived"}]})
      assert flat =~ ~r/value="active"[^>]*selected/

      grouped =
        select(%{
          value: "Elixir.MishkaBlog.BlogPost",
          options: [{"Mishka Blog", [{"Blog Post", "Elixir.MishkaBlog.BlogPost"}]}]
        })

      assert grouped =~ ~r/value="Elixir.MishkaBlog.BlogPost"[^>]*selected/
    end
  end

  describe "a row action" do
    test "dims and stops taking clicks while its click is pending, in every variant" do
      for variant <- [:default, :danger, :destroy, :permanent_destroy, :unarchive] do
        html =
          render_component(&Tailwind.button/1, %{
            label: "Edit",
            icon: "hero-pencil",
            variant: variant
          })

        assert html =~ "phx-click-loading:opacity-70", inspect(variant)
        assert html =~ "phx-click-loading:pointer-events-none", inspect(variant)
      end
    end

    test "dims as a link too" do
      for variant <- [:edit, :show, :external] do
        html =
          render_component(&Tailwind.nav_link/1, %{
            label: "View",
            navigate: "/x",
            variant: variant
          })

        assert html =~ "phx-click-loading:opacity-70", inspect(variant)
      end
    end
  end

  describe "step_indicator/1 as tabs" do
    test "the tab strip carries the hook that scrolls the shown tab into view" do
      html =
        render_component(&Tailwind.step_indicator/1, %{
          tabs: true,
          id: "plan",
          steps: [%{name: :basics, label: "Basics", status: :active}],
          current_step: :basics,
          navigable: [:basics]
        })

      [strip] =
        html
        |> LazyHTML.from_fragment()
        |> LazyHTML.query(~s|[role="tablist"]|)
        |> Enum.to_list()

      assert LazyHTML.attribute(strip, "id") == ["plan-tabs"]
      assert [hook] = LazyHTML.attribute(strip, "phx-hook")
      assert String.ends_with?(hook, ".ShownTab")
    end

    test "every tab stays inside the strip, so the strip never scrolls up and down" do
      doc =
        render_component(&Tailwind.step_indicator/1, %{
          tabs: true,
          id: "plan",
          steps: [
            %{name: :basics, label: "Basics", status: :active},
            %{name: :billing, label: "Billing", status: :pending}
          ],
          current_step: :basics,
          navigable: [:basics, :billing]
        })
        |> LazyHTML.from_fragment()

      strip = doc |> LazyHTML.query(~s|[role="tablist"]|) |> classes()
      tabs = doc |> LazyHTML.query(~s|[role="tab"]|) |> Enum.map(&classes/1)

      assert length(tabs) == 2
      refute Enum.any?(tabs, fn tab -> Enum.any?(tab, &String.starts_with?(&1, "-m")) end)
      refute Enum.any?(strip, &String.starts_with?(&1, "border-b"))
      assert "shadow-[inset_0_-1px_0_#ecebe6]" in strip
    end
  end

  describe "step_indicator/1 tab_class" do
    test "replaces each tab's shape, keeping the current tab's underline colour" do
      doc =
        render_component(&Tailwind.step_indicator/1, %{
          tabs: true,
          id: "plan",
          steps: [
            %{name: :basics, label: "Basics", status: :active},
            %{name: :billing, label: "Billing", status: :pending}
          ],
          current_step: :basics,
          navigable: [:basics, :billing],
          tab_class: "inline-flex border-b-2 px-3 py-2 text-xs"
        })
        |> LazyHTML.from_fragment()

      [current, other] = doc |> LazyHTML.query(~s|[role="tab"]|) |> Enum.map(&classes/1)

      assert "px-3" in current and "px-3" in other
      refute "px-[14px]" in current
      assert "border-[#5b57d6]" in current
      assert "border-transparent" in other
    end
  end

  describe "field_wrapper/1 description_class" do
    test "replaces the help text's classes, the rest of the wrapper unchanged" do
      doc =
        render_component(&Tailwind.field_wrapper/1, %{
          label: "Title",
          label_id: "title-label",
          description: "Shown on the page",
          description_class: "text-xs text-[#6f6d68]",
          inner_block: []
        })
        |> LazyHTML.from_fragment()

      help = LazyHTML.query(doc, ~s|[data-role="gervaz-field-description"]|)
      assert classes(help) == ["text-xs", "text-[#6f6d68]"]
      assert LazyHTML.text(help) =~ "Shown on the page"
      assert doc |> LazyHTML.query("#title-label") |> Enum.count() == 1
    end
  end

  describe "a control in error" do
    @controls %{
      text_input: %{},
      password_input: %{},
      number_input: %{},
      textarea: %{},
      json_editor: %{},
      select: %{},
      search_select: %{},
      load_more_select: %{},
      multi_select: %{},
      combobox: %{placeholder: nil},
      checkbox: %{},
      toggle_input: %{},
      range_input: %{},
      date_input: %{},
      datetime_input: %{},
      time_input: %{},
      choice_cards: %{},
      segmented_control: %{},
      string_list_input: %{}
    }

    defp in_error(control, assigns) do
      (&apply(Tailwind, control, [&1]))
      |> render_component(Map.merge(%{id: "x", name: "x", value: ""}, assigns))
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("[aria-invalid=true]")
      |> LazyHTML.attribute("aria-describedby")
    end

    test "says it is wrong and names its error's sentence, whatever draws it" do
      for {control, own} <- @controls do
        error = Map.merge(own, %{aria_invalid: true, aria_describedby: "x-error"})

        assert {control, in_error(control, error)} == {control, ["x-error"]}
        assert {control, in_error(control, own)} == {control, []}
        assert {control, in_error(control, Map.put(own, :aria_invalid, false))} == {control, []}
      end
    end

    test "is so as a calendar too, on the button that opens it" do
      picker = %{picker: %{month: nil}, field_name: :x, target: nil}
      error = Map.merge(picker, %{aria_invalid: true, aria_describedby: "x-error"})

      for control <- [:date_input, :datetime_input] do
        assert {control, in_error(control, error)} == {control, ["x-error"]}
        assert {control, in_error(control, picker)} == {control, []}
      end
    end

    test "names its units before its error" do
      units = %{prefix: "USD", suffix: "%", aria_invalid: true, aria_describedby: "x-error"}

      assert in_error(:number_input, units) == ["x-prefix x-suffix x-error"]
    end

    test "field_wrapper/1 gives its error's box the id the control names" do
      draw = fn assigns ->
        (&Tailwind.field_wrapper/1)
        |> render_component(Map.merge(%{label: "Title", inner_block: []}, assigns))
        |> LazyHTML.from_fragment()
      end

      box = LazyHTML.query(draw.(%{errors: ["is required"], error_id: "x-error"}), "#x-error")
      assert LazyHTML.text(box) =~ "is required"

      assert %{errors: [], error_id: "x-error"}
             |> draw.()
             |> LazyHTML.query("#x-error")
             |> Enum.empty?()
    end
  end

  describe "dropdown/1" do
    test "its menu runs the keys hook an adapter's own menu can name too" do
      doc =
        (&Tailwind.dropdown/1) |> render_component(%{inner_block: []}) |> LazyHTML.from_fragment()

      menu = LazyHTML.query(doc, "[popover]")
      [id] = LazyHTML.attribute(menu, "id")

      assert LazyHTML.attribute(menu, "phx-hook") == [Tailwind.menu_hook()]
      assert doc |> LazyHTML.query("##{id}-trigger[aria-controls=#{id}]") |> Enum.count() == 1
    end
  end

  describe "copy_button/1" do
    defp copy_button(assigns \\ %{}) do
      html =
        render_component(
          &Tailwind.copy_button/1,
          Map.merge(%{id: "copy-id-1", value: "0b9f-41c2"}, assigns)
        )

      LazyHTML.from_fragment(html)
    end

    defp classes(node), do: node |> LazyHTML.attribute("class") |> hd() |> String.split()

    test "copies its value through the host hook and lets LiveView keep the value current" do
      button = LazyHTML.query(copy_button(), "button#copy-id-1")

      assert LazyHTML.attribute(button, "phx-hook") == ["CopyToClipboard"]
      assert LazyHTML.attribute(button, "data-copy") == ["0b9f-41c2"]
      assert LazyHTML.attribute(button, "phx-update") == []
    end

    test "swaps the copy icon for a check icon while data-copied is set, at one fixed size" do
      html = copy_button()
      button = LazyHTML.query(html, "button")
      copy_icon = LazyHTML.query(html, ~s([data-role="gervaz-copy-icon"]))
      copied_icon = LazyHTML.query(html, ~s([data-role="gervaz-copied-icon"]))

      assert "group" in classes(button)
      assert "size-3" in classes(button)

      refute "hidden" in classes(copy_icon)
      assert "group-data-[copied]:hidden" in classes(copy_icon)

      assert "hidden" in classes(copied_icon)
      assert "group-data-[copied]:block" in classes(copied_icon)

      assert "size-3" in classes(copy_icon)
      assert "size-3" in classes(copied_icon)
    end

    test "is named by its label and tells screen readers when it copied" do
      html = copy_button(%{label: "Copy the id"})
      button = LazyHTML.query(html, "button")
      region = LazyHTML.query(html, ~s([aria-live="polite"]))
      announcement = LazyHTML.query(html, ~s([aria-live="polite"] > span))

      assert LazyHTML.attribute(button, "aria-label") == ["Copy the id"]
      assert "sr-only" in classes(region)
      assert LazyHTML.text(announcement) == "Copied"
      assert "hidden" in classes(announcement)
      assert "group-data-[copied]:inline" in classes(announcement)
    end
  end
end
