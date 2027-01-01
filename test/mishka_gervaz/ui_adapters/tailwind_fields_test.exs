defmodule MishkaGervaz.UIAdapters.TailwindFieldsTest do
  @moduledoc """
  Every field of the default adapter wears the same design, on and off.

  Two things had drifted. Half the inputs switched themselves off with `bg-gray-100` — Tailwind's
  COOL grey, next to this palette's warm neutrals — so a Category waiting on a Site read as a
  different kind of control rather than the same one, switched off. And four inputs kept a private
  copy of the FILTER look, so inside a form a number or a date sat at 42px on white beside a text
  field at 44px on `#faf9f6`.
  """
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias MishkaGervaz.UIAdapters.Tailwind

  defp render(fun, assigns) do
    %{__changed__: nil, name: "form[thing]", value: "", disabled: false, readonly: false}
    |> Map.merge(assigns)
    |> then(&apply(Tailwind, fun, [&1]))
    |> rendered_to_string()
  end

  @off [
    "text_input",
    "password_input",
    "date_input",
    "datetime_input",
    "time_input",
    "number_input",
    "textarea"
  ]

  describe "the switched-off look" do
    test "is the same one for every field kind" do
      for fun <- @off do
        html = render(String.to_existing_atom(fun), %{disabled: true})

        assert html =~ Tailwind.disabled_class(), "#{fun} draws its own disabled state"
        refute html =~ "bg-gray-100", "#{fun} is still on the cool grey"
      end
    end

    test "readonly reads as disabled, because it is the same to a reader" do
      assert render(:text_input, %{readonly: true}) =~ Tailwind.disabled_class()
      assert render(:number_input, %{readonly: true}) =~ Tailwind.disabled_class()
    end

    test "an enabled field carries none of it" do
      refute render(:text_input, %{}) =~ "cursor-not-allowed"
      refute render(:number_input, %{}) =~ "cursor-not-allowed"
    end

    test "it is warm, and it is one string" do
      assert Tailwind.disabled_class() =~ "bg-[#f6f5f2]"
      refute Tailwind.disabled_class() =~ "gray"
    end
  end

  describe "the form look" do
    # A FORM FIELD SITS IN A FIELD CARD (44px, #faf9f6); a filter sits on the page (42px, white).
    # These four asked for neither — they hardcoded the filter one and wore it in both places.
    test "a field with no opinion gets the form variant" do
      for fun <- [:number_input, :date_input, :datetime_input, :time_input, :password_input] do
        html = render(fun, %{})

        assert html =~ "h-11", "#{fun} is not the form height"
        assert html =~ "bg-[#faf9f6]", "#{fun} is not the form ground"
      end
    end

    test "a filter still asks for the filter variant" do
      html = render(:number_input, %{search: true})

      assert html =~ "h-[42px]"
      assert html =~ "bg-white"
    end

    test "a caller's own class still wins outright" do
      assert render(:number_input, %{class: "my-field"}) =~ ~s(class="my-field)
    end
  end

  # A RELATION FIELD SITS BESIDE THE OTHERS, so it has to be the same field. It used to pass the
  # form look as a literal — a workaround for an adapter that defaulted to the filter one — and the
  # literal had drifted: 12px of radius against 11, semibold against medium.
  describe "a relation field in a form" do
    test "is drawn by the adapter, not by a copy of the adapter" do
      assigns = %{
        __changed__: nil,
        name: :site_id,
        field: nil,
        options: [],
        placeholder: "Select site...",
        value: "",
        disabled: false
      }

      html = rendered_to_string(Tailwind.search_select(assigns))

      assert html =~ "rounded-[11px]"
      assert html =~ "h-11"
      assert html =~ "bg-[#faf9f6]"
      refute html =~ "rounded-[12px]"
    end

    test "and the type no longer carries one" do
      source = File.read!("lib/mishka_gervaz/form/types/field/relation.ex")

      refute source =~ "rounded-[12px]"
    end
  end

  describe "a search select's clear button" do
    defp clear_buttons(extra) do
      %{
        __changed__: nil,
        name: :country,
        filter_name: :country,
        options: [],
        selected_options: [{"Germany", "DE"}],
        value: "DE",
        disabled: false
      }
      |> Map.merge(extra)
      |> Tailwind.search_select()
      |> rendered_to_string()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("[data-role=gervaz-search-clear]")
    end

    test "is drawn only when asked for, with a value, an enabled box and nothing loading" do
      assert [_button] = Enum.to_list(clear_buttons(%{clearable: true}))
      assert Enum.empty?(clear_buttons(%{}))
      assert Enum.empty?(clear_buttons(%{clearable: true, value: ""}))
      assert Enum.empty?(clear_buttons(%{clearable: true, disabled: true}))
      assert Enum.empty?(clear_buttons(%{clearable: true, loading?: true}))
    end

    test "reads Clear, sends the clear and keeps a touch target on a touch screen" do
      button = clear_buttons(%{clearable: true})

      assert LazyHTML.attribute(button, "aria-label") == ["Clear"]
      assert LazyHTML.attribute(button, "phx-click") == ["relation_clear"]
      assert LazyHTML.attribute(button, "phx-value-filter") == ["country"]
      assert hd(LazyHTML.attribute(button, "class")) =~ "pointer-coarse:w-11"
      assert hd(LazyHTML.attribute(button, "class")) =~ "inset-y-0"
    end
  end

  # A DEPENDENT FIELD WAITING ON ITS PARENT is not drawn as an input at all — the standard template
  # puts a stand-in in its place, and that stand-in is the one the design report came in about:
  # `rounded` (4px) and `bg-gray-100`, beside a 44px `rounded-[11px]` field on `#faf9f6`. It needs
  # the adapter's own numbers, and it is asserted here rather than rendered because reaching it
  # needs a mounted component, a loaded form and a parent field with no value.
  #
  # TWO STAND-INS, because the field is waiting for two different things. Waiting for a CHOICE is
  # switched off and says so; waiting for OPTIONS is a control on its way and is drawn as a
  # skeleton, the same as every list in this admin.
  # GROUPED AS `select/1`'s ARE: each group under its label, and a grouped option says which group it
  # came from once picked.
  describe "a search select with grouped options" do
    defp grouped_select(value) do
      %{
        __changed__: nil,
        name: :record,
        field: nil,
        options: [
          {"Nothing", "__nil__"},
          {"Blog", [{"Post", "blog:post"}, {"Tag", "blog:tag"}]},
          {"Docs", [{"Page", "docs:page"}]}
        ],
        value: value,
        disabled: false,
        dropdown_open?: true
      }
      |> Tailwind.search_select()
      |> rendered_to_string()
    end

    test "draws each group under its label, its options by their own label" do
      html = grouped_select("")

      assert html =~ ~r/uppercase[^"]*">\s*Blog\s*</
      assert html =~ ~r/uppercase[^"]*">\s*Docs\s*</
      assert html =~ ~r/phx-value-id="blog:post" phx-value-label="Blog · Post">\s*Post\s*</
    end

    test "a picked grouped option reads with its group, first, and not again in its group" do
      html = grouped_select("blog:post")

      assert html =~ ~s(name="_search_record" value="Blog · Post")
      assert html =~ ~r/phx-value-id="blog:post" phx-value-label="Blog · Post">\s*Blog · Post\s*</
      refute html =~ ~r/phx-value-id="blog:post" phx-value-label="Blog · Post">\s*Post\s*</
      assert html =~ ~r/phx-value-id="blog:tag" phx-value-label="Blog · Tag">\s*Tag\s*</
    end
  end

  # A SEARCH THAT MATCHES NOTHING reads the empty text: the picked option, which comes from
  # `selected_options` and not from the search, is listed only while nothing is typed or when its
  # label holds the text.
  describe "a search select searched while an option is picked" do
    defp searched_select(search_term, options) do
      %{
        __changed__: nil,
        name: :product,
        field: nil,
        options: options,
        selected_options: [{"Starter kit", "p1"}],
        value: "p1",
        search_term: search_term,
        disabled: false,
        dropdown_open?: true,
        empty_text: "Nothing matches"
      }
      |> Tailwind.search_select()
      |> rendered_to_string()
    end

    test "a search that finds nothing reads the empty text, not the picked option" do
      html = searched_select("zzz", [])

      assert html =~ "Nothing matches"
      refute html =~ ~s(phx-value-id="p1")
    end

    test "with no search the picked option leads the list" do
      html = searched_select(nil, [{"Pro kit", "p2"}])

      assert html =~ ~s(phx-value-id="p1")
      refute html =~ "Nothing matches"
    end

    test "a search the picked label matches, or one that found it, keeps it listed" do
      assert searched_select("starter", []) =~ ~s(phx-value-id="p1")
      assert searched_select("kit", [{"Starter kit", "p1"}]) =~ ~s(phx-value-id="p1")
    end

    # LiveView keeps a focused input's typed text through a redraw, so the hook writes the picked
    # label back from `data-label` as Escape, a click away or Tab closes the list without a pick.
    test "the box carries the picked label for the hook to put back, empty with no pick" do
      input = fn html ->
        html |> LazyHTML.from_fragment() |> LazyHTML.query("input[role=combobox]")
      end

      assert "zzz" |> searched_select([]) |> input.() |> LazyHTML.attribute("data-label") == [
               "Starter kit"
             ]

      none =
        %{__changed__: nil, name: :product, field: nil, options: [], value: "", search_term: "zz"}
        |> Tailwind.search_select()
        |> rendered_to_string()
        |> input.()

      assert LazyHTML.attribute(none, "data-label") == [""]
      assert LazyHTML.attribute(none, "value") == ["zz"]
    end
  end

  describe "a combobox's box" do
    # A box that holds the focus keeps its text through a redraw, so the hook writes a changed
    # `data-label` into it, unless the person typed in it since.
    test "carries the value it shows for the hook, empty with none" do
      for {value, label} <- [{"ar", "ar"}, {Decimal.new("1.50"), "1.50"}, {nil, ""}] do
        input =
          %{__changed__: nil, name: "language", options: [{"Arabic", "ar"}], value: value}
          |> Map.put(:placeholder, nil)
          |> Tailwind.combobox()
          |> rendered_to_string()
          |> LazyHTML.from_fragment()
          |> LazyHTML.query("input[role=combobox]")

        assert LazyHTML.attribute(input, "data-label") == [label]
      end
    end
  end

  describe "a multi select searched while options are picked" do
    defp searched_multi(search_term, options) do
      html =
        %{
          __changed__: nil,
          name: "products",
          filter_name: :products,
          table_id: "coupon",
          options: options,
          selected: ["p1"],
          selected_options: [{"Starter kit", "p1"}],
          search_term: search_term,
          show_selected: true,
          dropdown_open?: true,
          empty_text: "Nothing matches"
        }
        |> Tailwind.multi_select()
        |> rendered_to_string()

      {html, LazyHTML.from_fragment(html)}
    end

    defp listed_ids(doc),
      do: doc |> LazyHTML.query("[role=listbox] [role=option]") |> LazyHTML.attribute("id")

    test "a search that finds nothing reads the empty text, and the chip still shows the pick" do
      {html, doc} = searched_multi("zzz", [])

      assert listed_ids(doc) == []
      assert html =~ "Nothing matches"

      assert doc |> LazyHTML.query("[data-role=gervaz-multi-selected]") |> LazyHTML.text() =~
               "Starter kit"
    end

    test "with no search a pick the loaded options do not hold is listed after them" do
      {html, doc} = searched_multi(nil, [{"Pro kit", "p2"}])

      assert listed_ids(doc) == [
               "multi-select-coupon-products-list-p2",
               "multi-select-coupon-products-list-p1"
             ]

      refute html =~ "Nothing matches"
    end

    test "the box's label for the hook is empty, so a list closed without a pick empties it" do
      {_html, doc} = searched_multi("zzz", [])

      assert doc |> LazyHTML.query("input[role=combobox]") |> LazyHTML.attribute("data-label") ==
               [""]
    end

    test "a search the pick's label holds, or one that found it, keeps it listed" do
      {_html, doc} = searched_multi("starter", [])
      assert listed_ids(doc) == ["multi-select-coupon-products-list-p1"]

      {_html, doc} = searched_multi("kit", [{"Starter kit", "p1"}])
      assert listed_ids(doc) == ["multi-select-coupon-products-list-p1"]
    end
  end

  describe "a search select read by its roles" do
    defp open_select(value) do
      %{
        __changed__: nil,
        id: "entry-form_record",
        name: :record,
        field: nil,
        options: [
          {"Nothing", "__nil__"},
          {"Blog", [{"Post", "blog:post"}, {"Tag", "blog:tag"}]},
          {"Docs", [{"Page", "docs:page"}]}
        ],
        value: value,
        disabled: false,
        dropdown_open?: true
      }
      |> Tailwind.search_select()
      |> rendered_to_string()
      |> LazyHTML.from_fragment()
    end

    defp attrs(html, selector, name),
      do: html |> LazyHTML.query(selector) |> LazyHTML.attribute(name)

    test "the input is a combobox over the list it opens" do
      html = open_select("")
      input = "input[name=_search_record]"
      list = "search-select--record-list"

      assert attrs(html, input, "role") == ["combobox"]
      assert attrs(html, input, "aria-autocomplete") == ["list"]
      assert attrs(html, input, "aria-controls") == [list]

      assert attrs(html, "##{list}", "role") == ["listbox"]
      assert attrs(html, "##{list}", "aria-labelledby") == ["entry-form_record-label"]
    end

    test "every choice is an option, and only the picked one is selected" do
      html = open_select("blog:tag")

      assert attrs(html, "[role=listbox] button", "role") == List.duplicate("option", 4)

      assert attrs(html, "[role=option][aria-selected=true]", "phx-value-id") == ["blog:tag"]
      assert length(attrs(html, "[role=option][aria-selected=false]", "phx-value-id")) == 3
    end

    test "a group is named by its heading" do
      html = open_select("")

      for {label, value} <- [{"Blog", "blog:post"}, {"Docs", "docs:page"}] do
        [group] = attrs(html, "[role=group]:has([phx-value-id='#{value}'])", "aria-labelledby")
        assert html |> LazyHTML.query("##{group}") |> LazyHTML.text() |> String.trim() == label
      end
    end

    test "the keyboard runs in the search select hook, which reopens the list with the focus event" do
      html = open_select("")
      [box] = html |> LazyHTML.query("div:has(> div > input[role=combobox])") |> Enum.to_list()

      assert LazyHTML.attribute(box, "phx-hook") == [
               "MishkaGervaz.UIAdapters.Tailwind.SearchSelect"
             ]

      [open] = LazyHTML.attribute(box, "data-open")

      assert [["push", %{"event" => "relation_focus", "value" => %{"filter" => "record"}}]] =
               JSON.decode!(open)
    end

    test "the hook closes the list on Escape with the same event the window binding sends" do
      html = open_select("")
      [box] = html |> LazyHTML.query("div:has(> div > input[role=combobox])") |> Enum.to_list()
      [close] = LazyHTML.attribute(box, "data-close")

      assert [
               [
                 "push",
                 %{"event" => "relation_close_dropdown", "value" => %{"filter" => "record"}}
               ]
             ] =
               JSON.decode!(close)
    end

    test "every option has an id the input can name as the highlighted one" do
      html = open_select("")
      ids = attrs(html, "[role=option]", "id")

      assert ids ==
               Enum.map(
                 ~w(__nil__ blog:post blog:tag docs:page),
                 &"search-select--record-list-#{&1}"
               )

      assert ids == Enum.uniq(ids)
      refute attrs(html, "input[role=combobox]", "aria-activedescendant") |> Enum.any?()
    end

    test "Enter in the search box is left to the hook, not bound to the form's submit" do
      html = open_select("")
      input = "input[name=_search_record]"

      assert attrs(html, input, "phx-keydown") == []
      assert attrs(html, input, "type") == ["text"]
      assert attrs(html, "[role=option]", "type") |> Enum.uniq() == ["button"]
      assert LazyHTML.query(html, "[type=submit]") |> Enum.to_list() == []
    end

    test "the hook is shipped as colocated JavaScript the host bundles" do
      [js] =
        [
          Mix.Project.build_path(),
          "phoenix-colocated/mishka_gervaz/MishkaGervaz.UIAdapters.Tailwind/*.js"
        ]
        |> Path.join()
        |> Path.wildcard()
        |> Enum.map(&File.read!/1)
        |> Enum.filter(&(&1 =~ "gervaz-relation-list"))

      for key <-
            ~w(ArrowDown ArrowUp Enter Escape stopPropagation aria-activedescendant aria-multiselectable preventDefault scrollIntoView) do
        assert js =~ key, "the hook does not handle #{key}"
      end
    end

    test "the first arrow goes on from the picked option, which leads the list" do
      [js] =
        [
          Mix.Project.build_path(),
          "phoenix-colocated/mishka_gervaz/MishkaGervaz.UIAdapters.Tailwind/*.js"
        ]
        |> Path.join()
        |> Path.wildcard()
        |> Enum.map(&File.read!/1)
        |> Enum.filter(&(&1 =~ "gervaz-relation-list"))

      assert js =~
               ~s|current === -1 && one ? options.findIndex((o) => o.getAttribute("aria-selected") === "true") : current|

      assert js =~ "(from + step + options.length) % options.length"
    end

    test "the hook selects the picked label on focus so typing replaces it" do
      [js] =
        [
          Mix.Project.build_path(),
          "phoenix-colocated/mishka_gervaz/MishkaGervaz.UIAdapters.Tailwind/*.js"
        ]
        |> Path.join()
        |> Path.wildcard()
        |> Enum.map(&File.read!/1)
        |> Enum.filter(&(&1 =~ "gervaz-relation-list"))

      assert js =~ ~s|addEventListener("focusin"|
      assert js =~ ".select()"
      assert js =~ "freeText"
    end

    test "the hook clears a filter whose box was erased, on Enter or as the focus leaves it" do
      [js] =
        [
          Mix.Project.build_path(),
          "phoenix-colocated/mishka_gervaz/MishkaGervaz.UIAdapters.Tailwind/*.js"
        ]
        |> Path.join()
        |> Path.wildcard()
        |> Enum.map(&File.read!/1)
        |> Enum.filter(&(&1 =~ "gervaz-relation-list"))

      assert js =~ "typed && !!this.el.dataset.clear"
      assert js =~ "e.target === box() && !stays && erased()"
      assert js =~ ~s|e.key === "Enter" && erased()|
      assert js =~ "this.js().exec(this.el.dataset.clear)"
    end

    test "the hook puts the picked label back in the box as it closes a list without a pick" do
      [js] =
        [
          Mix.Project.build_path(),
          "phoenix-colocated/mishka_gervaz/MishkaGervaz.UIAdapters.Tailwind/*.js"
        ]
        |> Path.join()
        |> Path.wildcard()
        |> Enum.map(&File.read!/1)
        |> Enum.filter(&(&1 =~ "gervaz-relation-list"))

      assert [_head, closes] = String.split(js, "const closes = () => {", parts: 2)
      assert closes |> String.split("};", parts: 2) |> hd() =~ "restore();"
      assert js =~ "input.value = input.dataset.label"
    end

    # A window listener in the capture phase runs before LiveView's window bindings, so a drawer
    # around the form never hears the Escape that closed the list, wherever the focus is.
    test "the hook stops Escape on the window ahead of LiveView only while its list is open" do
      [js] =
        [
          Mix.Project.build_path(),
          "phoenix-colocated/mishka_gervaz/MishkaGervaz.UIAdapters.Tailwind/*.js"
        ]
        |> Path.join()
        |> Path.wildcard()
        |> Enum.map(&File.read!/1)
        |> Enum.filter(&(&1 =~ "gervaz-relation-list"))

      assert js =~ ~s|window.addEventListener("keydown", this.escape, true)|
      assert js =~ ~s|window.removeEventListener("keydown", this.escape, true)|
      assert js =~ "stopImmediatePropagation"
      assert js =~ "destroyed()"
    end

    test "Escape closes the open list" do
      html = open_select("")
      [list] = html |> LazyHTML.query("div:has(> [role=listbox])") |> Enum.to_list()

      assert LazyHTML.attribute(list, "phx-window-keydown") == ["relation_close_dropdown"]
      assert LazyHTML.attribute(list, "phx-key") == ["Escape"]
      assert LazyHTML.attribute(list, "phx-value-filter") == ["record"]
    end
  end

  describe "the stand-in for a field that is waiting" do
    @template File.read!("lib/mishka_gervaz/form/templates/standard.ex")

    test "wears the field's shape either way" do
      shapes =
        Regex.scan(~r/flex h-11 w-full[a-z0-9\[\]#\- ]*rounded-\[11px\]/, @template)

      assert length(shapes) == 2, "both stand-ins are 44px and rounded-[11px]"
    end

    test "the one waiting on a choice keeps the switched-off colours" do
      assert @template =~ ~s(border-[#ecebe6] bg-[#f6f5f2])
      assert @template =~ ~s(text-[#8a877f])
      assert @template =~ "cursor-not-allowed"
    end

    test "the one waiting on its options is a skeleton on the field's own background" do
      assert @template =~ ~s(data-role="gervaz-field-skeleton")
      assert @template =~ ~s(border-[#f0efea] bg-[#faf9f6])
      assert @template =~ "animate-pulse"
    end

    test "and the skeleton still says what it is doing, for anything not looking at it" do
      assert @template =~ ~s(aria-busy="true")
      assert @template =~ ~s(<span class="sr-only">{@disabled_prompt}</span>)
    end

    test "and none of the old ones" do
      refute @template =~ "bg-gray-100 border-gray-200 text-gray-400"
      refute @template =~ "border-blue-200 text-blue-500"
    end
  end

  # THE FILE IN HAND, while it is still on its way. Rendering it needs a live upload, so the row is
  # asserted at the line that draws it — a `%Phoenix.LiveView.UploadEntry{}` cannot be conjured
  # without a socket that allowed the upload.
  describe "a staged upload" do
    test "is a card in this admin's colours, not the framework default" do
      assert @template =~ ~s(rounded-[12px] border border-[#ecebe6] bg-white p-[10px])
      refute @template =~ "bg-gray-50 rounded-lg border"
    end

    test "its progress bar is the accent, on the neutral track" do
      assert @template =~ ~s(rounded-full bg-[#5b57d6])
      assert @template =~ ~s(rounded-full bg-[#efeee9])
      refute @template =~ "bg-blue-600 h-1.5"
    end

    test "cancelling it is the same square as every other destructive action" do
      assert @template =~ ~s(hover:border-[#f3ddd9] hover:bg-[#fdf4f3] hover:text-[#c0392b])
      refute @template =~ "text-gray-400 hover:text-red-500 hover:bg-red-50"
    end
  end

  describe "the multi-line fields" do
    test "a textarea is the same field as the one above it, minus the fixed height" do
      html = render(:textarea, %{})

      assert html =~ "rounded-[11px]"
      assert html =~ "border-[#ecebe6]"
      assert html =~ "bg-[#faf9f6]"
      refute html =~ "rounded-md"
      refute html =~ "border-gray-300"
    end

    test "the JSON editor is that field in mono" do
      html = render(:json_editor, %{})

      assert html =~ "font-mono"
      assert html =~ "rounded-[11px]"
      refute html =~ "focus:ring-blue-500"
    end

    # INLINE, A TEXTAREA SITS ON THE LINE'S BASELINE, and the line runs past its bottom edge: the
    # ring around a field with an error drew a second line under the box.
    test "are blocks, so the ring of a field with an error fits them" do
      for fun <- [:textarea, :json_editor] do
        assert render(fun, %{}) =~ ~r/class="block /, "#{fun}"
      end
    end
  end

  describe "the reading direction of a value" do
    test "an input whose value is always left to right says so" do
      for type <- ~w(email url tel) do
        assert render(:text_input, %{type: type}) =~ ~s(dir="ltr"), "#{type} follows the page"
      end

      assert render(:password_input, %{}) =~ ~s(dir="ltr")
      assert render(:number_input, %{}) =~ ~s(dir="ltr")
      assert render(:json_editor, %{}) =~ ~s(dir="ltr")
    end

    test "an input for free text follows what is typed" do
      assert render(:text_input, %{type: "text"}) =~ ~s(dir="auto")
      assert render(:textarea, %{}) =~ ~s(dir="auto")
    end

    test "a search input keeps the page's direction for its icon, and lets the text run its own" do
      html = render(:text_input, %{search: true})

      refute html =~ ~s(dir=)
      assert html =~ "[unicode-bidi:plaintext]"
    end

    test "a field can name its own direction" do
      assert render(:text_input, %{dir: "ltr"}) =~ ~s(dir="ltr")
      assert render(:textarea, %{dir: :ltr}) =~ ~s(dir="ltr")
    end

    test "a cell reads left to right when it holds a code or one ASCII token" do
      cell = fn fun, assigns ->
        %{__changed__: nil}
        |> Map.merge(assigns)
        |> then(&apply(Tailwind, fun, [&1]))
        |> rendered_to_string()
      end

      assert cell.(:cell_code, %{value: "f47ac10b..."}) =~ ~s(dir="ltr")
      assert cell.(:cell_text, %{text: "ali@example.com"}) =~ ~s(dir="ltr")
      refute cell.(:cell_text, %{text: "علي حسن"}) =~ "dir="
      refute cell.(:cell_text, %{text: "Ali Hassan"}) =~ "dir="
    end
  end

  describe "a multi-select in a form" do
    defp multi(assigns) do
      %{
        __changed__: nil,
        name: :region_ids,
        filter_name: :region_ids,
        table_id: "entry",
        options: [],
        selected: ["1", "2"],
        selected_options: [{"North", "1"}],
        myself: nil
      }
      |> Map.merge(assigns)
      |> Tailwind.multi_select()
      |> rendered_to_string()
    end

    test "shows what is picked while it is closed, each with a way to remove it" do
      html = multi(%{show_selected: true})

      assert html =~ ~s(data-role="gervaz-multi-selected")
      assert html =~ "North"
      assert html =~ ~s(aria-label="Remove North")

      assert html =~ ~s(aria-label="Remove 2"),
             "a word whose label is not known is shown as itself"

      assert html =~ ~s(phx-value-id="1")
    end

    test "its open list lies right under the input, over the picks, so a new pick does not move it" do
      doc =
        %{show_selected: true, dropdown_open?: true, options: [{"North", "1"}]}
        |> multi()
        |> LazyHTML.from_fragment()

      list = "[data-role=gervaz-relation-list]"
      picks = "[data-role=gervaz-multi-selected]"

      assert doc |> LazyHTML.query("#{list} ~ #{picks}") |> Enum.count() == 1
      assert doc |> LazyHTML.query("#{picks} ~ #{list}") |> Enum.count() == 0
    end

    test "and a table filter, which does not ask, shows none" do
      refute multi(%{}) =~ "gervaz-multi-selected"
    end

    test "its input is a combobox over the listbox it opens, as a search select's is" do
      list = "multi-select-entry-region_ids-list"
      input = "input[name=_search_region_ids]"

      for open? <- [true, false] do
        html =
          %{id: "entry-form_region_ids", dropdown_open?: open?, selected: ["1"]}
          |> Map.put(:options, [{"North", "1"}, {"South", "3"}])
          |> multi()
          |> LazyHTML.from_fragment()

        assert attrs(html, input, "role") == ["combobox"]
        assert attrs(html, input, "aria-autocomplete") == ["list"]
        assert attrs(html, input, "aria-haspopup") == ["listbox"]
        assert attrs(html, input, "aria-controls") == [list]
        assert attrs(html, input, "aria-expanded") == [to_string(open?)]
        assert attrs(html, "##{list}", "role") == if(open?, do: ["listbox"], else: [])
      end
    end

    test "its open list says it takes many, and each option whether it is picked" do
      list = "multi-select-entry-region_ids-list"

      html =
        %{id: "entry-form_region_ids", dropdown_open?: true, selected: ["1"]}
        |> Map.put(:options, [{"North", "1"}, {"South", "3"}])
        |> multi()
        |> LazyHTML.from_fragment()

      assert attrs(html, "##{list}", "aria-multiselectable") == ["true"]
      assert attrs(html, "##{list}", "aria-labelledby") == ["entry-form_region_ids-label"]
      assert attrs(html, "##{list} button", "role") == ["option", "option"]
      assert attrs(html, "[role=option][aria-selected=true]", "phx-value-id") == ["1"]
      assert attrs(html, "[role=option][aria-selected=false]", "phx-value-id") == ["3"]
      assert attrs(html, "[role=option]", "id") == ["#{list}-1", "#{list}-3"]
    end
  end

  describe "a date and time" do
    test "a stored one is written as its input reads it" do
      for stored <- [~U[2024-09-09 22:45:00Z], ~N[2024-09-09 22:45:00]] do
        assert render(:datetime_input, %{value: stored}) =~ ~s(value="2024-09-09T22:45")
      end
    end

    test "one just typed is kept as it was typed" do
      assert render(:datetime_input, %{value: "2024-09-09T22:45"}) =~
               ~s(value="2024-09-09T22:45")
    end
  end

  describe "a form's calendar" do
    defp calendar(fun, value, month) do
      render(fun, %{
        id: "f_at",
        value: value,
        picker: %{month: month},
        field_name: :at,
        target: nil
      })
    end

    defp tag(html, pattern),
      do: Regex.run(~r/<[a-z]+[^>]*#{pattern}[^>]*>/s, html) |> List.first()

    test "closed, it is the value and a button that names it" do
      html = calendar(:datetime_input, ~U[2024-09-09 22:45:00Z], nil)

      assert tag(html, ~s(type="hidden")) =~ ~s(value="2024-09-09T22:45:00")
      assert tag(html, ~s(id="f_at")) =~ ~s(aria-expanded="false")
      assert html =~ "09 Sep 2024, 22:45"
      refute html =~ ~s(id="f_at-month")
    end

    # The hook closes the open calendar on Escape without letting it reach a modal around the form,
    # and when Tab takes the focus out of it.
    test "carries the select hook, which closes it with picker_close" do
      html = calendar(:date_input, "", ~D[2024-09-01])
      root = tag(html, ~s(id="f_at-calendar"))

      assert root =~ ~s(phx-hook="MishkaGervaz.UIAdapters.Tailwind.SearchSelect")
      assert root =~ ~r/data-close="[^"]*picker_close/
      assert tag(html, ~s(role="dialog")) =~ ~s(data-role="gervaz-relation-list")
    end

    test "with no value it asks for one" do
      html = calendar(:date_input, "", nil)

      assert tag(html, ~s(type="hidden")) =~ ~s(value="")
      assert html =~ "Pick a date"
    end

    test "open, it names the month and year shown and draws its days from Monday" do
      html = calendar(:datetime_input, ~N[2024-09-09 22:45:00], ~D[2024-09-01])

      assert tag(html, ~s(id="f_at")) =~ ~s(aria-expanded="true")
      assert html =~ ~r/id="f_at-month"[^>]*>\s*September 2024\s*</
      assert length(Regex.scan(~r/id="f_at-day-2024-09-\d\d"/, html)) == 30

      # 1 September 2024 is a Sunday: six empty cells come before it.
      [days] =
        Regex.run(~r/<div class="mt-1 grid grid-cols-7 gap-0.5">(.*?)<\/div>/s, html,
          capture: :all_but_first
        )

      assert days
             |> String.split("<button", parts: 2)
             |> hd()
             |> then(&Regex.scan(~r/<span><\/span>/, &1))
             |> length() == 6

      assert tag(html, ~s(id="f_at-day-2024-09-09")) =~ ~s(aria-pressed="true")
      assert tag(html, ~s(id="f_at-day-2024-09-10")) =~ ~s(aria-pressed="false")
      assert tag(html, ~s(id="f_at-hour")) =~ ~s(name="_gvz_picker[at][hour]")
      assert html =~ ~r/<option value="22" selected>/
      assert html =~ ~r/<option value="45" selected>/
    end

    test "a date has no time to pick" do
      html = calendar(:date_input, "2024-02-29", ~D[2024-02-01])

      assert html =~ ~r/id="f_at-month"[^>]*>\s*February 2024\s*</
      assert length(Regex.scan(~r/id="f_at-day-2024-02-\d\d"/, html)) == 29
      refute html =~ ~s(id="f_at-hour")
    end

    test "a filter, given no picker, keeps the browser's input" do
      assert render(:datetime_input, %{value: "2024-09-09T22:45"}) =~ ~s(type="datetime-local")
      assert render(:date_input, %{value: "2024-09-09"}) =~ ~s(type="date")
    end
  end

  describe "a group of fields" do
    test "is never wider than its column, whatever its class, however wide what it holds" do
      for class <- [nil, "my-own-group"] do
        assigns =
          %{
            __changed__: nil,
            inner_block: [%{inner_block: fn _, _ -> "x" end, __slot__: :inner_block}]
          }

        assigns = if class, do: Map.put(assigns, :class, class), else: assigns

        html = assigns |> Tailwind.field_group() |> rendered_to_string()

        assert [fieldset] = Regex.run(~r/<fieldset[^>]*>/, html)
        assert fieldset =~ ~r/class="min-w-0/
      end
    end

    defp group_html(assigns) do
      %{
        __changed__: nil,
        inner_block: [%{inner_block: fn _, _ -> "x" end, __slot__: :inner_block}]
      }
      |> Map.merge(assigns)
      |> Tailwind.field_group()
      |> rendered_to_string()
    end

    defp fields_box(html),
      do: html |> then(&Regex.run(~r/<div class="[^"]*space-y-4[^"]*"/, &1)) |> hd()

    test "starts with its fields when it has no label and no description" do
      for empty <- [%{}, %{label: "", description: ""}] do
        refute fields_box(group_html(empty)) =~ "mt-4"
      end
    end

    test "collapsible with no label draws a hidden summary, for a button of its own to open it" do
      headless = group_html(%{collapsible: true, collapsed: true})

      assert [summary] = Regex.run(~r/<summary[^>]*>/, headless)
      assert summary =~ ~r/class="[^"]*\bhidden\b/
      assert summary =~ ~s(data-role="gervaz-group-headless")
      assert headless =~ "<details"
      refute headless =~ ~s(<details open)
      refute fields_box(headless) =~ "mt-4"
    end

    test "collapsible with a label keeps its summary to press" do
      labelled = group_html(%{collapsible: true, collapsed: true, label: "Quiet hours"})

      assert [summary] = Regex.run(~r/<summary[^>]*>/, labelled)
      refute summary =~ "hidden"
      refute summary =~ "gervaz-group-headless"
      assert labelled =~ "Quiet hours"
      assert fields_box(labelled) =~ "mt-4"
    end

    test "keeps a gap under its label or its description" do
      assert fields_box(group_html(%{label: "Basics"})) =~ "mt-4"
      assert fields_box(group_html(%{description: "About the post"})) =~ "mt-4"
      assert group_html(%{description: "About the post"}) =~ "About the post"
    end
  end

  describe "a list that opens under its control" do
    defp relation(fun, assigns) do
      %{
        __changed__: nil,
        name: :site_id,
        filter_name: :site_id,
        table_id: "entry",
        options: [{"North", "1"}],
        value: "",
        selected: [],
        placeholder: "Pick",
        disabled: false,
        myself: nil
      }
      |> Map.merge(assigns)
      |> then(&apply(Tailwind, fun, [&1]))
      |> rendered_to_string()
    end

    test "says on its control whether it is open" do
      for fun <- [:search_select, :multi_select, :load_more_select] do
        assert relation(fun, %{dropdown_open?: true}) =~ ~s(aria-expanded="true"), "#{fun}"
        assert relation(fun, %{dropdown_open?: false}) =~ ~s(aria-expanded="false"), "#{fun}"
      end
    end

    # With the list open nothing waits on the debounce when a press on an option blurs the input, so
    # the list a click acts on is the one on screen. Shut, the input keeps its debounce: there is no
    # list to click yet.
    test "searches at once while its list is open, and debounces while it is shut" do
      for fun <- [:search_select, :multi_select] do
        refute relation(fun, %{dropdown_open?: true}) =~ "phx-debounce", "#{fun}"
        assert relation(fun, %{dropdown_open?: false}) =~ ~s(phx-debounce="300"), "#{fun}"
      end
    end

    # The click-away is on every select, open or shut, so it is there even when a caller draws the
    # select without change tracking and the root is never drawn again; a shut list's close does
    # nothing.
    test "asks to be closed on a click elsewhere, open or shut" do
      for fun <- [:search_select, :multi_select, :load_more_select], open? <- [true, false] do
        html = relation(fun, %{dropdown_open?: open?})

        assert html =~ ~s(phx-click-away="relation_close_dropdown"), "#{fun} #{open?}"
        assert html =~ ~s(phx-hook="MishkaGervaz.UIAdapters.Tailwind.SearchSelect"), "#{fun}"
        assert html =~ "gervaz-relation-list" == open?, "#{fun} #{open?}"
      end
    end

    # LiveView holds a `phx-focus` for the input's `phx-debounce`, so a click from one open list to
    # another select found that one still shut; the hook opens it on focus at once.
    test "opens on focus through the hook, not a debounced phx-focus" do
      for fun <- [:search_select, :multi_select] do
        html = relation(fun, %{dropdown_open?: false})

        refute html =~ "phx-focus", "#{fun}"
        assert html =~ ~s(phx-hook="MishkaGervaz.UIAdapters.Tailwind.SearchSelect"), "#{fun}"
        assert html =~ ~r/data-open="[^"]*relation_focus/, "#{fun}"
      end
    end

    test "keeps its open list as wide as its input, so it never covers the filter beside it" do
      for fun <- [:search_select, :multi_select, :load_more_select] do
        html = relation(fun, %{dropdown_open?: true})

        assert html =~ "max-h-80 w-full overflow-x-hidden", "#{fun}"
        refute html =~ "w-max", "#{fun}"
      end
    end

    # In a window's form the open list took its place in the body's flow and pushed every field
    # under it down. It floats inside a panel's body too, at the level of the body's sticky Cancel
    # and Save, which come after it and so stay over it.
    test "floats over the fields below it inside a panel's body, under the panel's buttons" do
      for fun <- [:search_select, :multi_select, :load_more_select] do
        [list] =
          relation(fun, %{dropdown_open?: true})
          |> LazyHTML.from_fragment()
          |> LazyHTML.query("[data-role=gervaz-relation-list]")
          |> Enum.to_list()

        classes = list |> LazyHTML.attribute("class") |> hd() |> String.split()

        assert "absolute" in classes, "#{fun} takes room in the flow"
        refute Enum.any?(classes, &String.ends_with?(&1, ":static")), "#{fun} is static somewhere"
        assert "in-data-[role=gervaz-panel-body]:z-[1]" in classes, "#{fun}"
        assert "in-data-[role=gervaz-panel-body]:max-h-60" in classes, "#{fun}"
      end
    end

    # The body scrolls the list into view as it opens and the new chips once it is closed, above the
    # panel's sticky buttons, so neither sits under them until the body is scrolled by hand. While
    # the list is open a pick scrolls nothing, so the next press lands on the row it aims at.
    test "the hook scrolls an opened list and a new chip into view inside a panel's body" do
      [js] =
        [
          Mix.Project.build_path(),
          "phoenix-colocated/mishka_gervaz/MishkaGervaz.UIAdapters.Tailwind/*.js"
        ]
        |> Path.join()
        |> Path.wildcard()
        |> Enum.map(&File.read!/1)
        |> Enum.filter(&(&1 =~ "gervaz-relation-list"))

      assert js =~ ~s|closest("[data-role=gervaz-panel-body]")|
      assert js =~ ~s|querySelector("[data-role=gervaz-multi-selected]")|
      assert js =~ ~s|list.scrollIntoView({ block: "nearest" })|
      assert js =~ ~s|chips.scrollIntoView({ block: "nearest" })|
      assert js =~ "if (!open()) this.picked = count"
      assert js =~ "!open() && count > this.picked"
    end

    test "wraps a long name in its open list instead of scrolling it sideways" do
      long = String.duplicate("Averyveryverylongregionname", 4)

      for fun <- [:search_select, :multi_select, :load_more_select] do
        html = relation(fun, %{dropdown_open?: true, options: [{long, "1"}]})

        assert html =~ "overflow-x-hidden overflow-y-auto", "#{fun}"
        refute html =~ ~r/\boverflow-auto\b/, "#{fun}"
        assert html =~ ~r/class="[^"]*break-words[^"]*"[^>]*>\s*(<[^>]*>\s*)*#{long}/, "#{fun}"
      end
    end

    test "an empty open list reads the caller's empty_text, or No records found" do
      for fun <- [:search_select, :multi_select, :load_more_select] do
        empty = %{dropdown_open?: true, options: []}

        assert relation(fun, empty) =~ "No records found", "#{fun}"
        assert relation(fun, Map.put(empty, :empty_text, nil)) =~ "No records found", "#{fun}"

        html = relation(fun, Map.put(empty, :empty_text, "No sites yet"))
        assert html =~ "No sites yet", "#{fun}"
        refute html =~ "No records found", "#{fun}"
      end
    end

    test "a search that matches nothing reads no_match_text, and an empty list empty_text" do
      texts = %{empty_text: "Every user has a role", no_match_text: "No user matches"}

      for fun <- [:search_select, :multi_select, :load_more_select] do
        empty = Map.merge(%{dropdown_open?: true, options: []}, texts)

        searched = relation(fun, Map.put(empty, :search_term, "zzz"))
        assert searched =~ "No user matches", "#{fun}"
        refute searched =~ "Every user has a role", "#{fun}"

        for term <- [nil, ""] do
          html = relation(fun, Map.put(empty, :search_term, term))
          assert html =~ "Every user has a role", "#{fun}"
          refute html =~ "No user matches", "#{fun}"
        end
      end
    end

    test "a search that matches nothing reads empty_text, or No records found, with no no_match_text" do
      for fun <- [:search_select, :multi_select, :load_more_select],
          no_match <- [nil, ""] do
        searched = %{
          dropdown_open?: true,
          options: [],
          search_term: "zzz",
          no_match_text: no_match
        }

        assert relation(fun, Map.put(searched, :empty_text, "No sites yet")) =~ "No sites yet",
               "#{fun}"

        assert relation(fun, searched) =~ "No records found", "#{fun}"
      end
    end

    test "a search that finds options lists them, not no_match_text" do
      html =
        relation(:search_select, %{
          dropdown_open?: true,
          options: [{"Alice", "1"}],
          search_term: "ali",
          no_match_text: "No user matches"
        })

      assert html =~ "Alice"
      refute html =~ "No user matches"
    end

    test "a switched-off search select is never open" do
      assert relation(:search_select, %{dropdown_open?: true, disabled: true}) =~
               ~s(aria-expanded="false")
    end

    test "a combobox opens and closes its list with the attribute" do
      html =
        relation(:combobox, %{field_name: :lang, target: nil, phx_debounce: 300, value: "en"})

      assert html =~ ~s(aria-controls="combobox-dropdown-entry-lang")
      assert html =~ ~s(phx-hook="MishkaGervaz.UIAdapters.Tailwind.SearchSelect")
      assert html =~ ~r/data-close="[^"]*combobox-dropdown-entry-lang/
      assert html =~ ~r/id="combobox-dropdown-entry-lang"\s+data-role="gervaz-relation-list"/
      assert html =~ ~s(aria-expanded="false")

      assert html =~ "[&quot;aria-expanded&quot;,&quot;true&quot;]"
      assert html =~ "[&quot;aria-expanded&quot;,&quot;false&quot;]"
    end

    # A combobox looked like a plain text field: nothing said a list of picks sat under it.
    test "a combobox draws the select's chevron after its input, with room kept for it" do
      html =
        relation(:combobox, %{
          id: "f-lang",
          field_name: :lang,
          target: nil,
          phx_debounce: 300,
          value: "en",
          options: [{"English", "en"}, {"French", "fr"}]
        })

      doc = LazyHTML.from_fragment(html)
      box = LazyHTML.query(doc, "#combobox-dropdown-entry-lang-box")

      assert box |> LazyHTML.query("input + svg[aria-hidden=true]") |> Enum.count() == 1
      assert box |> LazyHTML.query("svg path[d='m6 9 6 6 6-6']") |> Enum.count() == 1
      assert [class] = attrs(doc, "input[type=text]", "class")
      assert class =~ "pe-[32px]!"
    end

    test "a combobox is a combobox over a listbox, as a search select is" do
      html =
        relation(:combobox, %{
          id: "f-lang",
          field_name: :lang,
          target: nil,
          phx_debounce: 300,
          value: "fr",
          options: [{"English", "en"}, {"French", "fr"}]
        })
        |> LazyHTML.from_fragment()

      input = "input[type=text]"
      assert attrs(html, input, "role") == ["combobox"]
      assert attrs(html, input, "aria-haspopup") == ["listbox"]
      assert attrs(html, input, "aria-expanded") == ["false"]
      assert attrs(html, input, "aria-controls") == ["combobox-dropdown-entry-lang"]
      assert attrs(html, input, "data-free-text") == [""]

      assert attrs(html, "#combobox-dropdown-entry-lang", "role") == ["listbox"]
      assert attrs(html, "#combobox-dropdown-entry-lang", "aria-labelledby") == ["f-lang-label"]

      assert attrs(html, "[role=option]", "id") ==
               ["combobox-dropdown-entry-lang-0", "combobox-dropdown-entry-lang-1"]

      assert attrs(html, "[role=option]", "aria-selected") == ["false", "true"]
    end
  end

  describe "a string list in a form" do
    defp list(items, disabled \\ false),
      do: render(:string_list_input, %{items: items, field_name: "origins", disabled: disabled})

    test "its add button stands in the 44px box, centred on an input beside it" do
      assert list([]) =~
               ~r/<div data-role="gervaz-list-add" class="flex h-11 items-center">\s*<button[^>]*phx-click="add_list_item"/
    end

    test "its add button reads its label once, with no icon adding a second plus" do
      html =
        render(:string_list_input, %{
          items: [],
          field_name: "images",
          add_label: "+ Add an image"
        })

      [button] =
        html
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("[data-role=gervaz-list-add] button")
        |> Enum.to_list()

      assert button |> LazyHTML.text() |> String.trim() == "+ Add an image"
      assert button |> LazyHTML.query(".hero-plus") |> Enum.empty?()
    end

    test "under the items it holds, and nowhere when the list is switched off" do
      assert list(["https://a.test"]) =~ ~s(data-role="gervaz-list-add")
      refute list(["https://a.test"], true) =~ ~s(data-role="gervaz-list-add")
    end

    # Add leaves the choice to the server, which holds the typed row's change by then: the press
    # always asks for a row, and a raised focus mark puts the cursor in the empty last row.
    test "Add always asks the server, even with the last row empty" do
      html =
        render(:string_list_input, %{items: ["/a.png", ""], field_name: "images", table_id: "p"})

      assert html
             |> LazyHTML.from_fragment()
             |> LazyHTML.query("[data-role=gervaz-list-add] button")
             |> LazyHTML.attribute("phx-click") == ["add_list_item"]

      refute html =~ "-focus-"
    end

    test "a focus mark puts the cursor in the last row, under a new id for each count" do
      html =
        render(:string_list_input, %{
          items: ["/a.png", ""],
          field_name: "images",
          table_id: "p",
          focus_mark: 2
        })

      [mounted] =
        html
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("#string-list-p-images-focus-2[hidden]")
        |> LazyHTML.attribute("phx-mounted")

      assert [["focus", %{"to" => "#string-list-p-images-1 input"}]] = Jason.decode!(mounted)
    end

    test "is off at the field's most items, and says how many it takes" do
      full =
        render(:string_list_input, %{
          items: ["/a.png", "/b.png"],
          field_name: "images",
          max_items: 2
        })

      room = render(:string_list_input, %{items: ["/a.png"], field_name: "images", max_items: 2})

      off? = fn html ->
        html
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("[data-role=gervaz-list-add] button[disabled]")
        |> Enum.count() == 1
      end

      assert off?.(full)
      assert full =~ "Up to 2"
      refute off?.(room)
      refute room =~ "Up to 2"
    end
  end

  # A key list row keeps what the record holds, so a price row opened for edit hands its amount to
  # the input as a `Decimal`, which HTML cannot draw.
  describe "a value that is a number" do
    test "a Decimal is drawn as its plain digits in every input that takes a value" do
      for fun <- [:text_input, :password_input, :number_input, :range_input, :textarea] do
        html = render(fun, %{value: Decimal.new("12.50")})

        assert html =~ "12.50", "#{fun} does not draw the Decimal"
      end
    end

    test "a Decimal is never drawn in exponent form" do
      assert render(:number_input, %{value: Decimal.new("1E+3")}) =~ ~s(value="1000")
      assert render(:number_input, %{value: Decimal.new("0.0000001")}) =~ ~s(value="0.0000001")
    end

    test "an integer and a float are drawn as their text" do
      assert render(:number_input, %{value: 7}) =~ ~s(value="7")
      assert render(:number_input, %{value: 2.5}) =~ ~s(value="2.5")
    end
  end

  describe "combobox/1" do
    @steps for key <- ~w(approval caught condition notify send_email tool_call),
               do: {"Step type: " <> key, key}

    defp shown(html),
      do:
        html
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("[role=option]")
        |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))

    test "a typed value narrows the list to the options that hold it, case aside" do
      html = render(:combobox, %{value: "NOTI", options: @steps, placeholder: nil})
      assert shown(html) == ["Step type: notify"]
      refute html =~ ~s(data-role="gervaz-combobox-none")
    end

    test "an empty value or a picked one shows every option" do
      assert length(shown(render(:combobox, %{value: "", options: @steps, placeholder: nil}))) ==
               6

      assert length(
               shown(render(:combobox, %{value: "caught", options: @steps, placeholder: nil}))
             ) == 6
    end

    test "a value no option holds is kept, and the list says so" do
      html = render(:combobox, %{value: "blog:*:destroy", options: @steps, placeholder: nil})
      assert shown(html) == []
      assert html =~ "what you typed is kept"
    end

    test "past its limit the list says how many more there are" do
      html = render(:combobox, %{value: "", options: @steps, limit: 4, placeholder: nil})
      assert length(shown(html)) == 4
      assert html =~ "2 more: type to narrow the list"
    end
  end
end
