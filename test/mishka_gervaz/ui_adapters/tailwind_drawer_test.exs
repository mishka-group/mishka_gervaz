defmodule MishkaGervaz.UIAdapters.TailwindDrawerTest do
  @moduledoc """
  The default adapter's `drawer/1`, `sheet/1` and `window/1`: a dialog over a backdrop, drawn hidden
  and opened by `Phoenix.LiveView.JS`, its focus kept inside it. The drawer comes from the right side
  from 640px and is a bottom sheet below; the sheet is a bottom sheet at every width; the window is
  in the middle of the screen from 640px and a bottom sheet below. A `confirm_close` question stands
  on the close button and the backdrop, Escape closes only a panel without one, and a
  `request_close` runs in place of the close. While a relation list in the body is open, Escape
  closes that list and not the panel.
  """
  use ExUnit.Case, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias MishkaGervaz.UIAdapters.Tailwind
  alias Phoenix.LiveView.JS

  defp render(fun, assigns) do
    assigns =
      Map.merge(
        %{__changed__: nil, id: "edit", inner_block: body(), title: "Edit product"},
        assigns
      )

    Tailwind
    |> apply(fun, [assigns])
    |> rendered_to_string()
    |> LazyHTML.from_fragment()
  end

  defp body do
    assigns = %{}

    inner_block = fn _changed, _arg ->
      ~H"""
      <p id="body">Body</p>
      """
    end

    [%{__slot__: :inner_block, inner_block: inner_block}]
  end

  defp fields_body do
    assigns = %{}

    inner_block = fn _changed, _arg ->
      ~H"""
      <label for="name">Name</label>
      <input id="name" name="name" />
      <button id="save" type="submit">Save</button>
      """
    end

    [%{__slot__: :inner_block, inner_block: inner_block}]
  end

  defp stepped_body do
    assigns = %{}

    inner_block = fn _changed, _arg ->
      ~H"""
      <div role="tablist"><button id="tab-one" type="button">One</button></div>
      <div id="step-one" data-step="one" hidden><input id="one" name="one" /></div>
      <div id="step-two" data-step="two" data-panel-focus><input id="two" name="two" /></div>
      """
    end

    [%{__slot__: :inner_block, inner_block: inner_block}]
  end

  # A body with a relation list of the adapter, open or shut, as a form in the panel draws it.
  defp list_body(fun, open?) do
    assigns = %{
      list: %{
        __changed__: nil,
        name: :tag_ids,
        filter_name: :tag_ids,
        table_id: "edit",
        options: [{"Heavy", "1"}],
        value: "",
        selected: [],
        disabled: false,
        dropdown_open?: open?,
        myself: nil
      },
      fun: fun
    }

    inner_block = fn _changed, _arg ->
      ~H"""
      {apply(Tailwind, @fun, [@list])}
      """
    end

    [%{__slot__: :inner_block, inner_block: inner_block}]
  end

  # The panel the Escape binding runs its close on, found in the drawn page as the browser finds
  # it, with the close it runs there.
  defp escaped(doc) do
    [["exec", %{"attr" => "data-esc", "to" => to}]] =
      ops(attr(doc, "#edit-panel", "phx-window-keydown"))

    {attr(doc, to, "id"), attr(doc, to, "data-esc")}
  end

  # The elements the open's `focus_first` runs on, found in the drawn panel as the browser finds them.
  defp focused_on_open(doc) do
    [mounted] = attr(doc, "#edit", "phx-mounted")
    [["focus_first", %{"to" => selector}]] = focus_ops(mounted)
    doc |> one(selector) |> LazyHTML.attribute("id")
  end

  defp focus_ops(encoded) do
    encoded
    |> Jason.decode!()
    |> Enum.filter(fn [op, _args] -> op in ["focus", "focus_first"] end)
  end

  defp ops([encoded]), do: Jason.decode!(encoded)

  defp one(doc, selector), do: LazyHTML.query(doc, selector)
  defp attr(doc, selector, name), do: doc |> one(selector) |> LazyHTML.attribute(name)

  for fun <- [:drawer, :sheet, :window] do
    describe "#{fun}" do
      test "is a labelled dialog over a backdrop, drawn hidden, holding its body" do
        doc = render(unquote(fun), %{})

        assert attr(doc, "#edit", "class") |> hd() =~ "hidden"
        assert attr(doc, "#edit-panel", "role") == ["dialog"]
        assert attr(doc, "#edit-panel", "aria-modal") == ["true"]
        assert attr(doc, "#edit-panel", "aria-labelledby") == ["edit-title"]
        assert one(doc, "#edit-title") |> LazyHTML.text() =~ "Edit product"

        assert one(doc, ~s|#edit-panel #edit-body[data-role="gervaz-panel-body"] #body|)
               |> Enum.count() == 1

        assert one(doc, "#edit-backdrop[aria-hidden]") |> Enum.count() == 1
      end

      test "keeps the focus inside its panel" do
        doc = render(unquote(fun), %{})

        assert attr(doc, "#edit-panel", "phx-hook") == ["Phoenix.FocusWrap"]
        assert one(doc, "#edit-panel > #edit-panel-start[tabindex]") |> Enum.count() == 1
        assert one(doc, "#edit-panel > #edit-panel-end[tabindex]") |> Enum.count() == 1
      end

      test "takes no focus of its own, so the field its open focused keeps it after the transition" do
        doc = render(unquote(fun), %{show: true, inner_block: fields_body()})

        assert attr(doc, "#edit-panel", "phx-hook") == ["Phoenix.FocusWrap"]
        assert attr(doc, "#edit-panel", "tabindex") == []
      end

      test "focuses the first field of its body as it opens, the close button staying before it" do
        doc = render(unquote(fun), %{show: true, inner_block: fields_body()})

        assert focused_on_open(doc) == ["edit-body"]

        ids =
          doc
          |> one("#edit-panel button, #edit-panel input, #edit-panel [tabindex]")
          |> LazyHTML.attribute("id")

        assert Enum.take(ids, 4) == ["edit-panel-start", "edit-close", "edit-body-start", "name"]
        assert attr(doc, "#edit-body > :first-child", "id") == ["edit-body-start"]
        assert attr(doc, "#edit-body-start", "tabindex") == ["-1"]
        assert attr(doc, "#edit-panel", "phx-key") == ["escape"]
      end

      test "focuses the first field of the step marked data-panel-focus, not the tabs before it" do
        doc = render(unquote(fun), %{show: true, inner_block: stepped_body()})

        assert focused_on_open(doc) == ["step-two"]
        assert one(doc, "#step-two input") |> LazyHTML.attribute("id") == ["two"]
      end

      test "scrolls its body back to the top as it closes, before it hands the focus back" do
        doc = render(unquote(fun), %{on_close: JS.push("close_drawer")})

        [click] = attr(doc, "#edit-close", "phx-click")
        ops = click |> Jason.decode!() |> Enum.map(&hd/1)

        assert [["focus", %{"to" => "#edit-body-start"}]] = focus_ops(click)
        assert Enum.find_index(ops, &(&1 == "focus")) < Enum.find_index(ops, &(&1 == "hide"))
        assert List.last(ops) == "pop_focus"
      end

      test "runs its request_close in place of the close, from its button, its backdrop and Escape" do
        doc =
          render(unquote(fun), %{
            request_close: JS.push("ask_close"),
            on_close: JS.push("close_drawer")
          })

        for selector <- ["#edit-close", "#edit-backdrop"] do
          [click] = attr(doc, selector, "phx-click")
          assert click =~ "ask_close"
          refute click =~ "close_drawer"
          refute click =~ "edit-panel"
        end

        assert {["edit-panel"], [escape]} = escaped(doc)
        assert escape =~ "ask_close"
        refute escape =~ "close_drawer"
      end

      test "Escape closes only an open relation list in its body, and the panel once none is open" do
        for list <- [:search_select, :multi_select], open? <- [true, false] do
          doc =
            render(unquote(fun), %{
              request_close: JS.push("ask_close"),
              inner_block: list_body(list, open?)
            })

          {panel, escape} = escaped(doc)

          assert panel == if(open?, do: [], else: ["edit-panel"]), "#{list} open: #{open?}"
          assert Enum.all?(escape, &(&1 =~ "ask_close")), "#{list}"
        end
      end

      test "opens as it is drawn with show, and not without" do
        assert attr(render(unquote(fun), %{show: true}), "#edit", "phx-mounted") |> hd() =~
                 "edit-panel"

        assert attr(render(unquote(fun), %{}), "#edit", "phx-mounted") == []
      end

      test "closes from its button, its backdrop and Escape, running on_close" do
        doc = render(unquote(fun), %{on_close: JS.push("close_drawer")})

        for selector <- [~s|[data-role="gervaz-panel-close"]|, "#edit-backdrop"] do
          [click] = attr(doc, selector, "phx-click")
          assert click =~ "close_drawer"
          assert click =~ "edit-panel"
        end

        assert {["edit-panel"], [escape]} = escaped(doc)
        assert escape =~ "close_drawer"
        assert escape =~ "edit-panel"
        assert attr(doc, "#edit-panel", "phx-key") == ["escape"]
      end

      test "marks the page's body with its kind while open, and every close takes the mark away" do
        kind = Atom.to_string(unquote(fun))
        doc = render(unquote(fun), %{show: true, on_close: JS.push("close_drawer")})

        assert ["set_attr", %{"attr" => ["data-gervaz-panel", kind], "to" => "body"}] in ops(
                 attr(doc, "#edit", "phx-mounted")
               )

        closes = [
          attr(doc, "#edit-close", "phx-click"),
          attr(doc, "#edit-backdrop", "phx-click"),
          attr(doc, "#edit-panel", "data-esc"),
          attr(doc, "#edit", "phx-remove")
        ]

        for close <- closes do
          assert ["remove_attr", %{"attr" => "data-gervaz-panel", "to" => "body"}] in ops(close)
        end
      end

      test "a request_close that takes the panel away still takes the body's mark away" do
        doc = render(unquote(fun), %{show: true, request_close: JS.push("ask_close")})

        refute attr(doc, "#edit-close", "phx-click") |> hd() =~ "data-gervaz-panel"

        assert ["remove_attr", %{"attr" => "data-gervaz-panel", "to" => "body"}] in ops(
                 attr(doc, "#edit", "phx-remove")
               )
      end

      test "asks its confirm_close first, and then Escape does not close it" do
        doc = render(unquote(fun), %{confirm_close: "Discard your changes?"})

        assert attr(doc, ~s|[data-role="gervaz-panel-close"]|, "data-confirm") == [
                 "Discard your changes?"
               ]

        assert attr(doc, "#edit-backdrop", "data-confirm") == ["Discard your changes?"]
        assert attr(doc, "#edit-panel", "phx-window-keydown") == []
        assert attr(doc, "#edit-panel", "data-esc") == []
      end
    end
  end

  defp actions_slot do
    assigns = %{}

    inner_block = fn _changed, _arg ->
      ~H"""
      <button id="archive">Archive</button>
      """
    end

    [%{__slot__: :actions, inner_block: inner_block}]
  end

  defp head(doc), do: one(doc, ~s|[data-role="gervaz-panel-head"]|)

  for fun <- [:drawer, :sheet, :window] do
    describe "#{fun} head" do
      test "draws the icon tile in its tone, the sub line and the chips under the title" do
        doc =
          render(unquote(fun), %{
            icon: "hero-receipt-percent",
            tone: :warn,
            sub: "MS-1042 · Jane Doe",
            chips: [{:ok, "Paid"}, "Card"]
          })

        [tile] = attr(doc, ~s|[data-role="gervaz-panel-tile"]|, "data-tone")
        assert tile == "warn"

        assert one(doc, ~s|[data-role="gervaz-panel-tile"] .hero-receipt-percent|) |> Enum.count() ==
                 1

        assert one(doc, "#edit-sub") |> LazyHTML.text() =~ "MS-1042 · Jane Doe"
        assert attr(doc, "#edit-panel", "aria-describedby") == ["edit-sub"]

        chips = one(doc, ~s|[data-role="gervaz-panel-chip"]|)
        assert Enum.map(chips, &LazyHTML.text/1) |> Enum.map(&String.trim/1) == ["Paid", "Card"]
        assert LazyHTML.attribute(chips, "data-tone") == ["ok", "mute"]
      end

      test "draws no tile, sub line or chips when none is given" do
        doc = render(unquote(fun), %{})

        assert one(doc, ~s|[data-role="gervaz-panel-tile"]|) |> Enum.count() == 0
        assert one(doc, "#edit-sub") |> Enum.count() == 0
        assert one(doc, ~s|[data-role="gervaz-panel-chip"]|) |> Enum.count() == 0
      end

      test "puts its actions in the foot, or in the head beside the close button" do
        foot = render(unquote(fun), %{actions: actions_slot()})

        assert one(foot, ~s|[data-role="gervaz-panel-footer"] #archive|) |> Enum.count() == 1
        assert foot |> head() |> LazyHTML.query("#archive") |> Enum.count() == 0

        top = render(unquote(fun), %{actions: actions_slot(), actions_at: :head})

        assert top
               |> head()
               |> LazyHTML.query(~s|[data-role="gervaz-panel-actions"] #archive|)
               |> Enum.count() == 1

        assert one(top, ~s|[data-role="gervaz-panel-footer"]|) |> Enum.count() == 0
      end

      test "dims its actions' buttons and takes their pointer while their event runs" do
        working = String.split(Tailwind.working_inside_class())

        for {doc, area} <- [
              {render(unquote(fun), %{actions: actions_slot()}), "gervaz-panel-footer"},
              {render(unquote(fun), %{actions: actions_slot(), actions_at: :head}),
               "gervaz-panel-actions"}
            ] do
          [class] = attr(doc, ~s|[data-role="#{area}"]|, "class")
          assert working -- String.split(class) == [], area
        end
      end
    end
  end

  test "the drawer comes from the end side from 640px and rises from the bottom below" do
    [class] = attr(render(:drawer, %{}), "#edit-panel", "class")

    assert class =~ "inset-x-0 bottom-0"
    assert class =~ "sm:inset-y-0 sm:start-auto sm:end-0"
    assert attr(render(:drawer, %{}), "#edit", "data-role") == ["gervaz-drawer"]
  end

  test "the sheet rises from the bottom at every width" do
    doc = render(:sheet, %{})
    [class] = attr(doc, "#edit-panel", "class")

    assert class =~ "inset-x-0 bottom-0"
    refute class =~ "sm:end-0"
    assert attr(doc, "#edit", "data-role") == ["gervaz-sheet"]
  end

  test "the window stands in the middle of the screen from 640px and rises from the bottom below" do
    doc = render(:window, %{})
    [class] = attr(doc, "#edit-panel", "class")

    assert class =~ "inset-x-0 bottom-0"
    assert class =~ "sm:inset-0 sm:m-auto sm:h-fit"
    assert class =~ "sm:w-[min(560px,calc(100vw-48px))]"
    refute class =~ "sm:end-0"
    assert attr(doc, "#edit", "data-role") == ["gervaz-window"]
  end

  test "a window's class replaces its width" do
    [class] = attr(render(:window, %{class: "sm:w-[720px]"}), "#edit-panel", "class")

    assert class =~ "sm:w-[720px]"
    refute class =~ "560px"
  end

  test "a window without a title draws no head and puts its close button in the corner" do
    doc = render(:window, %{title: nil, on_close: JS.push("close_window")})

    assert head(doc) |> Enum.count() == 0
    assert attr(doc, "#edit-panel", "aria-labelledby") == []
    assert attr(doc, "#edit-close", "phx-click") |> hd() =~ "close_window"
    assert attr(doc, "#edit-close", "aria-label") == ["Close"]
  end

  test "a window without a head keeps its close button beside the body's scrollbar" do
    doc = render(:window, %{title: nil})
    [corner] = attr(doc, ~s|#edit-panel > [data-role="gervaz-panel-corner"]|, "class")
    [close] = attr(doc, ~s|[data-role="gervaz-panel-corner"] > #edit-close|, "class")

    assert corner =~ "absolute inset-x-0"
    assert corner =~ "overflow-hidden"
    assert corner =~ "[scrollbar-gutter:stable]"
    assert corner =~ "pointer-events-none"
    assert close =~ "pointer-events-auto"
    refute close =~ "absolute"

    ids = doc |> LazyHTML.query("#edit-panel [id]") |> LazyHTML.attribute("id")

    assert Enum.find_index(ids, &(&1 == "edit-close")) <
             Enum.find_index(ids, &(&1 == "edit-body"))

    assert attr(doc, "#edit-body", "class") |> hd() =~ "overflow-y-auto"
  end

  test "a drawer without a title keeps its head with the close button" do
    doc = render(:drawer, %{title: nil})

    assert head(doc) |> LazyHTML.query("#edit-close") |> Enum.count() == 1
  end

  test "show_drawer/2 and hide_drawer/2 move the panel in and out by JS" do
    assert %JS{ops: [_ | _]} = Tailwind.show_drawer("edit")
    assert %JS{ops: [_ | _]} = Tailwind.hide_sheet(JS.push("closed"), "edit")
  end

  test "hide_drawer/2, hide_sheet/2 and hide_window/2 take the body's mark away" do
    for hide <- [&Tailwind.hide_drawer/2, &Tailwind.hide_sheet/2, &Tailwind.hide_window/2] do
      assert ["remove_attr", %{attr: "data-gervaz-panel", to: "body"}] in hide.(%JS{}, "edit").ops
    end
  end

  test "show_window/2 opens the window's panel and focuses in it, hide_window/2 hands the focus back" do
    shown = Jason.encode!(Tailwind.show_window("edit").ops)
    hidden = Jason.encode!(Tailwind.hide_window(JS.push("closed"), "edit").ops)

    assert shown =~ "#edit-panel"

    assert ["focus_first", %{to: "#edit-body:not(:has([data-panel-focus]))" <> _}] =
             List.last(Tailwind.show_window("edit").ops)

    assert shown =~ "sm:scale-95"
    assert hidden =~ "closed"
    assert hidden =~ "pop_focus"
  end
end
