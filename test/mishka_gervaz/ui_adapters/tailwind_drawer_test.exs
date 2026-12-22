defmodule MishkaGervaz.UIAdapters.TailwindDrawerTest do
  @moduledoc """
  The default adapter's `drawer/1`, `sheet/1` and `window/1`: a dialog over a backdrop, drawn hidden
  and opened by `Phoenix.LiveView.JS`, its focus kept inside it. The drawer comes from the right side
  from 640px and is a bottom sheet below; the sheet is a bottom sheet at every width; the window is
  in the middle of the screen from 640px and a bottom sheet below. A `confirm_close` question stands
  on the close button and the backdrop, Escape closes only a panel without one, and a
  `request_close` runs in place of the close.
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
        assert Enum.take(ops, -2) == ["exec", "remove_attr"]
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

        assert attr(doc, "#edit-panel", "phx-window-keydown") |> hd() =~ "ask_close"
      end

      test "opens as it is drawn with show, and not without" do
        assert attr(render(unquote(fun), %{show: true}), "#edit", "phx-mounted") |> hd() =~
                 "edit-panel"

        assert attr(render(unquote(fun), %{}), "#edit", "phx-mounted") == []
      end

      test "drawn with show and return_focus, it hands the focus back to that element as it closes" do
        mounted = fn assigns ->
          unquote(fun)
          |> render(assigns)
          |> attr("#edit", "phx-mounted")
          |> hd()
          |> JSON.decode!()
        end

        assert [["push_focus", %{"to" => "#open-edit"}] | _] =
                 mounted.(%{show: true, return_focus: "#open-edit"})

        assert [["push_focus", %{"to" => active}], ["push_focus", source] | _] =
                 mounted.(%{show: true})

        assert active =~ ":focus"
        refute source["to"]
      end

      test "closes from its button, its backdrop and Escape, running on_close" do
        doc = render(unquote(fun), %{on_close: JS.push("close_drawer")})

        for selector <- [~s|[data-role="gervaz-panel-close"]|, "#edit-backdrop"] do
          [click] = attr(doc, selector, "phx-click")
          assert click =~ "close_drawer"
          assert click =~ "edit-panel"
        end

        assert attr(doc, "#edit-panel", "phx-window-keydown") |> hd() =~ "close_drawer"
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
          attr(doc, "#edit-panel", "phx-window-keydown"),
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
      end
    end
  end

  defp footer_slot do
    assigns = %{}

    inner_block = fn _changed, _arg ->
      ~H"""
      <button id="save">Save</button>
      """
    end

    [%{__slot__: :footer, inner_block: inner_block}]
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

      test "with its actions in the head, its foot holds only the footer, never a stray word" do
        doc =
          render(unquote(fun), %{
            actions: actions_slot(),
            actions_at: :head,
            footer: footer_slot()
          })

        [foot] = one(doc, ~s|[data-role="gervaz-panel-footer"]|) |> Enum.to_list()

        assert foot |> LazyHTML.text() |> String.trim() == "Save"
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

  defmodule GlyphAdapter do
    @moduledoc false
    use MishkaGervaz.Behaviours.UIAdapter

    def icon(assigns) do
      ~H"""
      <svg data-glyph={@name} class={@class}></svg>
      """
    end
  end

  defp render_with(adapter, fun, assigns) do
    assigns =
      Map.merge(
        %{__changed__: nil, id: "edit", inner_block: body(), title: "Edit product"},
        assigns
      )

    adapter
    |> apply(fun, [assigns])
    |> rendered_to_string()
    |> LazyHTML.from_fragment()
  end

  for fun <- [:drawer, :sheet, :window] do
    test "an adapter's #{fun} draws its head's icon with the adapter's own icon/1" do
      doc = render_with(GlyphAdapter, unquote(fun), %{icon: "flow"})

      assert attr(doc, ~s|[data-role="gervaz-panel-tile"] svg|, "data-glyph") == ["flow"]
      assert attr(doc, ~s|[data-role="gervaz-panel-tile"] svg|, "class") == ["size-[18px]"]
    end
  end

  test "the stock window draws a hero icon name as before" do
    doc = render(:window, %{icon: "hero-bolt"})

    assert one(doc, ~s|[data-role="gervaz-panel-tile"] .hero-bolt|) |> Enum.count() == 1
  end

  test "a window's head, tile, icon, title, sub line, body and foot take their own classes" do
    doc =
      render_with(GlyphAdapter, :window, %{
        icon: "flow",
        sub: "Saved as a draft",
        footer: actions_slot(),
        head_class: "flex gap-[13px] px-6",
        tile_class: "grid size-[42px] rounded-[13px]",
        icon_class: "size-[19px]",
        title_class: "text-[19px] font-semibold",
        sub_class: "text-[12.5px]",
        body_class: "px-6 py-5",
        footer_class: "flex gap-2.5 bg-[#faf9f6] px-6"
      })

    classes = fn selector -> doc |> attr(selector, "class") |> hd() |> String.split() end

    assert "gap-[13px]" in classes.(~s|[data-role="gervaz-panel-head"]|)
    refute "border-b" in classes.(~s|[data-role="gervaz-panel-head"]|)
    assert "size-[42px]" in classes.(~s|[data-role="gervaz-panel-tile"]|)
    assert "bg-[#f2f1fc]" in classes.(~s|[data-role="gervaz-panel-tile"]|)
    assert classes.(~s|[data-role="gervaz-panel-tile"] svg|) == ["size-[19px]"]
    assert "text-[19px]" in classes.("#edit-title")
    assert "text-[12.5px]" in classes.("#edit-sub")
    assert "px-6" in classes.("#edit-body")
    assert "overflow-y-auto" in classes.("#edit-body")
    assert "bg-[#faf9f6]" in classes.(~s|[data-role="gervaz-panel-footer"]|)
    refute "justify-end" in classes.(~s|[data-role="gervaz-panel-footer"]|)

    for id <- ~w(edit-panel edit-title edit-sub edit-body edit-close) do
      assert one(doc, "#" <> id) |> Enum.count() == 1
    end

    assert attr(doc, "#edit-panel", "aria-labelledby") == ["edit-title"]
  end

  for title <- ["Edit product", nil] do
    test "a window's close button takes its class and draws its icon with the adapter's icon/1 (title #{inspect(title)})" do
      doc =
        render_with(GlyphAdapter, :window, %{
          title: unquote(title),
          close_class: "grid size-[34px] rounded-[10px] border",
          close_icon: "x",
          close_icon_class: "size-[15px]"
        })

      classes = doc |> attr("#edit-close", "class") |> hd() |> String.split()

      assert "size-[34px]" in classes
      refute "size-8" in classes
      refute "size-11" in classes
      assert attr(doc, "#edit-close svg", "data-glyph") == ["x"]
      assert attr(doc, "#edit-close svg", "class") == ["size-[15px]"]
      assert attr(doc, "#edit-close", "aria-label") == ["Close"]
    end
  end

  test "a window's radius_class replaces its corners, its width unchanged" do
    stock = render(:window, %{}) |> attr("#edit-panel", "class") |> hd() |> String.split()
    assert "sm:rounded-[18px]" in stock

    doc = render(:window, %{radius_class: "rounded-t-[20px] sm:rounded-[20px]"})
    classes = doc |> attr("#edit-panel", "class") |> hd() |> String.split()

    assert "sm:rounded-[20px]" in classes
    refute Enum.any?(classes, &String.contains?(&1, "rounded-[18px]"))
    refute "rounded-t-[18px]" in classes
    assert "sm:w-[min(560px,calc(100vw-48px))]" in classes
  end

  test "a drawer keeps its own corners by default" do
    classes = render(:drawer, %{}) |> attr("#edit-panel", "class") |> hd() |> String.split()
    assert "sm:rounded-s-[18px]" in classes
  end

  test "a foot fills the row on a phone unless footer_fill is false" do
    foot = fn assigns ->
      render(:window, Map.put(assigns, :footer, actions_slot()))
      |> attr(~s|[data-role="gervaz-panel-footer"]|, "class")
      |> hd()
      |> String.split()
    end

    assert "max-[640px]:[&>*]:flex-1" in foot.(%{})
    assert "max-[640px]:[&>*]:min-h-[48px]" in foot.(%{})

    kept = foot.(%{footer_fill: false})
    refute "max-[640px]:[&>*]:flex-1" in kept
    refute "max-[640px]:[&>*]:min-h-[48px]" in kept
    assert "flex-none" in kept
  end

  test "a stock close button keeps its hero icon" do
    assert one(render(:window, %{}), "#edit-close .hero-x-mark") |> Enum.count() == 1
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

  test "a close lets clicks through the panel and its backdrop from its start, an open takes them back" do
    layers = "#edit, #edit-backdrop, #edit-panel"

    for {show, hide} <- [
          {&Tailwind.show_drawer/2, &Tailwind.hide_drawer/2},
          {&Tailwind.show_sheet/2, &Tailwind.hide_sheet/2},
          {&Tailwind.show_window/2, &Tailwind.hide_window/2}
        ] do
      assert [["add_class", %{names: ["pointer-events-none"], to: ^layers}] | _] =
               hide.(%JS{}, "edit").ops

      assert Enum.any?(
               show.(%JS{}, "edit").ops,
               &match?(["remove_class", %{names: ["pointer-events-none"], to: ^layers}], &1)
             )
    end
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
    assert hidden =~ "data-focus-back"
  end

  test "the focus goes back to the button pressed or, when the server opened the panel, to the element that had it" do
    for fun <- [:drawer, :sheet, :window] do
      assert ops(attr(render(fun, %{}), "#edit", "data-focus-back")) == [
               ["pop_focus", %{}],
               ["pop_focus", %{}]
             ]
    end

    assert [
             ["push_focus", %{to: "body:not(:has(:focus)), :focus"}],
             ["push_focus", source] | _
           ] = Tailwind.show_window("edit").ops

    refute source[:to]
  end

  test "a close gives the focus back only while its panel is open, so one Escape heard by every panel does it once" do
    for {show, hide} <- [
          {&Tailwind.show_drawer/2, &Tailwind.hide_drawer/2},
          {&Tailwind.show_sheet/2, &Tailwind.hide_sheet/2},
          {&Tailwind.show_window/2, &Tailwind.hide_window/2}
        ] do
      assert Enum.any?(
               show.(%JS{}, "edit").ops,
               &match?(["set_attr", %{attr: ["data-open", "true"], to: "#edit"}], &1)
             )

      ops = hide.(%JS{}, "edit").ops
      refute Enum.any?(ops, &match?(["pop_focus", _], &1))

      assert [
               ["exec", %{attr: "data-focus-back", to: "#edit[data-open]"}],
               ["remove_attr", %{attr: "data-open", to: "#edit"}]
             ] = Enum.take(ops, -2)
    end
  end

  describe "an Escape right after typing" do
    # A field's typing waits out its debounce. The panel's Escape blurs the focused field first,
    # which sends that typing, and then runs the close, so the server knows the form holds
    # changes and asks first. It is plain `Phoenix.LiveView.JS`, so a page that loads none of
    # gervaz's hooks draws the panel without an unknown hook.
    defp field_body do
      assigns = %{}

      inner_block = fn _changed, _arg ->
        ~H"""
        <form><input id="name" name="name" phx-debounce="300" /></form>
        """
      end

      [%{inner_block: inner_block}]
    end

    @blur [
      "dispatch",
      %{
        "event" => "blur",
        "to" => "#edit-panel :is(input, textarea, select):focus",
        "bubbles" => false
      }
    ]

    for fun <- [:drawer, :sheet, :window] do
      test "#{fun}'s Escape blurs the focused field of the panel, then runs its close" do
        doc =
          render(unquote(fun), %{on_close: JS.push("close_drawer"), inner_block: field_body()})

        assert [@blur | close] = ops(attr(doc, "#edit-panel", "phx-window-keydown"))
        assert close == ops(attr(doc, "#edit-close", "phx-click"))

        ["dispatch", %{"to" => selector}] = @blur
        field = String.replace_suffix(selector, ":focus", "")
        assert doc |> one(field) |> LazyHTML.attribute("id") == ["name"]
      end

      test "#{fun}'s Escape blurs the field before a request_close too, and needs no hook of gervaz" do
        doc = render(unquote(fun), %{request_close: JS.push("ask_close"), show: true})

        assert [@blur, ["push", %{"event" => "ask_close"}]] =
                 ops(attr(doc, "#edit-panel", "phx-window-keydown"))

        assert doc |> one("[phx-hook]") |> LazyHTML.attribute("phx-hook") == ["Phoenix.FocusWrap"]
      end

      test "#{fun}'s Escape pushes a request_close given as an event name after the blur" do
        doc = render(unquote(fun), %{request_close: "close_panel", show: true})

        assert [@blur, ["push", %{"event" => "close_panel"}]] =
                 ops(attr(doc, "#edit-panel", "phx-window-keydown"))

        assert attr(doc, "#edit-close", "phx-click") == ["close_panel"]
        assert attr(doc, "#edit-backdrop", "phx-click") == ["close_panel"]
      end
    end
  end
end
