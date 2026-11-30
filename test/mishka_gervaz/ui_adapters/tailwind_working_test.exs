defmodule MishkaGervaz.UIAdapters.TailwindWorkingTest do
  @moduledoc """
  The default adapter's working buttons: a button that sends the server an event takes no pointer
  while LiveView marks it `phx-click-loading` or `phx-submit-loading`, and `working/1` stacks a
  spinner and its working word over what it says, in the same grid cell, so it keeps its width and
  its icon. No button uses `phx-disable-with`, which would put back its words alone.
  """
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias MishkaGervaz.UIAdapters.Tailwind

  @idle ~s|[data-role="gervaz-working-idle"]|
  @busy ~s|[data-role="gervaz-working-busy"]|

  defp render(fun, assigns) do
    Tailwind
    |> apply(fun, [Map.put(assigns, :__changed__, nil)])
    |> rendered_to_string()
    |> LazyHTML.from_fragment()
  end

  defp one(doc, selector), do: LazyHTML.query(doc, selector)
  defp attr(doc, selector, name), do: doc |> one(selector) |> LazyHTML.attribute(name)
  defp text(doc, selector), do: doc |> one(selector) |> LazyHTML.text() |> String.trim()

  defp classes(doc, selector) do
    [class] = attr(doc, selector, "class")
    String.split(class)
  end

  defp working?(doc, selector),
    do: String.split(Tailwind.working_class()) -- classes(doc, selector) == []

  describe "button/1" do
    test "keeps its icon and label and reads Working… beside a spinner while its event runs" do
      doc = render(:button, %{label: "Approve", icon: "hero-check", variant: :primary})

      assert working?(doc, "button")
      assert one(doc, "#{@idle} .hero-check") |> Enum.count() == 1
      assert text(doc, @idle) == "Approve"
      assert text(doc, @busy) == "Working…"
      assert attr(doc, @busy, "aria-hidden") == ["true"]
      assert attr(doc, "button", "phx-disable-with") == []
    end

    test "reads its loading_label, shown and hidden where its label is" do
      doc = render(:button, %{label: "Archive", loading_label: "Archiving…"})

      assert text(doc, @busy) == "Archiving…"
      assert attr(doc, "#{@busy} > span:last-child", "class") == ["lbl"]
      assert "[&_.lbl]:hidden" in classes(doc, "button")
    end
  end

  describe "working/1" do
    test "stacks both layers in one grid cell, the working one shown only while loading" do
      doc = render(:working, %{label: "Saving…", inner_block: slot("Save")})

      assert "*:[grid-area:1/1]" in classes(doc, ~s|[data-role="gervaz-working"]|)
      assert "invisible" in classes(doc, @busy)
      refute "invisible" in classes(doc, @idle)
      assert "[:is(.phx-click-loading,.phx-submit-loading)>*>&]:visible" in classes(doc, @busy)
      assert "[:is(.phx-click-loading,.phx-submit-loading)>*>&]:invisible" in classes(doc, @idle)
      assert "[:is(.phx-click-loading,.phx-submit-loading)>*>&]:delay-150" in classes(doc, @busy)
    end

    test "without a label, shows the spinner alone" do
      doc = render(:working, %{inner_block: slot("2")})

      assert one(doc, "#{@busy} .animate-spin") |> Enum.count() == 1
      assert text(doc, @busy) == ""
    end
  end

  test "a bulk action reads its ui loading_label, Working… without one" do
    action = fn ui -> %{name: :archive, type: :destroy, confirm: nil, ui: ui} end

    plain = render(:bulk_action_button, %{action: action.(nil), myself: nil})
    assert working?(plain, "button")
    assert text(plain, @busy) == "Working…"

    own =
      render(:bulk_action_button, %{
        action: action.(%{label: nil, loading_label: "Archiving…", icon: nil, class: nil}),
        myself: nil
      })

    assert text(own, @busy) == "Archiving…"
  end

  test "step navigation: Next reads its next_loading_label, Back Working…" do
    doc =
      render(:step_navigation, %{can_go_back: true, next_loading_label: "Checking the address…"})

    next = ~s|[data-role="gervaz-step-next"]|
    back = ~s|[data-role="gervaz-step-back"]|

    assert working?(doc, next) and working?(doc, back)
    assert text(doc, "#{next} #{@idle}") == "Next"
    assert text(doc, "#{next} #{@busy}") == "Checking the address…"
    assert text(doc, "#{back} #{@busy}") == "Working…"
  end

  describe "upload_dropzone/1" do
    # Its file input is `sr-only` (absolute): without a positioned box around it, it stands against
    # the page's body and the whole window scrolls past its bottom.
    test "holds its hidden file input in a positioned box" do
      doc = render(:upload_dropzone, %{upload_ref: "ref", inner_block: slot("")})
      assert "relative" in classes(doc, "label")
    end

    test "takes no file while its form saves" do
      doc = render(:upload_dropzone, %{upload_ref: "ref", inner_block: slot("")})

      assert "[.phx-submit-loading_&]:pointer-events-none" in classes(doc, "label")
      assert attr(doc, "label", "aria-busy") == []
      assert text(doc, "label") =~ "Click to upload"
    end

    test "takes no file and reads Uploading… while its files upload" do
      doc = render(:upload_dropzone, %{upload_ref: "ref", busy: true, inner_block: slot("")})

      assert "pointer-events-none" in classes(doc, "label")
      assert attr(doc, "label", "aria-busy") == ["true"]
      assert text(doc, "label") =~ "Uploading…"
      refute text(doc, "label") =~ "Click to upload"
    end
  end

  defp slot(text), do: [%{__slot__: :inner_block, inner_block: fn _changed, _arg -> text end}]
end
