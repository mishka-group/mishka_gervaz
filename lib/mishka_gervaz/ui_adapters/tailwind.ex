defmodule MishkaGervaz.UIAdapters.Tailwind do
  @moduledoc """
  Default Tailwind CSS UI adapter.

  Provides plain Tailwind-styled components for tables and forms.
  This is the default adapter used when no other is specified.

  ## Working buttons

  A button that sends the server an event cannot be pressed twice and shows it is working until
  the reply arrives, through LiveView's own `phx-click-loading` and `phx-submit-loading` classes
  and no hook:

    * `working_class/0` takes the pointer away while its click is pending; LiveView itself
      disables a form's buttons while the form submits.
    * `working/1` stacks a spinner and a working word, such as "Saving…" or "Working…", over what
      the button says, in the same place, so the button keeps its width and its icon. It shows
      after 150 ms, and goes with the reply.
    * The form's submit reads its button's `loading_label`, Next its step's `ui` `loading_label`, a
      row or bulk action its `ui` `loading_label`, and each has a translated default. An icon-only
      row action shows the spinner alone in place of its icon.
    * The buttons a page puts in a drawer's, a sheet's or a window's `:actions` or `:footer` dim
      and take no pointer the same way (`working_inside_class/0`), and a form's dropzone takes no
      file while the form saves.

  `phx-disable-with` is not used: LiveView puts back the button's words alone when the reply
  leaves the button as it was, and an icon drawn in it would be lost.

  These classes match LiveView's classes on the button itself, so they need nothing in the host's
  stylesheet. A row action's square, a link included, and `MishkaGervaz.UIAdapters.MediaGallery`'s
  card buttons also dim through the `phx-click-loading:` variant, which the host's stylesheet
  declares, as a new Phoenix app's does:

      @custom-variant phx-click-loading (.phx-click-loading&, .phx-click-loading &);
  """

  @behaviour MishkaGervaz.Behaviours.UIAdapter
  use Phoenix.Component
  use MishkaGervaz.Messages

  alias Phoenix.LiveView.JS
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Form.Types.Field.DateTime, as: DateTimeField

  import MishkaGervaz.Helpers,
    only: [
      dynamic_component: 1,
      normalize_options: 1,
      normalize_selected_values: 1,
      resolve_bulk_confirm: 2,
      resolve_label: 1,
      resolve_ui_label: 1,
      search_text: 1,
      translate_text: 1,
      translate_text: 2
    ]

  @disabled_class "cursor-not-allowed bg-[#f6f5f2] text-[#8a877f]"

  @doc """
  The classes every field of this adapter wears when it is disabled or readonly.

  Call it from an adapter that overrides one input, to switch it off the way its neighbours are.
  """
  @spec disabled_class() :: String.t()
  def disabled_class, do: @disabled_class

  @working_class "[&.phx-click-loading]:pointer-events-none [&.phx-click-loading]:cursor-wait [&.phx-submit-loading]:cursor-wait"

  @working_shown "[:is(.phx-click-loading,.phx-submit-loading)>*>&]:delay-150"

  @working_inside_class "[&_button.phx-click-loading]:pointer-events-none [&_button.phx-click-loading]:cursor-wait [&_button.phx-click-loading]:opacity-70 [&_button.phx-submit-loading]:cursor-wait [&_button.phx-submit-loading]:opacity-70"

  @doc """
  The classes a button wears so it cannot be pressed again while LiveView waits on its event: no
  pointer and a wait cursor while it carries `phx-click-loading`, a wait cursor while it carries
  `phx-submit-loading` (LiveView disables a form's buttons while it submits).

  Wear it with `working/1` inside the button, which draws the spinner and the working word.
  """
  @spec working_class() :: String.t()
  def working_class, do: @working_class

  @doc """
  The classes that give every `<button>` inside an element a dimmed, unpressable look while its
  event runs, for an area that holds buttons a page draws, such as a drawer's actions.
  """
  @spec working_inside_class() :: String.t()
  def working_inside_class, do: @working_inside_class

  @doc """
  The content of a button that works: what it says, and stacked in the same place a spinner with
  its working word, shown while the button carries `phx-click-loading` or `phx-submit-loading`.

  The two layers share one grid cell, so the button keeps its width; the working layer shows only
  after 150 ms, so a quick reply never flashes it, and goes at once with the reply. The working
  word is `aria-hidden`: a screen reader is told by the button's own state. Put it as the button's
  only child and give the button `working_class/0`:

      <button type="submit" class={["inline-flex items-center gap-2", Tailwind.working_class()]}>
        <Tailwind.working label={dgettext("mishka_gervaz", "Saving…")}>
          <.icon name="hero-check" /> Save
        </Tailwind.working>
      </button>

  ## Assigns
    * `:label` - the working word, such as "Saving…"; without it the spinner shows alone
    * `:label_class` - the working word's classes; `button/1` gives it `lbl`, so it is shown and
      hidden where the button's label is
    * `:inner_block` - what the button says while it does not work
  """
  attr :label, :string, default: nil
  attr :label_class, :string, default: "whitespace-nowrap"
  slot :inner_block, required: true

  @spec working(map()) :: Phoenix.LiveView.Rendered.t()
  def working(assigns) do
    assigns = assign(assigns, :shown, @working_shown)

    ~H"""
    <span data-role="gervaz-working" class="inline-grid gap-[inherit] *:[grid-area:1/1]">
      <span
        data-role="gervaz-working-idle"
        class={[
          "inline-flex items-center justify-center gap-[inherit] transition-[visibility] duration-0",
          "[:is(.phx-click-loading,.phx-submit-loading)>*>&]:invisible",
          @shown
        ]}
      >
        {render_slot(@inner_block)}
      </span>
      <span
        data-role="gervaz-working-busy"
        aria-hidden="true"
        class={[
          "invisible inline-flex items-center justify-center gap-1.5 transition-[visibility] duration-0",
          "[:is(.phx-click-loading,.phx-submit-loading)>*>&]:visible",
          @shown
        ]}
      >
        <span class="size-3.5 shrink-0 animate-spin rounded-full border-2 border-current border-t-transparent" />
        <span :if={@label not in [nil, ""]} class={@label_class}>{@label}</span>
      </span>
    </span>
    """
  end

  @impl true
  def text_input(assigns) do
    placeholder =
      assigns[:placeholder] ||
        if assigns[:placeholder_label],
          do: dgettext("mishka_gervaz", "Search %{label}...", label: assigns[:placeholder_label])

    search? = assigns[:search] == true

    assigns =
      assigns
      |> assign(:search, search?)
      |> assign_new(:class, fn -> input_class(search?) end)
      |> assign_new(:phx_debounce, fn ->
        case Map.fetch(assigns, :"phx-debounce") do
          {:ok, value} -> value
          :error -> 300
        end
      end)
      |> assign_new(:id, fn -> nil end)
      |> assign_new(:aria_label, fn -> nil end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:search, fn -> false end)
      |> assign_new(:disabled, fn -> false end)
      |> with_error_state()
      |> assign_new(:readonly, fn -> false end)
      |> assign_new(:autocomplete, fn -> nil end)
      |> assign_new(:maxlength, fn -> nil end)
      |> assign_new(:required, fn -> false end)
      |> assign_new(:prefix, fn -> nil end)
      |> assign_new(:suffix, fn -> nil end)
      |> assign(:placeholder, placeholder)
      |> assign(:dir, input_dir(assigns, "auto"))

    ~H"""
    <.with_units id={@id} prefix={@prefix} suffix={@suffix}>
      <div class="relative">
        <svg
          :if={@search}
          class="pointer-events-none absolute start-[13px] top-1/2 size-[15px] -translate-y-1/2 text-[#a8a5a0]"
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          stroke-width="1.9"
          stroke-linecap="round"
          aria-hidden="true"
        >
          <circle cx="11" cy="11" r="7" />
          <path d="m20 20-3.2-3.2" />
        </svg>
        <input
          type="text"
          id={@id}
          name={@name}
          value={shown_value(@value)}
          placeholder={@placeholder}
          disabled={@disabled}
          readonly={@readonly}
          autocomplete={@autocomplete}
          maxlength={@maxlength}
          required={@required}
          aria-label={@aria_label}
          aria-invalid={@aria_invalid && "true"}
          aria-describedby={described_by(@id, @prefix, @suffix, @aria_describedby)}
          dir={icon_dir(@search, @dir)}
          class={[
            @class,
            "placeholder:text-[#a8a5a0]",
            @search && "ps-[38px]! [unicode-bidi:plaintext]",
            units_class(@prefix, @suffix),
            (@disabled || @readonly) && disabled_class()
          ]}
          phx-debounce={@phx_debounce}
        />
      </div>
    </.with_units>
    """
  end

  @impl true
  def password_input(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> input_class(assigns[:search] == true) end)
      |> assign_new(:phx_debounce, fn ->
        case Map.fetch(assigns, :"phx-debounce") do
          {:ok, value} -> value
          :error -> 300
        end
      end)
      |> assign_new(:disabled, fn -> false end)
      |> with_error_state()
      |> assign_new(:readonly, fn -> false end)
      |> assign_new(:placeholder, fn -> nil end)
      |> assign_new(:autocomplete, fn -> "new-password" end)
      |> assign_new(:maxlength, fn -> nil end)
      |> assign_new(:required, fn -> false end)
      |> assign_new(:id, fn -> nil end)
      |> assign_new(:prefix, fn -> nil end)
      |> assign_new(:suffix, fn -> nil end)
      |> assign(:dir, input_dir(assigns, "ltr"))

    ~H"""
    <.with_units id={@id} prefix={@prefix} suffix={@suffix}>
      <input
        type="password"
        id={@id}
        name={@name}
        value={shown_value(@value)}
        placeholder={@placeholder}
        disabled={@disabled}
        readonly={@readonly}
        autocomplete={@autocomplete}
        maxlength={@maxlength}
        required={@required}
        aria-invalid={@aria_invalid && "true"}
        aria-describedby={described_by(@id, @prefix, @suffix, @aria_describedby)}
        dir={@dir}
        class={[
          @class,
          units_class(@prefix, @suffix),
          (@disabled || @readonly) && disabled_class()
        ]}
        phx-debounce={@phx_debounce}
      />
    </.with_units>
    """
  end

  attr :id, :string, default: nil
  attr :prefix, :string, default: nil
  attr :suffix, :string, default: nil
  slot :inner_block, required: true

  # An input with a unit at its start, its end, or both: one box, whose border, corners and focus
  # ring are the group's, the input inside it drawn without its own, and each unit an addon split
  # from the value by a line. The input, or the box an input draws around it (a number's icon),
  # fills the group's height, so its value stands level with the units. A field in error turns
  # the group's border red (`field_wrapper/1`). Without either unit, the input alone.
  defp with_units(%{prefix: nil, suffix: nil} = assigns) do
    ~H"""
    {render_slot(@inner_block)}
    """
  end

  defp with_units(assigns) do
    ~H"""
    <div
      data-role="gervaz-input-units"
      class="flex h-11 items-stretch overflow-hidden rounded-[11px] border border-[#ecebe6] bg-[#faf9f6] transition-shadow focus-within:border-[#c3c1f0] focus-within:bg-white focus-within:shadow-[0_0_0_3px_rgba(91,87,214,0.1)]"
    >
      <span
        :if={@prefix}
        id={@id && @id <> "-prefix"}
        data-role="gervaz-input-prefix"
        class={[unit_class(), "border-e"]}
      >
        {@prefix}
      </span>
      <div data-role="gervaz-input-value" class="min-w-0 flex-1 *:h-full">
        {render_slot(@inner_block)}
      </div>
      <span
        :if={@suffix}
        id={@id && @id <> "-suffix"}
        data-role="gervaz-input-suffix"
        class={[unit_class(), "border-s"]}
      >
        {@suffix}
      </span>
    </div>
    """
  end

  defp unit_class,
    do:
      "flex flex-none items-center whitespace-nowrap border-[#ecebe6] bg-[#f6f5f2] px-3 text-[12.5px] font-semibold text-[#8a877f]"

  defp units_class(nil, nil), do: nil

  defp units_class(prefix, suffix),
    do: [
      "h-full! rounded-none! border-0! bg-transparent! shadow-none! focus:shadow-none!",
      prefix && "rounded-s-none",
      suffix && "rounded-e-none"
    ]

  # What `aria-describedby` of an input with units reads: its units, then its error.
  defp described_by(id, prefix, suffix, error_id) do
    units = if id, do: [prefix && id <> "-prefix", suffix && id <> "-suffix"], else: []

    case Enum.filter(units ++ [error_id], & &1) do
      [] -> nil
      ids -> Enum.join(ids, " ")
    end
  end

  # What says to a screen reader that a control is in error: `:aria_invalid`, and
  # `:aria_describedby`, the id of the error's box (`field_wrapper/1`'s `:error_id`).
  defp with_error_state(assigns) do
    assigns
    |> assign_new(:aria_invalid, fn -> nil end)
    |> assign_new(:aria_describedby, fn -> nil end)
  end

  @doc false
  def input_class(search?) do
    base =
      if search?,
        do: "h-[42px] bg-white px-[13px] text-[12.5px] text-[#3a382f]",
        else: "h-11 bg-[#faf9f6] px-[14px] text-[13px] text-[#1b1a18]"

    "w-full rounded-[11px] border border-[#ecebe6] font-medium outline-none transition-shadow " <>
      "focus:border-[#c3c1f0] focus:bg-white focus:shadow-[0_0_0_3px_rgba(91,87,214,0.1)] " <>
      base
  end

  @ltr_input_types ~w(email url tel number password)
  @input_dirs ~w(ltr rtl auto)

  defp input_dir(assigns, fallback) do
    dir = assigns[:dir] && to_string(assigns[:dir])

    cond do
      dir in @input_dirs -> dir
      to_string(assigns[:type]) in @ltr_input_types -> "ltr"
      true -> fallback
    end
  end

  # The text an input draws for its value. A `Decimal`, such as an amount read back off a saved
  # record, is its plain digits, never the exponent form, since HTML has no way to draw the struct;
  # an integer or a float is its text, and any other value is drawn as it is.
  defp shown_value(%Decimal{} = value), do: Decimal.to_string(value, :normal)
  defp shown_value(value) when is_number(value), do: to_string(value)
  defp shown_value(value), do: value

  # The `dir` an input gets: none when it has an icon at its start, so it keeps the page's direction
  # and its start padding stays on the icon's side. `[unicode-bidi:plaintext]` lets what is typed
  # run in its own direction instead.
  defp icon_dir(icon, _dir) when icon not in [nil, false], do: nil
  defp icon_dir(_icon, dir), do: dir

  defp token_dir(text) when is_binary(text) and text != "" do
    if ascii_token?(text), do: "ltr"
  end

  defp token_dir(_text), do: nil

  defp ascii_token?(<<char, rest::binary>>) when char in 0x21..0x7E, do: ascii_token?(rest)
  defp ascii_token?(""), do: true
  defp ascii_token?(_text), do: false

  @doc """
  The same field as `input_class/1`, for a control that grows down the page instead of holding one
  line. Everything but the height is shared; `rows` decides the height, so `extra` carries it. It
  is a block, so the ring a field with an error is wrapped in fits it.
  """
  @spec multiline_class(String.t()) :: String.t()
  def multiline_class(extra) do
    "block w-full rounded-[11px] border border-[#ecebe6] bg-[#faf9f6] px-[14px] py-[11px] text-[13px] " <>
      extra <>
      "font-medium leading-[1.55] text-[#1b1a18] outline-none transition-shadow " <>
      "placeholder:text-[#a8a5a0] focus:border-[#c3c1f0] focus:bg-white " <>
      "focus:shadow-[0_0_0_3px_rgba(91,87,214,0.1)]"
  end

  @impl true
  def select(assigns) do
    normalized = normalize_grouped_options(assigns[:options] || [])

    assigns =
      assigns
      |> assign(:options, normalized)
      |> assign_new(:class, fn -> input_class(assigns[:search] == true) end)
      |> assign_new(:prompt, fn -> select_prompt(assigns[:variant]) end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:disabled, fn -> false end)
      |> with_error_state()
      |> assign_new(:required, fn -> false end)
      |> assign_new(:id, fn -> nil end)

    ~H"""
    <div class="relative">
      <.render_icon
        :if={@icon}
        name={@icon}
        class="absolute start-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#a8a5a0] pointer-events-none"
      />
      <select
        id={@id}
        name={@name}
        disabled={@disabled}
        aria-invalid={@aria_invalid && "true"}
        aria-describedby={@aria_describedby}
        required={@required}
        class={[
          @class,
          "cursor-pointer appearance-none pe-[32px]!",
          @icon && "ps-9",
          @disabled && disabled_class()
        ]}
      >
        <option :if={@prompt} value="">{@prompt}</option>
        <%= for entry <- @options do %>
          <%= case entry do %>
            <% {:group, group_label, opts} -> %>
              <optgroup label={group_label}>
                <option
                  :for={{label, value} <- opts}
                  value={value}
                  selected={to_string(@value) == to_string(value)}
                >
                  {label}
                </option>
              </optgroup>
            <% {:option, label, value} -> %>
              <option value={value} selected={to_string(@value) == to_string(value)}>{label}</option>
          <% end %>
        <% end %>
      </select>
      <.select_chevron />
    </div>
    """
  end

  # The line an open list reads when it holds no option: the caller's `:no_match_text` while
  # `:search_term` holds text, else its `:empty_text`, else "No records found".
  defp empty_text(%{search_term: term, no_match_text: text})
       when is_binary(term) and term != "" and is_binary(text) and text != "",
       do: text

  defp empty_text(%{empty_text: text}) when is_binary(text) and text != "", do: text
  defp empty_text(_assigns), do: dgettext("mishka_gervaz", "No records found")

  # The empty choice a select draws when the caller passes no `:prompt`: "All" for a filter, where
  # it means no filter, and none for any other select.
  defp select_prompt(:filter), do: dgettext("mishka_gervaz", "All")
  defp select_prompt(_variant), do: nil

  attr :class, :string, default: "end-[11px] size-[13px]"

  defp select_chevron(assigns) do
    ~H"""
    <svg
      class={["pointer-events-none absolute top-1/2 -translate-y-1/2 text-[#a8a5a0]", @class]}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      stroke-width="2.2"
      stroke-linecap="round"
      stroke-linejoin="round"
      aria-hidden="true"
    >
      <path d="m6 9 6 6 6-6" />
    </svg>
    """
  end

  attr :label, :string, required: true
  attr :picked_label, :string, required: true
  attr :value, :string, required: true
  attr :current_value, :string, required: true
  attr :filter_name, :any, required: true
  attr :myself, :any, default: nil
  attr :listbox, :string, required: true

  # One choice in the open list. It is a `<button>`, so Enter and Space pick it, and `role="option"`
  # with `aria-selected` tells a screen reader it is one of a list and whether it is the picked one.
  defp search_select_option(assigns) do
    ~H"""
    <button
      type="button"
      id={"#{@listbox}-#{@value}"}
      role="option"
      aria-selected={to_string(@current_value == to_string(@value))}
      class={[
        "w-full break-words px-3 py-2 text-start text-[12.5px] font-medium text-[#3a382f] hover:bg-[#f7f6f3] data-[active]:bg-[#f7f6f3]",
        @current_value == @value && "bg-[#f2f1fc] text-[#4f4bcc]"
      ]}
      phx-click="relation_select"
      phx-target={@myself}
      phx-value-filter={@filter_name}
      phx-value-id={@value}
      phx-value-label={@picked_label}
    >
      {@label}
    </button>
    """
  end

  # Every option of a grouped list as it reads once picked: a grouped one as `"Group · Label"`.
  defp option_choices(options) do
    Enum.flat_map(options, fn
      {:group, group_label, opts} ->
        for {label, value} <- opts, do: {"#{group_label} · #{label}", value}

      {:option, label, value} ->
        [{label, value}]
    end)
  end

  # The picked option leads the list while nothing is searched, and during a search only when the
  # search found it or its label holds the text, so a search that matches nothing reads as empty.
  defp picked_shown?(_label, _value, _options, term) when term in [nil, ""], do: true

  defp picked_shown?(label, value, options, term) do
    Enum.any?(option_choices(options), fn {_, v} -> v == value end) or
      label_holds?(label, search_text(term))
  end

  defp picked_option(_choices, ""), do: nil
  defp picked_option(choices, value), do: Enum.find(choices, fn {_, v} -> v == value end)

  # The list without `value`, and without a group it leaves empty.
  defp without_option(options, value) do
    Enum.flat_map(options, fn
      {:group, group_label, opts} ->
        case Enum.reject(opts, fn {_, v} -> v == value end) do
          [] -> []
          rest -> [{:group, group_label, rest}]
        end

      {:option, _label, ^value} ->
        []

      option ->
        [option]
    end)
  end

  # `{group_label, [opts]}` → optgroup; anything else → a flat option.
  defp normalize_grouped_options(options) when is_list(options) do
    Enum.map(options, fn
      {group_label, opts} when is_list(opts) ->
        {:group, to_string(group_label), normalize_options(opts)}

      other ->
        [{label, value}] = normalize_options([other])
        {:option, label, value}
    end)
  end

  defp normalize_grouped_options(_), do: []

  @doc """
  Single-select dropdown with search support for relation filters.

  `multi_select` adapted for single selection. Whatever is currently selected is merged in from
  `:selected_options` and sorted to the top of the list, so a value restored from the URL is shown
  even when it is not on the loaded page of options. A value neither of them names, such
  as a model that is off the list now or one the person typed whole, is shown as it is; an id (a UUID)
  is not, for it says nothing to a person, and leaves the box empty.

  Options may be grouped as `select/1`'s are, `{group_label, [options]}`: each group is drawn under
  its label, and a grouped option reads `"Group · Label"` once picked.

  The input carries `aria-expanded`, `"true"` while the list is open.

  `:drawn`, a count a form raises each time the list closes, keys the box around the input
  (`…-box-<drawn>`), so the browser draws it anew: text typed and not picked is dropped and the box
  shows the picked option's label, or nothing. Only a picked option is ever the field's value.

  The input is a combobox over a listbox: it names the list it controls, and the list is named by
  the field's label, the `<id>-label` a form's field wrapper writes. Each option says whether it is
  the picked one, and a group is named by its heading. Tab reaches the options, Enter or Space picks
  one and Escape closes the open list.

  In the input, ArrowDown and ArrowUp move a highlight through the open list (and open a shut one),
  the input naming the highlighted option in `aria-activedescendant`. The first press goes on from
  the picked option, which leads the list, to the next one. Enter picks the highlighted
  option, or with none the first one not already picked, and never submits the form the box sits
  in; with the list shut, gone or drawn hidden as `combobox/1`'s is, Enter submits as usual. An
  input marked `data-free-text` takes typed text as its value, so there Enter picks only a
  highlighted option. This runs in the colocated hook `.SearchSelect`,
  since `Phoenix.LiveView.JS` can neither stop Enter's submit nor move a highlight relative to the
  current one; the host registers it from `phoenix-colocated/mishka_gervaz` (see the README).
  The hook also closes the open list on Escape and keeps that Escape from the page, wherever the
  focus is, so a drawer or modal around the form stays open: while its list is open it listens for
  keydown on the window in the capture phase, ahead of LiveView's own window bindings, and stops
  an Escape there (a list whose `phx-window-keydown` is a `Phoenix.LiveView.JS`, as
  `multi_select/1`'s is, closes through that JS). With the list shut nothing listens, and Escape
  goes on to the modal. It opens a shut list
  on a click in the input, or when Tab brings the focus to it, as `relation_focus`: a `phx-focus`
  would wait out the input's `phx-debounce`, so a click moving from one open list to another select
  left it shut, and any focus would also count the one LiveView gives back to a form's search box
  drawn anew after Escape closed its list, which opened the list again. The
  hook keeps the keyup of a key that types nothing (Escape, Enter, Tab, an arrow) from the input's
  search, so the Escape that closed the list does not search and open it again. The
  hook reads whether the list is open from the list itself (`data-role="gervaz-relation-list"`), so
  it holds for a caller whose assigns carry no change tracking. A click anywhere outside the select
  sends `relation_close_dropdown` through an always-present `phx-click-away`, whose handler does
  nothing for a shut list, and Tab moving the focus out of the select closes its list. An Escape
  pressed while a list it asked to open is still on its way, or while a keyup's search waits out
  the debounce, still closes it: the hook sends that search first, then the close.

  Focusing the input, by Tab or a click, selects its text, so typing replaces the picked label
  instead of adding to it; a click that only moves the caret inside an input that already has the
  focus keeps it. The picked value stays until another option is chosen, and a list closed without
  a pick, by Escape, a click away or Tab, draws the box anew with the picked label, or empty with
  no pick: the input carries the label as `data-label` (a `multi_select/1`'s is always empty), and
  the hook writes it back into the box as it closes the list, because LiveView keeps the typed text
  of an input that still has the focus, as it does after Escape. An input marked `data-free-text`
  keeps its text, and its text unselected.

  For the same reason a pick drawn while the input has the focus, as when Tab brought it there before
  the server had answered, would leave the last pick's label in the box: the hook writes a changed
  `data-label` into it, a combobox's too, unless the person has typed in it since.
  `Phoenix.LiveView.JS` sets an input's attribute and not the text it shows, and LiveView's
  `phx-patch-focused` would draw over what is being typed.

  The combobox and the form's calendar carry the same hook, so Escape closes just their list (a
  modal around the form stays open) and Tab out of them closes it.

  The open list floats over what is below it, so the fields under it never move. Inside a panel's
  body (`data-role="gervaz-panel-body"`: a drawer, sheet or window) it is at most 15rem tall and
  stands at the level of the body's sticky buttons (`z-[1]`), which come after it and so stay over
  it, and the hook scrolls the body just enough to show it as it opens, above those buttons (the
  body's scroll padding). A `multi_select/1`'s new chip is scrolled into view the same way.

  The input's `:debounce` holds only while the list is shut. With the list open each keyup searches
  at once, because a keyup still waiting on the debounce is sent when a press on an option blurs the
  input, and its answer redraws the list between the press and the release.

  `:empty_text` is the line the open list reads when it holds no option, "No records found" when
  not given; a form passes the field's `ui` `empty_text`. `:no_match_text` is the line it reads
  instead while `:search_term` holds text, `:empty_text` when not given; a form passes the field's
  `ui` `no_match_text`. So "No categories yet" can say there is nothing to pick at all, and "No
  category matches" that a search found nothing. While `:search_term` holds text, the picked option
  is listed only when the search found it or its label holds that text, so a search that matches
  nothing reads `:no_match_text` rather than the picked option alone.

  In a table's filter (`variant: :filter`) a box whose text was erased clears the filter as it loses
  the focus, or on Enter with no option highlighted: the root carries `data-clear`, which sends
  `relation_clear` with the `filter`. Escape puts the picked label back there too.

  `:search_event` is the event a keyup sends, `"relation_search"` by default. A form passes `nil`:
  its search box sits inside the form, whose change searches for whatever enters the box, typed,
  pasted or filled in, so a keyup would search a second time.

  `:clearable` (`false` by default) draws a clear button (×) at the end of the box while a value is
  picked, the box is not disabled and nothing is loading: it sends `relation_clear` with the
  `filter`, and the hook empties the box and moves the focus back to it. It reads "Clear" to a
  screen reader and is as tall as the box, 44 px wide on a touch screen. A form passes it for a
  field that is not required.
  """
  @impl true
  def search_select(assigns) do
    options = normalize_grouped_options(assigns[:options] || [])
    current_value = to_string(assigns[:value] || "")
    selected_options = normalize_options(assigns[:selected_options] || [])
    disabled = assigns[:disabled] || false
    picked = picked_option(selected_options ++ option_choices(options), current_value)

    display_options =
      case picked do
        {label, value} ->
          if picked_shown?(label, value, options, assigns[:search_term]),
            do: [{:option, label, value} | without_option(options, value)],
            else: options

        nil ->
          options
      end

    display_label = if picked, do: elem(picked, 0), else: own_name(current_value)

    assigns =
      assigns
      |> assign(:options, options)
      |> assign(:display_options, display_options)
      |> assign(:current_value, current_value)
      |> assign(:disabled, disabled)
      |> assign(:display_label, display_label)
      |> assign_new(:class, fn -> input_class(assigns[:search] == true) end)
      |> assign_new(:placeholder, fn -> dgettext("mishka_gervaz", "Search...") end)
      |> assign_new(:has_more?, fn -> false end)
      |> assign_new(:loading?, fn -> false end)
      |> assign_new(:dropdown_open?, fn -> false end)
      |> assign_new(:min_chars, fn -> 2 end)
      |> assign_new(:debounce, fn -> 300 end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:filter_name, fn -> assigns[:name] end)
      |> assign_new(:table_id, fn -> nil end)
      |> assign_new(:myself, fn -> nil end)
      |> assign_new(:search_term, fn -> nil end)
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()
      |> assign_new(:drawn, fn -> nil end)
      |> assign_new(:search_event, fn -> "relation_search" end)
      |> assign_new(:clearable, fn -> false end)
      |> assign(:empty_text, empty_text(assigns))

    assigns =
      assigns
      |> assign(:listbox, "search-select-#{assigns.table_id}-#{assigns.filter_name}-list")
      |> assign(:clear?, assigns.clearable and current_value != "" and not disabled)
      |> assign(:erasable?, assigns[:variant] == :filter and current_value != "" and not disabled)

    ~H"""
    <div
      class="relative"
      id={"search-select-#{@table_id}-#{@filter_name}"}
      phx-hook=".SearchSelect"
      data-open={JS.push("relation_focus", target: @myself, value: %{filter: @filter_name})}
      data-close={JS.push("relation_close_dropdown", target: @myself, value: %{filter: @filter_name})}
      data-clear={
        @erasable? && JS.push("relation_clear", target: @myself, value: %{filter: @filter_name})
      }
      phx-click-away="relation_close_dropdown"
      phx-value-filter={@filter_name}
      phx-target={@myself}
    >
      <div
        class="relative"
        id={@drawn && "search-select-#{@table_id}-#{@filter_name}-box-#{@drawn}"}
      >
        <.render_icon
          :if={@icon}
          name={@icon}
          class="absolute start-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#a8a5a0] pointer-events-none z-10"
        />
        <input
          type="text"
          id={@id}
          dir={icon_dir(@icon, "auto")}
          name={"_search_#{@filter_name}"}
          value={if(@search_term not in [nil, ""], do: @search_term, else: @display_label || "")}
          data-label={@display_label || ""}
          placeholder={@placeholder}
          class={[
            @class,
            @icon && "ps-9 [unicode-bidi:plaintext]",
            @clear? && "pe-9 pointer-coarse:pe-11",
            "w-full",
            @disabled && disabled_class()
          ]}
          disabled={@disabled}
          role="combobox"
          aria-autocomplete="list"
          aria-haspopup="listbox"
          aria-controls={@listbox}
          aria-expanded={to_string(@dropdown_open? && !@disabled)}
          aria-invalid={@aria_invalid && "true"}
          aria-describedby={@aria_describedby}
          phx-debounce={if !@disabled and !@dropdown_open?, do: @debounce}
          phx-keyup={if !@disabled, do: @search_event}
          phx-target={@myself}
          phx-value-filter={@filter_name}
          phx-value-min-chars={@min_chars}
          autocomplete="off"
        />
        <span
          :if={@loading? && !@disabled}
          class="absolute end-3 top-1/2 -translate-y-1/2 w-4 h-4 border-2 border-[#ecebe6] border-t-[#5b57d6] rounded-full animate-spin"
        />
        <button
          :if={@clear? && !@loading?}
          type="button"
          data-role="gervaz-search-clear"
          aria-label={dgettext("mishka_gervaz", "Clear")}
          class="absolute inset-y-0 end-0 grid w-9 place-items-center rounded-e-[11px] text-[#a8a5a0] transition-colors hover:text-[#1b1a18] focus-visible:text-[#1b1a18] pointer-coarse:w-11"
          phx-click="relation_clear"
          phx-target={@myself}
          phx-value-filter={@filter_name}
        >
          <.render_icon name="hero-x-mark" class="size-4" />
        </button>
      </div>

      <input type="hidden" name={@name} value={@current_value} />

      <%!-- Escape is bound on the window, because a `phx-key` on the input would limit its search
            to that one key. --%>
      <div
        :if={@dropdown_open? && !@disabled}
        data-role="gervaz-relation-list"
        class="absolute z-50 mt-1 max-h-80 w-full overflow-x-hidden overflow-y-auto rounded-[11px] border border-[#ecebe6] bg-white shadow-[0_10px_30px_-12px_rgba(30,28,24,0.25)] in-data-[role=gervaz-panel-body]:z-[1] in-data-[role=gervaz-panel-body]:max-h-60"
        phx-window-keydown="relation_close_dropdown"
        phx-key="Escape"
        phx-value-filter={@filter_name}
        phx-target={@myself}
      >
        <div :if={@display_options == []} class="px-3 py-2 text-[12.5px] font-medium text-[#a8a5a0]">
          {@empty_text}
        </div>
        <div id={@listbox} role="listbox" aria-labelledby={@id && "#{@id}-label"}>
          <%= for {entry, index} <- Enum.with_index(@display_options) do %>
            <%= case entry do %>
              <% {:group, group_label, opts} -> %>
                <div role="group" aria-labelledby={"#{@listbox}-group-#{index}"}>
                  <div
                    id={"#{@listbox}-group-#{index}"}
                    class="px-3 pb-1 pt-2.5 text-[10px] font-bold uppercase tracking-[0.06em] text-[#a8a5a0]"
                  >
                    {group_label}
                  </div>
                  <.search_select_option
                    :for={{opt_label, opt_value} <- opts}
                    listbox={@listbox}
                    label={opt_label}
                    picked_label={"#{group_label} · #{opt_label}"}
                    value={opt_value}
                    current_value={@current_value}
                    filter_name={@filter_name}
                    myself={@myself}
                  />
                </div>
              <% {:option, opt_label, opt_value} -> %>
                <.search_select_option
                  listbox={@listbox}
                  label={opt_label}
                  picked_label={opt_label}
                  value={opt_value}
                  current_value={@current_value}
                  filter_name={@filter_name}
                  myself={@myself}
                />
            <% end %>
          <% end %>
        </div>

        <button
          :if={@has_more?}
          type="button"
          phx-click="relation_load_more"
          phx-target={@myself}
          phx-value-filter={@filter_name}
          class={[
            "w-full border-t border-[#f0efea] px-3 py-2 text-start text-[12.5px] font-semibold text-[#4f4bcc] hover:bg-[#f7f6f3]",
            working_class()
          ]}
        >
          <.working label={dgettext("mishka_gervaz", "Loading…")}>
            {dgettext("mishka_gervaz", "Load more...")}
          </.working>
        </button>
      </div>
    </div>
    <script :type={Phoenix.LiveView.ColocatedHook} name=".SearchSelect">
      export default {
        updated() {
          if (this.isOpen()) this.opening = false;
          this.listen();
          this.inView();
          this.named();
        },
        destroyed() {
          window.removeEventListener("keydown", this.escape, true);
        },
        mounted() {
          this.isOpen = () => {
            const list = this.el.querySelector("[data-role=gervaz-relation-list]");
            return !!list && list.getClientRects().length > 0;
          };

          const open = this.isOpen;

          const inPanel = (el) => !!el && !!el.closest("[data-role=gervaz-panel-body]");
          const picks = () => this.el.querySelector("[data-role=gervaz-multi-selected]");
          const height = (list) => (open() && list ? list.offsetHeight : 0);
          this.shown = open();
          this.height = height(this.el.querySelector("[data-role=gervaz-relation-list]"));
          this.picked = picks()?.childElementCount || 0;

          this.inView = () => {
            const list = this.el.querySelector("[data-role=gervaz-relation-list]");
            const chips = picks();
            const count = chips?.childElementCount || 0;
            // Again when an open one grows, as a calendar does on a month of six weeks.
            const grew = !this.shown || height(list) > this.height;
            if (open() && grew && inPanel(list)) list.scrollIntoView({ block: "nearest" });
            else if (!open() && count > this.picked && inPanel(chips)) chips.scrollIntoView({ block: "nearest" });
            this.shown = open();
            this.height = height(list);
            if (!open()) this.picked = count;
          };

          const box = () => this.el.querySelector("input[role=combobox][data-label]");

          // Whether the box holds what the person typed, which is theirs until they pick or clear.
          let typed = false;
          let label = box()?.dataset.label;

          this.el.addEventListener("input", (e) => {
            if (e.target === box()) typed = true;
          });

          this.el.addEventListener("click", (e) => {
            if (e.target.closest?.("[role=option], [data-role=gervaz-search-clear]")) typed = false;
          });

          // A pick drawn while the box holds the focus: LiveView leaves a focused input's text alone,
          // so a new label is written here, and stays selected when the old one was.
          this.named = () => {
            const input = box();
            if (!input) return;
            const renamed = input.dataset.label !== label;
            label = input.dataset.label;
            if (document.activeElement !== input) typed = false;
            if (!renamed || typed || input.value === label) return;
            const whole = input.selectionStart === 0 && input.selectionEnd === input.value.length;
            input.value = label;
            if (whole) input.select();
          };

          // A list closed without a pick puts back the picked label (`data-label`, empty when
          // nothing is picked): LiveView keeps a focused input's typed text through the redraw.
          const restore = () => {
            const input = box();
            if (!input || "freeText" in input.dataset) return;
            input.value = input.dataset.label;
            typed = false;
          };

          const closes = () => {
            this.opening = false;
            restore();
            this.js().exec(this.el.dataset.close);
          };

          // The picked label erased by hand, in a box that clears its pick that way (`data-clear`).
          const erased = () => typed && !!this.el.dataset.clear && box()?.value.trim() === "";

          const clears = () => {
            this.opening = false;
            typed = false;
            this.js().exec(this.el.dataset.clear);
          };

          const shut = (e) => {
            if (e.target.tagName === "INPUT" && this.el.contains(e.target)) e.target.dispatchEvent(new FocusEvent("blur"));
            const bound = this.el.querySelector("[data-role=gervaz-relation-list]")?.getAttribute("phx-window-keydown");
            if (bound?.startsWith("[")) {
              this.opening = false;
              restore();
              this.js().exec(bound);
            } else {
              closes();
            }
          };

          this.escape = (e) => {
            if (e.key !== "Escape" || e.isComposing || !(open() || this.opening)) return;
            e.preventDefault();
            e.stopImmediatePropagation();
            shut(e);
          };

          this.listening = false;

          this.listen = () => {
            const on = open() || !!this.opening;
            if (on === this.listening) return;
            this.listening = on;
            if (on) window.addEventListener("keydown", this.escape, true);
            else window.removeEventListener("keydown", this.escape, true);
          };

          const opens = () => {
            this.opening = true;
            this.js().exec(this.el.dataset.open);
            if (open()) this.opening = false;
            this.listen();
          };

          const show = (e) => {
            const input = e.target;
            if (input.tagName !== "INPUT" || input.type !== "text" || input.disabled || open()) return;
            opens();
          };

          this.el.addEventListener("click", show);
          this.listen();

          const selectable = (input) =>
            input.tagName === "INPUT" && input.getAttribute("role") === "combobox" && !input.disabled && !("freeText" in input.dataset);

          let pressed = false;

          this.el.addEventListener("mousedown", (e) => {
            pressed = selectable(e.target) && document.activeElement !== e.target;
          });

          this.el.addEventListener("focusin", (e) => {
            if (selectable(e.target)) e.target.select();
          });

          this.el.addEventListener("click", (e) => {
            if (pressed && selectable(e.target)) e.target.select();
            pressed = false;
          });

          this.el.addEventListener("click", (e) => {
            if (!e.target.closest?.("[data-role=gervaz-search-clear]")) return;
            const input = this.el.querySelector("input[role=combobox]");
            if (!input) return;
            input.value = "";
            input.focus();
          });

          this.el.addEventListener("click", (e) => {
            const pick = e.target.closest?.("[role=option]");
            if (!pick || pick.closest("[role=listbox]")?.getAttribute("aria-multiselectable") !== "true") return;
            const input = this.el.querySelector("input[role=combobox]");
            if (input) input.value = "";
          });

          // Some browsers give a pressed option no focus, so the press itself says it is in the list.
          let inside = false;

          this.el.addEventListener("pointerdown", (e) => {
            inside = e.target !== box();
          });

          this.el.addEventListener("pointerup", () => (inside = false));
          this.el.addEventListener("pointercancel", () => (inside = false));

          this.el.addEventListener("focusout", (e) => {
            // The window that loses the focus leaves it on the box.
            const stays = inside || document.activeElement === e.target || this.el.contains(e.relatedTarget);
            if (e.target === box() && !stays && erased()) {
              clears();
              return;
            }

            if (e.relatedTarget && !this.el.contains(e.relatedTarget) && (open() || this.opening)) closes();
          });

          const typing = ["Backspace", "Delete", "Process", "Unidentified"];

          this.el.addEventListener("keyup", (e) => {
            if (e.key === "Tab") show(e);
            if (e.key.length > 1 && !typing.includes(e.key)) e.stopPropagation();
          });

          this.el.addEventListener("keydown", (e) => {
            if (e.key === "Escape" && (open() || this.opening)) {
              e.stopPropagation();
              shut(e);
              return;
            }

            const input = e.target;
            if (input.getAttribute("role") !== "combobox" || e.isComposing) return;

            const list = document.getElementById(input.getAttribute("aria-controls"));

            if (e.key === "Enter" && erased() && !(open() && input.getAttribute("aria-activedescendant"))) {
              e.preventDefault();
              // A search still waiting out the debounce is sent first, so it opens no list afterwards.
              input.dispatchEvent(new FocusEvent("blur"));
              clears();
              return;
            }

            if (!list || !open()) {
              input.removeAttribute("aria-activedescendant");
              list?.querySelectorAll("[data-active]").forEach((o) => o.removeAttribute("data-active"));
              if (e.key === "ArrowDown" || e.key === "ArrowUp") {
                e.preventDefault();
                opens();
              }
              return;
            }

            const options = Array.from(list.querySelectorAll("[role=option]"));
            const current = options.findIndex((o) => o.id === input.getAttribute("aria-activedescendant"));

            if (e.key === "ArrowDown" || e.key === "ArrowUp") {
              e.preventDefault();
              if (options.length === 0) return;
              const step = e.key === "ArrowDown" ? 1 : -1;
              // The picked option leads the list: a first press goes on from it, so Enter picks another.
              const one = list.getAttribute("aria-multiselectable") !== "true";
              const from = current === -1 && one ? options.findIndex((o) => o.getAttribute("aria-selected") === "true") : current;
              const next = from === -1 && step === -1 ? options.length - 1 : (from + step + options.length) % options.length;
              options.forEach((o) => o.removeAttribute("data-active"));
              options[next].setAttribute("data-active", "");
              options[next].scrollIntoView({ block: "nearest" });
              input.setAttribute("aria-activedescendant", options[next].id);
            } else if (e.key === "Enter") {
              const free = "freeText" in input.dataset;
              const pick = options[current] || (!free && options.find((o) => o.getAttribute("aria-selected") !== "true"));
              if (free && !pick) return;
              e.preventDefault();
              if (!pick) return;
              const many = list.getAttribute("aria-multiselectable") === "true";
              if (!free && !many) input.value = pick.getAttribute("aria-selected") === "true" ? "" : pick.getAttribute("phx-value-label");
              pick.click();
            }
          });
        }
      };
    </script>
    """
  end

  @doc """
  Single-select dropdown with paginated load-more (no search input).

  Shows a clickable trigger that opens a dropdown with options and a
  "Load more" button for pagination.

  The trigger carries `aria-expanded`, `"true"` while the list is open. A click outside closes the
  list through `phx-click-away`, and the `.SearchSelect` hook closes it on Escape. `:empty_text`
  is the line an empty list reads, and `:no_match_text` the line it reads while `:search_term`
  holds text, as `search_select/1` says. The open list floats over what is below it, inside a
  panel's body too, as `search_select/1` says.
  """
  @impl true
  def load_more_select(assigns) do
    options = normalize_options(assigns[:options] || [])
    current_value = assigns[:value] || ""
    selected_options = normalize_options(assigns[:selected_options] || [])

    display_options =
      if current_value != "" do
        (selected_options ++ options)
        |> Enum.uniq_by(fn {_, v} -> to_string(v) end)
        |> Enum.split_with(fn {_, v} -> to_string(v) == to_string(current_value) end)
        |> then(fn {selected, rest} -> selected ++ rest end)
      else
        options
      end

    selected_label =
      case Enum.find(selected_options, fn {_, v} -> to_string(v) == to_string(current_value) end) do
        {label, _} ->
          label

        nil ->
          case Enum.find(options, fn {_, v} -> to_string(v) == to_string(current_value) end) do
            {label, _} -> label
            nil -> nil
          end
      end

    assigns =
      assigns
      |> assign(:options, options)
      |> assign(:display_options, display_options)
      |> assign(:current_value, current_value)
      |> assign(:selected_label, selected_label)
      |> assign_new(:class, fn ->
        "rounded-[10px] border border-[#ecebe6] bg-[#faf9f6] px-3 py-2 text-[12.5px] outline-none focus:border-[#c3c1f0] focus:bg-white focus:shadow-[0_0_0_3px_rgba(91,87,214,0.1)]"
      end)
      |> assign_new(:placeholder, fn -> dgettext("mishka_gervaz", "Select...") end)
      |> assign_new(:has_more?, fn -> false end)
      |> assign_new(:loading?, fn -> false end)
      |> assign_new(:dropdown_open?, fn -> false end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:filter_name, fn -> assigns[:name] end)
      |> assign_new(:table_id, fn -> nil end)
      |> assign_new(:myself, fn -> nil end)
      |> assign(:empty_text, empty_text(assigns))
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()

    ~H"""
    <div
      class="relative"
      id={"load-more-select-#{@table_id}-#{@filter_name}"}
      phx-hook=".SearchSelect"
      data-open={JS.push("relation_focus", target: @myself, value: %{filter: @filter_name})}
      data-close={JS.push("relation_close_dropdown", target: @myself, value: %{filter: @filter_name})}
      phx-click-away="relation_close_dropdown"
      phx-value-filter={@filter_name}
      phx-target={@myself}
    >
      <button
        type="button"
        id={@id}
        class={[@class, "w-full text-start flex items-center justify-between cursor-pointer bg-white"]}
        aria-expanded={to_string(@dropdown_open?)}
        aria-invalid={@aria_invalid && "true"}
        aria-describedby={@aria_describedby}
        phx-click="relation_focus"
        phx-target={@myself}
        phx-value-filter={@filter_name}
      >
        <span class={[!@selected_label && "text-[#a8a5a0]"]}>
          {@selected_label || @placeholder}
        </span>
        <span class="ms-2 text-[#a8a5a0]">
          <.render_icon
            name="hero-chevron-down"
            class={["w-4 h-4 transition-transform", @dropdown_open? && "rotate-180"]}
          />
        </span>
      </button>

      <input type="hidden" name={@name} value={@current_value} />

      <div
        :if={@dropdown_open?}
        data-role="gervaz-relation-list"
        class="absolute z-50 mt-1 max-h-80 w-full overflow-x-hidden overflow-y-auto rounded-[11px] border border-[#ecebe6] bg-white shadow-[0_10px_30px_-12px_rgba(30,28,24,0.25)] in-data-[role=gervaz-panel-body]:z-[1] in-data-[role=gervaz-panel-body]:max-h-60"
      >
        <div :if={@display_options == []} class="px-3 py-2 text-[12.5px] font-medium text-[#a8a5a0]">
          {@empty_text}
        </div>
        <button
          :for={{opt_label, opt_value} <- @display_options}
          type="button"
          class={[
            "w-full break-words px-3 py-2 text-start text-[12.5px] font-medium text-[#3a382f] hover:bg-[#f7f6f3]",
            to_string(@current_value) == to_string(opt_value) && "bg-[#f2f1fc] text-[#4f4bcc]"
          ]}
          phx-click="relation_select"
          phx-target={@myself}
          phx-value-filter={@filter_name}
          phx-value-id={opt_value}
          phx-value-label={opt_label}
        >
          {opt_label}
        </button>

        <button
          :if={@has_more?}
          type="button"
          phx-click="relation_load_more"
          phx-target={@myself}
          phx-value-filter={@filter_name}
          class={[
            "w-full border-t border-[#f0efea] px-3 py-2 text-start text-[12.5px] font-semibold text-[#4f4bcc] hover:bg-[#f7f6f3]",
            working_class()
          ]}
        >
          <.working label={dgettext("mishka_gervaz", "Loading…")}>
            {dgettext("mishka_gervaz", "Load more...")}
          </.working>
        </button>
      </div>

      <span
        :if={@loading?}
        class="absolute end-8 top-1/2 -translate-y-1/2 w-4 h-4 border-2 border-[#ecebe6] border-t-[#5b57d6] rounded-full animate-spin"
      />
    </div>
    """
  end

  @doc """
  Multi-select dropdown with search support for relation filters.

  Shows a searchable dropdown where users can select multiple items.
  Selected items appear with checkmarks in the dropdown. With `:show_selected`, they also appear as
  chips under the input while it is closed, each with a button that removes it; a chip reads its
  label from `:selected_options`, or the value when its label is not known. Without it, as a table's
  filter is drawn, the closed box says what is picked in place of its placeholder: the name of one
  pick, "3 selected" for more. The options stand in the
  order of `:options`, whatever is picked, so a press on one moves none of them while the list is
  open; the picks lead it when it opens again.

  The input is a combobox over a listbox, as `search_select/1`'s is: it carries `role="combobox"`,
  `aria-autocomplete="list"`, `aria-haspopup="listbox"`, `aria-controls` naming the list and
  `aria-expanded`, `"true"` while the list is open. The list (`aria-multiselectable="true"`) is named
  by the field's label, and each option says whether it is picked. ArrowDown and ArrowUp move a
  highlight through the open list and Enter toggles the highlighted option, or with none the first
  one not picked, through the `.SearchSelect` hook. A pick, pressed or with Enter, empties the
  search box and leaves the list open for the next one, at every width: the hook empties it, as
  LiveView does not change the text of a box that holds the focus, which a box on a touch screen
  can keep through a press. The input's
  `:debounce` holds only while the list is shut, for the reason `search_select/1` gives.
  `:search_event` is the event a keyup sends, as `search_select/1` says. A click in the input, or Tab into it, opens the list
  through the `.SearchSelect` hook, at once, as `search_select/1` says. Escape closes the open
  list wherever the focus is, and puts the focus back in the input. `:empty_text` is the line an
  empty list reads, and `:no_match_text` the line it reads while a search matches nothing, as
  `search_select/1` says. While `:search_term` holds text, a picked option is listed only when the
  search found it or its label holds that text, so a search that matches nothing reads
  `:no_match_text`; the chips still show every pick, and one that neither the options nor
  `:selected_options` name reads as itself, or "—" when it is an id. The open list floats over what is below it,
  inside a panel's body too, and there the list as it opens and a new chip are scrolled into view,
  as `search_select/1` says.
  """
  @impl true
  def multi_select(assigns) do
    options = normalize_options(assigns[:options] || [])
    selected = normalize_selected_values(assigns[:selected])
    selected_options = normalize_options(assigns[:selected_options] || [])
    selected_set = MapSet.new(selected, &to_string/1)
    listed_picks = searched_picks(selected_options, assigns[:search_term])
    display_options = build_display_options(options, listed_picks)

    assigns =
      assigns
      |> assign(:options, options)
      |> assign(:display_options, display_options)
      |> assign(:selected, selected)
      |> assign(:selected_set, selected_set)
      |> assign_new(:class, fn -> input_class(assigns[:search] == true) end)
      |> assign_new(:placeholder, fn -> dgettext("mishka_gervaz", "Search...") end)
      |> assign_new(:has_more?, fn -> false end)
      |> assign_new(:loading?, fn -> false end)
      |> assign_new(:dropdown_open?, fn -> false end)
      |> assign_new(:min_chars, fn -> 2 end)
      |> assign_new(:debounce, fn -> 300 end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:search_event, fn -> "relation_search" end)
      |> assign_new(:filter_name, fn -> assigns[:name] end)
      |> assign_new(:table_id, fn -> nil end)
      |> assign_new(:myself, fn -> nil end)
      |> assign_new(:search_term, fn -> nil end)
      |> assign_new(:show_selected, fn -> false end)
      |> assign(:empty_text, empty_text(assigns))
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()
      |> assign(:picks, named_picks(selected, options ++ selected_options))

    assigns =
      assigns
      |> assign(:listbox, "multi-select-#{assigns.table_id}-#{assigns.filter_name}-list")
      |> assign(:said, said_picks(assigns))

    ~H"""
    <div
      class="relative"
      id={"multi-select-#{@table_id}-#{@filter_name}"}
      phx-hook=".SearchSelect"
      data-open={JS.push("relation_focus", target: @myself, value: %{filter: @filter_name})}
      data-close={JS.push("relation_close_dropdown", target: @myself, value: %{filter: @filter_name})}
      phx-click-away="relation_close_dropdown"
      phx-value-filter={@filter_name}
      phx-target={@myself}
    >
      <div class="relative">
        <.render_icon
          :if={@icon}
          name={@icon}
          class="absolute start-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#a8a5a0] pointer-events-none z-10"
        />
        <input
          type="text"
          id={@id}
          dir={icon_dir(@icon, "auto")}
          name={"_search_#{@filter_name}"}
          value={@search_term || ""}
          data-label=""
          placeholder={@said || @placeholder}
          class={[
            @class,
            @icon && "ps-9 [unicode-bidi:plaintext]",
            @said && "text-ellipsis placeholder:text-[#3a382f]!",
            "w-full"
          ]}
          role="combobox"
          aria-autocomplete="list"
          aria-haspopup="listbox"
          aria-controls={@listbox}
          aria-expanded={to_string(@dropdown_open?)}
          aria-invalid={@aria_invalid && "true"}
          aria-describedby={@aria_describedby}
          phx-debounce={if !@dropdown_open?, do: @debounce}
          phx-keyup={@search_event}
          phx-target={@myself}
          phx-value-filter={@filter_name}
          phx-value-min-chars={@min_chars}
          autocomplete="off"
        />
        <span
          :if={@loading?}
          class="absolute end-3 top-1/2 -translate-y-1/2 w-4 h-4 border-2 border-[#ecebe6] border-t-[#5b57d6] rounded-full animate-spin"
        />
      </div>

      <input :for={val <- @selected} type="hidden" name={"#{@name}[]"} value={val} />

      <%!-- The list comes before the picks, so it opens right under the input and lies over them: a new
            chip does not move the row under the pointer. --%>
      <div
        :if={@dropdown_open?}
        data-role="gervaz-relation-list"
        class="absolute z-50 mt-1 max-h-80 w-full overflow-x-hidden overflow-y-auto rounded-[11px] border border-[#ecebe6] bg-white shadow-[0_10px_30px_-12px_rgba(30,28,24,0.25)] in-data-[role=gervaz-panel-body]:z-[1] in-data-[role=gervaz-panel-body]:max-h-60"
        phx-window-keydown={close_list(@myself, @filter_name, @id)}
        phx-key="Escape"
      >
        <div :if={@display_options == []} class="px-3 py-2 text-[12.5px] font-medium text-[#a8a5a0]">
          {@empty_text}
        </div>
        <div
          id={@listbox}
          role="listbox"
          aria-multiselectable="true"
          aria-labelledby={@id && "#{@id}-label"}
        >
          <button
            :for={{label, value} <- @display_options}
            type="button"
            id={"#{@listbox}-#{value}"}
            role="option"
            aria-selected={to_string(selected?(value, @selected_set))}
            class={[
              "flex w-full items-center gap-2 px-3 py-2 text-start text-[12.5px] font-medium text-[#3a382f] hover:bg-[#f7f6f3] data-[active]:bg-[#f7f6f3]",
              selected?(value, @selected_set) && "bg-[#f2f1fc]"
            ]}
            phx-click="relation_toggle"
            phx-target={@myself}
            phx-value-filter={@filter_name}
            phx-value-id={value}
            phx-value-label={label}
          >
            <span class={checkbox_class(value, @selected_set)}>
              <.render_icon :if={selected?(value, @selected_set)} name="hero-check" class="w-3 h-3" />
            </span>
            <span class="min-w-0 break-words">{label}</span>
          </button>
        </div>

        <button
          :if={@has_more?}
          type="button"
          phx-click="relation_load_more"
          phx-target={@myself}
          phx-value-filter={@filter_name}
          class={[
            "w-full border-t border-[#f0efea] px-3 py-2 text-start text-[12.5px] font-semibold text-[#4f4bcc] hover:bg-[#f7f6f3]",
            working_class()
          ]}
        >
          <.working label={dgettext("mishka_gervaz", "Loading…")}>
            {dgettext("mishka_gervaz", "Load more...")}
          </.working>
        </button>
      </div>

      <div
        :if={@show_selected and @selected != []}
        data-role="gervaz-multi-selected"
        class="mt-2 flex flex-wrap gap-[6px]"
      >
        <span
          :for={{label, val} <- @picks}
          class="inline-flex items-center gap-1 rounded-[7px] border border-[#e4e2f7] bg-[#f2f1fc] py-[3px] ps-[9px] pe-[4px] text-[11px] font-semibold text-[#4f4bcc]"
        >
          {label}
          <button
            type="button"
            aria-label={dgettext("mishka_gervaz", "Remove %{label}", label: label)}
            class="grid size-4 place-items-center rounded-[5px] text-[#8a87d8] hover:bg-[#e4e2f7] hover:text-[#4f4bcc]"
            phx-click="relation_toggle"
            phx-target={@myself}
            phx-value-filter={@filter_name}
            phx-value-id={val}
            phx-value-label={label}
          >
            <.render_icon name="hero-x-mark" class="w-3 h-3" />
          </button>
        </span>
      </div>
    </div>
    """
  end

  # The open list of a `multi_select/1` closes on Escape pressed anywhere on the page through this
  # JS, the list's window binding, which the `.SearchSelect` hook runs when it stops that Escape on
  # the window (a clicked option takes no focus in some browsers), and the focus goes back to the
  # search input.
  defp close_list(myself, filter_name, input_id) do
    closed = JS.push("relation_close_dropdown", target: myself, value: %{filter: filter_name})
    if input_id, do: JS.focus(closed, to: "##{input_id}"), else: closed
  end

  @doc """
  A checkbox in its label, the label's text beside it.

  ## Assigns
    * `:name`, `:value`, `:id` - the checkbox's attributes
    * `:checked`, `:disabled` - its state
    * `:label` - the text beside the box
    * `:description` - a second, quieter line under the label
    * `:icon` - an icon before the box
    * `:hidden_input` - send `false` for an unticked box, through a hidden input before it
    * `:class` - replaces the box's classes

  The whole label is the target of a click. On a touch screen it is at least 44 px tall with words,
  and 44 px square around a box alone, which takes no more room on the page for it.

  A `:disabled` one is dimmed whole, its words too, and shows the "not allowed" cursor over the box
  and the label, whatever cursor `:class` or a wrapper around it names.
  """
  @impl true
  def checkbox(assigns) do
    label = resolve_label(assigns[:label])

    assigns =
      assigns
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()
      |> assign_new(:class, fn -> "size-4 cursor-pointer accent-[#5b57d6]" end)
      |> assign(:label, label)
      |> assign_new(:description, fn -> nil end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:checked, fn -> false end)
      |> assign_new(:hidden_input, fn -> false end)
      |> assign(:phx_click, assigns[:"phx-click"])
      |> assign(:phx_target, assigns[:"phx-target"])
      |> assign(:phx_value_id, assigns[:"phx-value-id"])
      |> assign_new(:disabled, fn -> false end)

    ~H"""
    <label class={[
      "flex gap-[9px]",
      if(@description, do: "items-start", else: "items-center"),
      if(@label || @description,
        do: "pointer-coarse:min-h-11",
        else: "min-h-6 min-w-6 pointer-coarse:-m-3.5 pointer-coarse:p-3.5"
      ),
      @disabled && "cursor-not-allowed! opacity-60"
    ]}>
      <.render_icon :if={@icon} name={@icon} class="w-4 h-4 text-[#a8a5a0]" />
      <input :if={@hidden_input} type="hidden" name={@name} value="false" />
      <input
        type="checkbox"
        id={@id}
        name={@name}
        value={@value}
        checked={@checked}
        disabled={@disabled}
        aria-invalid={@aria_invalid && "true"}
        aria-describedby={@aria_describedby}
        class={[@class, @description && "mt-0.5 flex-none", @disabled && "cursor-not-allowed!"]}
        phx-click={@phx_click}
        phx-target={@phx_target}
        phx-value-id={@phx_value_id}
      />
      <span :if={@label && is_nil(@description)} class="text-[12.5px] font-semibold text-[#5c5a54]">
        {@label}
      </span>
      <span :if={@description} class="flex min-w-0 flex-col gap-0.5">
        <span :if={@label} class="text-[12.5px] font-semibold text-[#5c5a54]">{@label}</span>
        <span
          data-role="gervaz-checkbox-description"
          class="text-[11.5px] font-medium leading-[1.45] text-[#8a877f]"
        >
          {@description}
        </span>
      </span>
    </label>
    """
  end

  @doc """
  A date input.

  Given `:picker`, as a form's `:date` field is, it is a calendar the form draws instead of the
  browser's: a button showing the date, and under it the month and year, a step a month or a year
  either way, and the days. `:picker` is `%{month: month}`, the first day of the month shown, or
  `%{month: nil}` while it is closed; `:field_name` and `:target` name the field and the form its
  `picker_*` events go to. The value is in a hidden input of `:name`. Days before `:min` or after
  `:max` are greyed out and can't be picked, and each week starts on `:first_day_of_week`
  (`:monday` when not given).

  ## Assigns
    * `:name`, `:value`, `:id`, `:min`, `:max` - the input's attributes
    * `:search` - `true` draws the filter bar's input instead of the form's
    * `:icon` - an icon inside the input's leading edge
    * `:aria_label` - the input's accessible name, for an input without a `<label>` of its own
    * `:disabled`, `:readonly` - switch the input off
    * `:class` - replaces the input's classes
    * `:picker`, `:field_name`, `:target`, `:first_day_of_week` - the form's calendar, above
  """
  @impl true
  def date_input(%{picker: %{}} = assigns), do: calendar(assign(assigns, :kind, :date))

  def date_input(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> input_class(assigns[:search] == true) end)
      |> assign_new(:id, fn -> nil end)
      |> assign_new(:min, fn -> nil end)
      |> assign_new(:max, fn -> nil end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:aria_label, fn -> nil end)
      |> assign_new(:disabled, fn -> false end)
      |> with_error_state()
      |> assign_new(:readonly, fn -> false end)

    ~H"""
    <div class="relative">
      <.render_icon
        :if={@icon}
        name={@icon}
        class="absolute start-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#a8a5a0]"
      />
      <input
        type="date"
        id={@id}
        name={@name}
        value={@value}
        min={@min}
        max={@max}
        disabled={@disabled}
        readonly={@readonly}
        aria-invalid={@aria_invalid && "true"}
        aria-describedby={@aria_describedby}
        aria-label={@aria_label}
        class={[
          @class,
          @icon && "ps-9",
          @value in [nil, ""] && "text-[#a8a5a0]",
          (@disabled || @readonly) && disabled_class()
        ]}
      />
    </div>
    """
  end

  @doc """
  A date and time input.

  Given `:picker`, as a form's `:datetime` field is, it is the calendar `date_input/1` draws, with
  the hour and the minute under the days — sent as `picker_time` — and a Done that closes it.
  `:min` and `:max` (`"2024-09-09T22:45:00"`) bound it as they do the date's, and `:step` is the
  minutes between the minutes offered. Its `:value` is in UTC and drawn on the clock of the
  application (`MishkaGervaz.Clock`), whose times `:min` and `:max` are. Without `:picker` it is the
  browser's `datetime-local` input, which draws `:value` as it is, with `min`, `max` and `step`
  set from them.
  """
  @impl true
  def datetime_input(%{picker: %{}} = assigns), do: calendar(assign(assigns, :kind, :datetime))

  def datetime_input(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> input_class(assigns[:search] == true) end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:disabled, fn -> false end)
      |> assign_new(:readonly, fn -> false end)
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()
      |> assign_new(:min, fn -> nil end)
      |> assign_new(:max, fn -> nil end)
      |> assign(:step, assigns[:step] && assigns[:step] * 60)

    ~H"""
    <div class="relative">
      <.render_icon
        :if={@icon}
        name={@icon}
        class="absolute start-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#a8a5a0]"
      />
      <input
        type="datetime-local"
        id={@id}
        name={@name}
        value={Phoenix.HTML.Form.normalize_value("datetime-local", @value)}
        min={@min}
        max={@max}
        step={@step}
        disabled={@disabled}
        readonly={@readonly}
        aria-invalid={@aria_invalid && "true"}
        aria-describedby={@aria_describedby}
        class={[
          @class,
          @icon && "ps-9",
          @value in [nil, ""] && "text-[#a8a5a0]",
          (@disabled || @readonly) && disabled_class()
        ]}
      />
    </div>
    """
  end

  @doc """
  A time of day input: the browser's time input, as a form's `:time` field draws it.

  ## Assigns
    * `:name`, `:value`, `:id` - the input's attributes; `:value` is the hours and minutes
      (`"22:00"`, `MishkaGervaz.Form.Types.Field.Time.shown/1`)
    * `:step` - the minutes between the times it offers
    * `:icon` - an icon inside the input's leading edge
    * `:disabled`, `:readonly` - switch the input off
    * `:class` - replaces the input's classes
  """
  @impl true
  def time_input(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> input_class(assigns[:search] == true) end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:disabled, fn -> false end)
      |> assign_new(:readonly, fn -> false end)
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()
      |> assign_new(:value, fn -> nil end)
      |> assign(:step, assigns[:step] && assigns[:step] * 60)

    ~H"""
    <div class="relative">
      <.render_icon
        :if={@icon}
        name={@icon}
        class="absolute start-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#a8a5a0]"
      />
      <input
        type="time"
        id={@id}
        name={@name}
        value={@value}
        step={@step}
        disabled={@disabled}
        readonly={@readonly}
        aria-invalid={@aria_invalid && "true"}
        aria-describedby={@aria_describedby}
        class={[
          @class,
          @icon && "ps-9",
          @value in [nil, ""] && "text-[#a8a5a0]",
          (@disabled || @readonly) && disabled_class()
        ]}
      />
    </div>
    """
  end

  @doc """
  A number input, `type="number"` unless `:type` says otherwise.

  ## Assigns
    * `:type` - `"number"`, the default, or `"text"`: a text input sends what the reader typed as
      typed, so a value that is not a number, such as `3-1`, reaches the server and is refused in
      words, where a number input sends it as an empty value. A text input asks for the phone's
      decimal keyboard when its `:min` is 0 or more, and carries no `min`, `max` or `step`, which a
      text input has no use for
    * `:min`, `:max`, `:step` - the bounds and step of a number input
    * `:prefix`, `:suffix` - units drawn beside the value
  """
  @impl true
  def number_input(assigns) do
    placeholder = assigns[:placeholder] || assigns[:placeholder_label]

    assigns =
      assigns
      |> assign_new(:type, fn -> "number" end)
      |> assign_new(:class, fn -> input_class(assigns[:search] == true) end)
      |> assign_new(:step, fn -> "any" end)
      |> assign(:placeholder, placeholder)
      |> assign_new(:min, fn -> nil end)
      |> assign_new(:max, fn -> nil end)
      |> assign_new(:required, fn -> false end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:disabled, fn -> false end)
      |> with_error_state()
      |> assign_new(:readonly, fn -> false end)
      |> assign_new(:id, fn -> nil end)
      |> assign_new(:prefix, fn -> nil end)
      |> assign_new(:suffix, fn -> nil end)
      |> assign(:dir, input_dir(assigns, "ltr"))

    ~H"""
    <.with_units id={@id} prefix={@prefix} suffix={@suffix}>
      <div class="relative">
        <.render_icon
          :if={@icon}
          name={@icon}
          class="absolute start-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#a8a5a0]"
        />
        <input
          type={@type}
          inputmode={@type == "text" && number_keyboard(@min)}
          id={@id}
          name={@name}
          value={shown_value(@value)}
          placeholder={@placeholder}
          min={@type == "number" && @min}
          max={@type == "number" && @max}
          step={@type == "number" && @step}
          required={@required}
          disabled={@disabled}
          readonly={@readonly}
          aria-invalid={@aria_invalid && "true"}
          aria-describedby={described_by(@id, @prefix, @suffix, @aria_describedby)}
          dir={@dir}
          class={[
            @class,
            @icon && "ps-9",
            units_class(@prefix, @suffix),
            (@disabled || @readonly) && disabled_class()
          ]}
        />
      </div>
    </.with_units>
    """
  end

  # The phone keyboard a text input for a number asks for: the decimal one, which has no minus sign
  # on some phones, only when the value cannot be below 0.
  defp number_keyboard(min) do
    case min |> to_string() |> Decimal.parse() do
      {bound, ""} -> if Decimal.negative?(bound), do: nil, else: "decimal"
      _no_bound -> nil
    end
  end

  attr :label, :string, default: nil
  attr :loading_label, :string, default: nil
  attr :class, :string, default: nil
  attr :type, :string, default: "button"
  attr :icon, :string, default: nil
  attr :variant, :atom, default: :default

  attr :rest, :global,
    include:
      ~w(phx-click phx-target phx-value-id phx-value-event phx-value-values data-confirm disabled)

  @doc """
  A button: its icon, then its label in a `lbl` span, which a row action's square hides.

  While its event runs it takes no pointer and shows a spinner with `loading_label` (default
  "Working…") in place of its icon and label (see `working/1`); the working word is shown where
  the label is, so an icon-only button shows the spinner alone.
  """
  @impl true
  def button(assigns) do
    assigns =
      assigns
      |> assign(:class, assigns[:class] || button_class(assigns[:variant]))
      |> assign(:icon, assigns[:icon] || button_icon(assigns[:variant]))
      |> assign_new(:label, fn -> nil end)
      |> assign(:loading_label, assigns[:loading_label] || dgettext("mishka_gervaz", "Working…"))
      |> assign(:working_class, @working_class)

    ~H"""
    <button type={@type} class={[@class, @working_class]} title={@label} {@rest}>
      <.working label={@loading_label} label_class="lbl">
        <.render_icon :if={@icon} name={@icon} class="size-4" />
        <span :if={@label not in [nil, ""]} class="lbl">{@label}</span>
      </.working>
    </button>
    """
  end

  attr :variant, :atom, default: :default

  @impl true
  def icon(assigns) do
    variant = assigns[:variant] || :default

    assigns =
      assigns
      |> assign_new(:name, fn -> icon_name(variant) end)
      |> assign_new(:class, fn -> icon_class(variant) end)

    ~H"""
    <.render_icon name={@name} class={@class} />
    """
  end

  @impl true
  def badge(assigns) do
    assigns =
      assigns
      |> assign_new(:variant, fn -> :tag end)
      |> assign_new(:dot, fn -> nil end)
      |> assign(:class, assigns[:class] || "bg-[#f6f5f2] text-[#6d6a63]")

    ~H"""
    <span class={[badge_shape(@variant), @class]}>
      <span :if={@dot} class={["size-[6px] rounded-full", @dot]}></span>
      {@label}
    </span>
    """
  end

  defp badge_shape(:pill),
    do:
      "inline-flex items-center gap-[6px] rounded-[20px] px-[11px] py-[4px] text-[10.5px] font-bold whitespace-nowrap"

  defp badge_shape(_),
    do:
      "inline-flex items-center rounded-[7px] px-[10px] py-[4px] text-[10.5px] font-bold whitespace-nowrap"

  @doc """
  Copy-to-clipboard button for a short value (e.g. an id). Requires the consuming app to register a
  `CopyToClipboard` JS hook that copies `data-copy` and then sets `data-copied` on the button for a
  moment, without writing into it. While `data-copied` is set the copy icon gives way to a check
  icon of the same size, so the button and its table cell never move, and a polite live region says
  "Copied" to screen readers. A hook that swaps the button's children for text instead still copies,
  but the button changes size.

  ## Assigns
    * `:value` - text placed on the clipboard
    * `:id` - DOM id (must be unique per row)
    * `:label` - tooltip / a11y title (default "Copy")
    * `:class` - the button's classes in place of the small grey icon's, keeping `group` and
      `data-[copied]:` for the icon swap (the question window's larger button)
  """
  @impl true
  def copy_button(assigns) do
    assigns =
      assigns
      |> assign_new(:label, fn -> dgettext("mishka_gervaz", "Copy") end)
      |> assign_new(:class, fn ->
        "group relative grid size-3 place-items-center text-[#c3c0b8] transition-colors hover:text-[#8a877f] focus:outline-none data-[copied]:text-[#177a53]"
      end)
      |> assign(:copied, dgettext("mishka_gervaz", "Copied"))

    ~H"""
    <button
      type="button"
      id={@id}
      phx-hook="CopyToClipboard"
      data-copy={@value}
      title={@label}
      aria-label={@label}
      class={@class}
    >
      <svg
        data-role="gervaz-copy-icon"
        class="size-3 group-data-[copied]:hidden"
        aria-hidden="true"
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        stroke-width="1.8"
        stroke-linecap="round"
        stroke-linejoin="round"
      >
        <rect x="9" y="9" width="12" height="12" rx="2" />
        <path d="M5 15V5a2 2 0 0 1 2-2h10" />
      </svg>
      <svg
        data-role="gervaz-copied-icon"
        class="hidden size-3 group-data-[copied]:block"
        aria-hidden="true"
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        stroke-width="2.2"
        stroke-linecap="round"
        stroke-linejoin="round"
      >
        <path d="M20 6 9 17l-5-5" />
      </svg>
      <span class="sr-only" aria-live="polite">
        <span class="hidden group-data-[copied]:inline">{@copied}</span>
      </span>
    </button>
    """
  end

  @doc """
  Bar-gauge cell: a numeric value drawn as `max` bars (the first `filled` in `color`, the rest muted)
  followed by the number. Used by the `:bars` column type.

  ## Assigns
    * `:value`  - the number shown after the bars
    * `:filled` - how many bars are lit
    * `:max`    - total number of bars
    * `:color`  - hex string (e.g. `"#1f9d6b"`) for the lit bars and the number

  The colour rides an inline `style`, not a Tailwind class: it comes from the column's `:scale`
  option, chosen per row from the cell's value, so there is no literal for Tailwind to find.
  """
  @impl true
  def cell_bars(assigns) do
    assigns = assign(assigns, :bars, bar_heights(assigns.max))

    ~H"""
    <div class="flex items-center gap-[9px]">
      <span class="flex h-[14px] items-end gap-[2px]">
        <span
          :for={{i, hclass} <- @bars}
          class={["w-[3px] rounded-[1px]", hclass, i > @filled && "bg-[#e0ded7]"]}
          style={i <= @filled && "background:#{@color}"}
        ></span>
      </span>
      <span class="font-['Space_Grotesk'] text-[12px] font-bold" style={"color:#{@color}"}>
        {@value}
      </span>
    </div>
    """
  end

  defp bar_heights(max) when max <= 1, do: [{1, "h-[14px]"}]

  defp bar_heights(max) do
    for i <- 1..max do
      px = round(5 + (14 - 5) * (i - 1) / (max - 1))
      {i, "h-[#{px}px]"}
    end
  end

  @impl true
  def spinner(assigns) do
    assigns = assign_new(assigns, :class, fn -> "w-6 h-6" end)

    ~H"""
    <div class={[
      "animate-spin rounded-full border-2 border-[#dcdbf5] border-t-[#5b57d6]",
      @class
    ]}>
    </div>
    """
  end

  @doc """
  Render the table's empty state: an icon, a message and an optional action.

  ## Assigns
    * `:message`, `:icon` - What the state says, and its icon.
    * `:action_label`, `:action_icon` - The action's label and icon; no action without a label.
    * `:action_path` - Where the action links to.
    * `:action_click` - A `Phoenix.LiveView.JS` command the action runs as a button, in place of
      a link to `:action_path`, such as the push that opens page 1 from a page past the last.
  """
  @impl true
  def empty_state(assigns) do
    assigns =
      assigns
      |> assign_new(:message, fn -> dgettext("mishka_gervaz", "No records found") end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:action_label, fn -> nil end)
      |> assign_new(:action_path, fn -> nil end)
      |> assign_new(:action_icon, fn -> nil end)
      |> assign_new(:action_click, fn -> nil end)

    ~H"""
    <div class="flex flex-col items-center justify-center gap-3 rounded-[16px] border border-[#ecebe6] bg-white px-4 py-14 text-center">
      <span
        :if={@icon}
        class="grid size-[52px] place-items-center rounded-[14px] bg-[#f2f1ec] text-[#a8a5a0]"
      >
        <.render_icon name={@icon} class="size-6" />
      </span>
      <div class="font-['Space_Grotesk'] text-[14px] font-bold text-[#17161a]">{@message}</div>
      <button
        :if={@action_click && @action_label}
        type="button"
        phx-click={@action_click}
        class="mt-1 inline-flex items-center gap-2 rounded-xl bg-[linear-gradient(140deg,#6d69e6,#4f4bcc)] px-[15px] py-[9px] text-[12.5px] font-bold text-white transition-opacity hover:opacity-95"
      >
        <.render_icon :if={@action_icon} name={@action_icon} class="size-4" />
        {@action_label}
      </button>
      <a
        :if={is_nil(@action_click) && @action_path && @action_label}
        href={@action_path}
        class="mt-1 inline-flex items-center gap-2 rounded-xl bg-[linear-gradient(140deg,#6d69e6,#4f4bcc)] px-[15px] py-[9px] text-[12.5px] font-bold text-white transition-opacity hover:opacity-95"
      >
        <.render_icon :if={@action_icon} name={@action_icon} class="size-4" />
        {@action_label}
      </a>
    </div>
    """
  end

  @impl true
  def error_state(assigns) do
    assigns =
      assigns
      |> assign_new(:message, fn -> dgettext("mishka_gervaz", "Error loading data") end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:retry_label, fn -> nil end)
      |> assign_new(:target, fn -> nil end)

    ~H"""
    <div class="p-8 text-center">
      <.render_icon :if={@icon} name={@icon} class="mx-auto mb-4 size-12 text-[#c0392b]" />
      <div class="text-[14px] font-bold text-[#8f2c21]">{@message}</div>
      <div :if={@retry_label} class="mt-4">
        <button
          type="button"
          phx-click="reload"
          phx-target={@target}
          class={[
            "inline-flex h-9 items-center rounded-[10px] border border-[#f0dcd8] bg-[#fdf3f1] px-[13px] text-[12px] font-semibold text-[#c0392b] transition-colors hover:bg-[#fbe9e7]",
            working_class()
          ]}
        >
          <.working label={dgettext("mishka_gervaz", "Loading…")}>{@retry_label}</.working>
        </button>
      </div>
    </div>
    """
  end

  @doc """
  Render a date range: the two date inputs side by side with an arrow between them, each at least
  140px wide. In a space narrower than both, the second input moves to the next line.

  ## Assigns
    * `:class` - Container CSS class (default: "flex flex-wrap items-center gap-2")
    * `:separator_class` - The arrow's CSS class (default: "text-[11px] font-semibold text-[#bcb9b2]")
    * `:from_input` - Pre-rendered from date input
    * `:to_input` - Pre-rendered to date input
  """
  @impl true
  def date_range_container(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> "flex flex-wrap items-center gap-2" end)
      |> assign_new(:separator_class, fn ->
        "text-[11px] font-semibold text-[#bcb9b2] rtl:rotate-180"
      end)

    ~H"""
    <div class={@class}>
      <div class="min-w-[140px] flex-1">{@from_input}</div>
      <span class={@separator_class} aria-hidden="true">&rarr;</span>
      <div class="min-w-[140px] flex-1">{@to_input}</div>
    </div>
    """
  end

  attr :variant, :atom, default: :default
  attr :external, :boolean, default: false

  @impl true
  def nav_link(assigns) do
    variant = assigns[:variant] || :default
    external = assigns[:external] || false

    assigns =
      assigns
      |> assign(:class, assigns[:class] || nav_link_class(variant))
      |> assign(:icon, assigns[:icon] || nav_link_icon(variant))
      |> assign(:external, external)

    if external do
      ~H"""
      <a href={@navigate} target="_blank" rel="noopener noreferrer" class={@class} title={@label}>
        <.render_icon :if={@icon} name={@icon} class="size-4" />
        <span :if={@label not in [nil, ""]} class="lbl">{@label}</span>
      </a>
      """
    else
      ~H"""
      <.link navigate={@navigate} class={@class} title={@label}>
        <.render_icon :if={@icon} name={@icon} class="size-4" />
        <span :if={@label not in [nil, ""]} class="lbl">{@label}</span>
      </.link>
      """
    end
  end

  @impl true
  def table(assigns) do
    ~H"""
    <div class="overflow-x-auto">
      <table class="w-full text-sm text-start">
        {render_slot(@inner_block)}
      </table>
    </div>
    """
  end

  @impl true
  def table_header(assigns) do
    ~H"""
    <thead class="text-xs text-[#3a382f] uppercase bg-[#faf9f6]">
      <tr>
        {render_slot(@inner_block)}
      </tr>
    </thead>
    """
  end

  @impl true
  def th(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> "px-6 py-3" end)
      |> assign_new(:sortable, fn -> false end)
      |> assign_new(:field, fn -> nil end)
      |> assign_new(:target, fn -> nil end)

    ~H"""
    <th
      class={[@class, @sortable && "cursor-pointer hover:bg-[#f7f6f3] select-none"]}
      phx-click={@sortable && "sort"}
      phx-value-field={@sortable && @field}
      phx-target={@sortable && @target}
    >
      {render_slot(@inner_block)}
    </th>
    """
  end

  @impl true
  def tr(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> "border-b border-[#f0efea] bg-white hover:bg-[#f7f6f3]" end)

    ~H"""
    <tr id={@id} class={@class}>
      {render_slot(@inner_block)}
    </tr>
    """
  end

  @impl true
  def td(assigns) do
    assigns = assign_new(assigns, :class, fn -> "px-6 py-4" end)

    ~H"""
    <td class={@class}>
      {render_slot(@inner_block)}
    </td>
    """
  end

  @doc """
  Render a dropdown menu: a 30px trigger that shows and hides the menu below it.

  The menu is a native popover (`popover="auto"`, opened by the trigger's `popovertarget`), so it is
  drawn in the browser's top layer: no ancestor's `overflow`, such as the table's scrolling frame or
  a card, clips it, and nothing in the page is drawn over it. CSS anchor positioning places it below
  the trigger, its end edge on the trigger's, and above it when the space below is short; a browser
  without anchor positioning centres it on the screen. It comes right after the trigger in the
  page, so Tab moves from the trigger into its items. A click outside it or Escape hides it, as the
  popover does itself, and so does a click on one of its items, through the trigger's
  `phx-click-away`.

  The keys of a menu work in it (the colocated `.MenuKeys` hook): it opens with the focus on its first
  item, Down and Up move through its items and round its ends, Home and End go to the first and the
  last, and Down on the trigger opens it. An adapter that draws a popover menu of its own, with its
  trigger's id the menu's and `-trigger`, gets them with `phx-hook={Tailwind.menu_hook()}` on the menu.

  A custom adapter's menu that stays inside the page sets `aria-expanded` on its trigger, `"true"`
  while the menu is shown: a table's sticky Actions cell is then drawn above the rows after it.

  ## Assigns
    * `:icon` - The trigger's icon (default: "hero-ellipsis-vertical")
    * `:inner_block` - The menu's items
  """
  @impl true
  def dropdown(assigns) do
    assigns =
      assigns
      |> assign_new(:icon, fn -> "hero-ellipsis-vertical" end)
      |> assign(:menu_id, "dropdown-#{System.unique_integer([:positive])}")

    ~H"""
    <div class="relative inline-block text-start">
      <button
        id={"#{@menu_id}-trigger"}
        type="button"
        aria-haspopup="menu"
        aria-controls={@menu_id}
        popovertarget={@menu_id}
        style={"anchor-name: --#{@menu_id}"}
        class="grid size-[30px] place-items-center rounded-[8px] text-[#8a877f] transition-colors hover:text-[#3a382f]"
        phx-click-away={
          JS.remove_attribute("popover", to: "##{@menu_id}")
          |> JS.set_attribute({"popover", "auto"}, to: "##{@menu_id}")
        }
      >
        <.render_icon name={@icon} class="size-4" />
      </button>
      <div
        id={@menu_id}
        phx-hook=".MenuKeys"
        popover="auto"
        style={"position-anchor: --#{@menu_id}; position-area: block-end span-inline-start; position-try-fallbacks: flip-block"}
        class="w-[210px] overflow-hidden rounded-[14px] border border-[#ecebe6] bg-white p-1.5 text-inherit shadow-[0_18px_44px_rgba(30,28,24,0.16)] supports-[position-area:block-end]:m-0 supports-[position-area:block-end]:mt-2"
      >
        <div class="flex flex-col gap-0.5">
          {render_slot(@inner_block)}
        </div>
      </div>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".MenuKeys">
        export default {
          mounted() {
            const items = () => [...this.el.querySelectorAll("a[href], button:not([disabled])")]
              .filter((item) => item.getClientRects().length > 0);
            const focus = (item) => item?.focus({ preventScroll: true });

            this.trigger = document.getElementById(`${this.el.id}-trigger`);
            this.down = (e) => {
              if (e.key !== "ArrowDown" || this.el.matches(":popover-open")) return;
              e.preventDefault();
              this.trigger.click();
            };
            this.trigger?.addEventListener("keydown", this.down);

            this.el.addEventListener("toggle", (e) => {
              if (e.target === this.el && e.newState === "open") focus(items()[0]);
            });

            this.el.addEventListener("keydown", (e) => {
              const list = items();
              const at = list.indexOf(document.activeElement);
              const to = {
                ArrowDown: (at + 1) % list.length,
                ArrowUp: (Math.max(at, 0) - 1 + list.length) % list.length,
                Home: 0,
                End: list.length - 1
              }[e.key];
              if (to === undefined || list.length === 0) return;
              e.preventDefault();
              focus(list[to]);
            });
          },
          destroyed() {
            this.trigger?.removeEventListener("keydown", this.down);
          }
        };
      </script>
    </div>
    """
  end

  @doc """
  The name of the hook that gives a popover menu its keys, for the menu an adapter of your own draws:
  `phx-hook={MishkaGervaz.UIAdapters.Tailwind.menu_hook()}`. See `dropdown/1` for what they are.
  """
  @spec menu_hook() :: String.t()
  def menu_hook, do: inspect(__MODULE__) <> ".MenuKeys"

  @doc """
  Render empty cell value (nil/missing data).

  ## Assigns
    * `:text` - Text to show (default: "-")
    * `:class` - CSS class (default: "text-[#a8a5a0]")
  """
  @impl true
  def cell_empty(assigns) do
    assigns =
      assigns
      |> assign_new(:text, fn -> "-" end)
      |> assign_new(:class, fn -> "text-[#a8a5a0]" end)

    ~H"""
    <span class={@class}>{@text}</span>
    """
  end

  @doc """
  Render text cell value.

  ## Assigns
    * `:text` - The text to display
    * `:title` - Optional tooltip (for truncated text)
    * `:class` - CSS class
    * `:dir` - `"ltr"`, `"rtl"` or `"auto"`; left out, a text of printable ASCII with no space
      (an email, a URL, an ID, a slug) reads left to right and anything else follows the page
    * `:suffix` - Optional suffix text (with different styling)
    * `:suffix_class` - CSS class for suffix (default: "text-[#8a877f]")
  """
  @impl true
  def cell_text(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> nil end)
      |> assign_new(:title, fn -> nil end)
      |> assign_new(:suffix, fn -> nil end)
      |> assign_new(:suffix_class, fn -> "text-[#8a877f]" end)
      |> assign(:dir, assigns[:dir] || token_dir(assigns[:text]))

    ~H"""
    <span class={@class} title={@title} dir={@dir}>
      {@text}<span :if={@suffix} class={@suffix_class}>{@suffix}</span>
    </span>
    """
  end

  @doc """
  Render number cell value.

  ## Assigns
    * `:value` - The formatted number string
    * `:prefix` - Prefix (e.g., "$")
    * `:suffix` - Suffix (e.g., "%")
    * `:class` - CSS class (default: "tabular-nums")
  """
  @impl true
  def cell_number(assigns) do
    assigns =
      assigns
      |> assign_new(:prefix, fn -> "" end)
      |> assign_new(:suffix, fn -> "" end)
      |> assign_new(:class, fn -> "tabular-nums" end)

    ~H"""
    <span class={@class}>{@prefix}{@value}{@suffix}</span>
    """
  end

  @doc """
  Render date cell value.

  ## Assigns
    * `:formatted` - The formatted date string
    * `:class` - CSS class
  """
  @impl true
  def cell_date(assigns) do
    assigns = assign_new(assigns, :class, fn -> nil end)

    ~H"""
    <span class={@class}>{@formatted}</span>
    """
  end

  @doc """
  Render datetime cell value.

  ## Assigns
    * `:formatted` - The formatted datetime string
    * `:iso` - ISO 8601 string for datetime attribute
    * `:variant` - :default or :relative
    * `:class` - CSS class
  """
  @impl true
  def cell_datetime(assigns) do
    variant = assigns[:variant] || :default

    assigns =
      assigns
      |> assign_new(:class, fn -> cell_datetime_class(variant) end)
      |> assign_new(:iso, fn -> nil end)

    ~H"""
    <time datetime={@iso} class={@class}>{@formatted}</time>
    """
  end

  @doc """
  Render code/monospace cell value (for UUID, etc.). It always reads left to right.

  ## Assigns
    * `:value` - The value to display
    * `:title` - Optional tooltip (for truncated values)
    * `:class` - CSS class (default: "text-xs font-mono")
  """
  @impl true
  def cell_code(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> "text-xs font-mono" end)
      |> assign_new(:title, fn -> nil end)

    ~H"""
    <code class={@class} title={@title} dir="ltr">{@value}</code>
    """
  end

  @doc """
  Render array/list container.

  ## Assigns
    * `:class` - Container CSS class (default: "flex flex-wrap gap-1")
    * `:badges` - List of pre-rendered badge elements (for badge mode)
    * `:remaining` - Pre-rendered remaining count element
    * `:inner_block` - Slot for array items (alternative to badges)
  """
  @impl true
  def cell_array(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> "flex flex-wrap gap-1" end)
      |> assign_new(:badges, fn -> nil end)
      |> assign_new(:remaining, fn -> nil end)

    ~H"""
    <div class={@class}>
      <%= if @badges do %>
        <%= for badge <- @badges do %>
          {badge}
        <% end %>
        {if @remaining, do: @remaining}
      <% else %>
        {render_slot(@inner_block)}
      <% end %>
    </div>
    """
  end

  @doc """
  Render a list of tags/chips with a `+N` inline expand/collapse toggle.

  Shows `:shown` chips, then a `+N` chip for the `:rest`. Clicking `+N` reveals the rest inline (the
  `+N` swaps to a `- less` collapse handle); clicking it again — or anywhere outside — collapses.
  The toggle is a `Phoenix.LiveView.JS` class swap, so it is never clipped by the table's
  `overflow-x-auto` wrapper.

  ## Assigns
    * `:id` - Stable, unique element id (namespaces the toggle targets)
    * `:shown` - Chips always visible
    * `:rest` - Chips revealed on expand
    * `:more` - Count for the `+N` chip (`0` hides the toggle)
    * `:badge_class` - Chip CSS class
    * `:empty` - Text shown when there are no chips (default `"—"`)

  A chip is a string, or a map for a chip that looks unlike its neighbours:
  `%{label: "AR", class: "…", title: "…"}` — `:class` replaces `:badge_class` for that chip alone,
  `:title` becomes its tooltip, and both may be left out.
  """
  @tags_default_badge "inline-block max-w-full truncate align-middle rounded-[7px] border border-[#d6e3f5] bg-[#eaf1fb] px-2 py-[3px] font-['Space_Grotesk'] text-[10.5px] font-semibold text-[#3a6cb5]"

  @tags_toggle_class "inline-flex cursor-pointer items-center rounded-[7px] border border-[#e4e2f7] bg-[#f2f1fc] px-[9px] py-[3px] text-[10.5px] font-bold text-[#5b57d6] transition-colors hover:bg-[#e9e7fb]"

  @impl true
  def cell_tags(assigns) do
    assigns =
      assigns
      |> assign_new(:shown, fn -> [] end)
      |> assign_new(:rest, fn -> [] end)
      |> assign_new(:more, fn -> 0 end)
      |> assign_new(:badge_class, fn -> nil end)
      |> assign_new(:empty, fn -> nil end)

    assigns =
      assigns
      |> assign(:badge_class, assigns.badge_class || @tags_default_badge)
      |> assign(:toggle_class, @tags_toggle_class)
      |> assign(:empty, assigns.empty || "—")
      |> assign(:any?, assigns.shown != [] or assigns.rest != [])

    ~H"""
    <div
      :if={@any?}
      id={@id}
      class="flex min-w-0 max-w-full flex-wrap items-center gap-[6px]"
      phx-click-away={@more > 0 && tags_collapse(@id)}
    >
      <span
        :for={item <- @shown}
        class={tag_class(item, @badge_class)}
        title={tag_title(item)}
      >{tag_label(item)}</span>
      <span id={@id <> "-rest"} class="hidden [&:not(.hidden)]:contents">
        <span
          :for={item <- @rest}
          class={tag_class(item, @badge_class)}
          title={tag_title(item)}
        >{tag_label(item)}</span>
      </span>
      <button :if={@more > 0} type="button" class={@toggle_class} phx-click={tags_toggle(@id)}>
        <span id={@id <> "-more"}>+{@more}</span>
        <span id={@id <> "-less"} class="hidden">{dgettext("mishka_gervaz", "- less")}</span>
      </button>
    </div>
    <span
      :if={not @any?}
      class="font-['Space_Grotesk'] text-[13px] font-semibold text-[#a8a5a0]"
    >
      {@empty}
    </span>
    """
  end

  defp tag_label(%{label: label}), do: label
  defp tag_label(item), do: item

  defp tag_class(%{class: class}, _badge_class) when is_binary(class), do: class
  defp tag_class(_item, badge_class), do: badge_class

  defp tag_title(%{title: title}), do: title
  defp tag_title(_item), do: nil

  defp tags_toggle(id) do
    JS.toggle_class("hidden", to: "##{id}-rest")
    |> JS.toggle_class("hidden", to: "##{id}-more")
    |> JS.toggle_class("hidden", to: "##{id}-less")
  end

  defp tags_collapse(id) do
    JS.add_class("hidden", to: "##{id}-rest")
    |> JS.add_class("hidden", to: "##{id}-less")
    |> JS.remove_class("hidden", to: "##{id}-more")
  end

  @doc """
  Render an overlapping avatar stack with a `+N` inline expand/collapse toggle.

  The people counterpart to `cell_tags/1`, and it behaves identically: `:shown` faces overlap, then a
  `+N` disc stands for the `:rest`. Clicking `+N` reveals the rest in place (the disc swaps to a `−`
  collapse handle); clicking `−`, or anywhere outside, collapses. The toggle is a pure
  `Phoenix.LiveView.JS` class swap, so it survives the table's `overflow-x-auto` wrapper uncut.

  Each entry is a map, so a caller can hand over whatever it has: `:image` draws a photo, and its
  absence falls back to `:initial` on a tinted disc — `:tint` is the caller's, since the tint usually
  belongs to the page's own palette. `:label` becomes the face's `title`.

  ## Assigns
    * `:id` - Stable, unique element id (namespaces the toggle targets)
    * `:shown` - Entries always visible, `%{image:, initial:, label:, tint:}`
    * `:rest` - Entries revealed on expand, same shape
    * `:more` - Count for the `+N` disc (`0` hides the toggle)
    * `:size` - Disc size class (default `"size-[26px]"`)
    * `:empty` - Text shown when there are no entries (default `"—"`)
  """
  @avatars_face "flex-none rounded-full border-2 border-white bg-[#f4f3ef] object-cover"

  @avatars_more "grid flex-none cursor-pointer place-items-center rounded-full border-2 " <>
                  "border-white bg-[#f2f1ec] text-[10px] font-bold text-[#8a877f] transition-colors " <>
                  "hover:bg-[#e9e7e1]"

  @impl true
  def cell_avatars(assigns) do
    assigns =
      assigns
      |> assign_new(:shown, fn -> [] end)
      |> assign_new(:rest, fn -> [] end)
      |> assign_new(:more, fn -> 0 end)
      |> assign_new(:size, fn -> nil end)
      |> assign_new(:empty, fn -> nil end)

    assigns =
      assigns
      |> assign(:size, assigns.size || "size-[26px]")
      |> assign(:empty, assigns.empty || "—")
      |> assign(:face_class, @avatars_face)
      |> assign(:more_class, @avatars_more)
      |> assign(:any?, assigns.shown != [] or assigns.rest != [])

    ~H"""
    <div
      :if={@any?}
      id={@id}
      class="flex min-w-0 max-w-full items-center -space-x-1.5"
      phx-click-away={@more > 0 && tags_collapse(@id)}
    >
      <.avatar_face :for={entry <- @shown} entry={entry} size={@size} face_class={@face_class} />
      <span id={@id <> "-rest"} class="hidden [&:not(.hidden)]:contents">
        <.avatar_face :for={entry <- @rest} entry={entry} size={@size} face_class={@face_class} />
      </span>
      <button
        :if={@more > 0}
        type="button"
        class={[@more_class, @size]}
        phx-click={tags_toggle(@id)}
      >
        <span id={@id <> "-more"}>+{@more}</span>
        <span id={@id <> "-less"} class="hidden">−</span>
      </button>
    </div>
    <span :if={not @any?} class="text-[12px] font-medium text-[#a8a5a0]">{@empty}</span>
    """
  end

  @doc """
  A two-line cell: a primary line over a quieter secondary one.

  The shape almost every admin row leads with — a name over its slug, a site over its date, a person
  over their role. A resource hands over the two strings and this decides how they look.

  `:title` is the row's headline — the thing you scan a column for — and `:meta` is a supporting pair
  that should not compete with it. A leading `:icon` indents the secondary line under the text rather
  than under the icon, so the two lines read as one block.

  ## Assigns
    * `:primary` - the top line
    * `:secondary` - the line beneath it (omitted when nil or "")
    * `:icon` - icon name shown before the primary line
    * `:copy` - `%{id: , value: }` to trail the secondary line with a copy button
    * `:variant` - `:title` (default) or `:meta`
    * `:empty` - text when there is no primary line at all (default `"—"`)
  """
  @stacked_title "truncate text-[13.5px] font-semibold text-[#17161a]"
  @stacked_title_secondary "truncate font-['Space_Grotesk'] text-[11px] font-medium text-[#a8a5a0]"
  @stacked_meta "truncate text-[12.5px] font-medium text-[#3a382f]"
  @stacked_meta_secondary "truncate text-[11px] font-medium text-[#a8a5a0]"

  @impl true
  def cell_stacked(assigns) do
    assigns =
      assigns
      |> assign_new(:secondary, fn -> nil end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:copy, fn -> nil end)
      |> assign_new(:variant, fn -> :title end)
      |> assign_new(:empty, fn -> nil end)

    title? = assigns.variant != :meta

    assigns =
      assigns
      |> assign(:empty, assigns.empty || "—")
      |> assign(:primary_class, (title? && @stacked_title) || @stacked_meta)
      |> assign(
        :secondary_class,
        (title? && @stacked_title_secondary) || @stacked_meta_secondary
      )
      |> assign(:blank?, assigns.primary in [nil, ""])
      |> assign(:secondary?, assigns.secondary not in [nil, ""])

    ~H"""
    <div :if={!@blank?} class="min-w-0">
      <div class="flex min-w-0 items-center gap-[7px]">
        <.render_icon :if={@icon} name={@icon} class="size-[14px] shrink-0 text-[#a8a5a0]" />
        <span class={@primary_class} title={@primary} dir={token_dir(@primary)}>{@primary}</span>
      </div>

      <div
        :if={@secondary?}
        class={["mt-[2px] flex min-w-0 items-center gap-[5px]", @icon && "ps-[21px]"]}
      >
        <span class={@secondary_class} dir={token_dir(@secondary)}>{@secondary}</span>
        <.copy_button :if={@copy} id={@copy.id} value={@copy.value} label={@copy[:label]} />
      </div>
    </div>
    <span :if={@blank?} class="text-[12px] font-medium text-[#a8a5a0]">{@empty}</span>
    """
  end

  @doc """
  A wrapping row of icon+count markers, optionally followed by chips.

  What a row's numbers collapse into once they stop deserving a column each — comments, versions,
  contributors, words. The row wraps rather than overflowing, so a narrow column costs a second line
  instead of a scrollbar.

  An item may carry its own `:class` to colour a count that means something (drafts pending review),
  and a chip is for the short labels that ride alongside the numbers, such as a language or a version.

  ## Assigns
    * `:items` - `[%{icon:, value:, label:, class:}]`; `:label` becomes the marker's `title`
    * `:chips` - `[%{text:, class:}]` rendered after the counts
    * `:empty` - text when there is nothing at all (default `"—"`)
  """
  @stats_row "flex flex-wrap items-center gap-x-[11px] gap-y-1.5 text-[11.5px] font-semibold text-[#8a877f]"
  @stats_chip "rounded-[5px] bg-[#f4f3ee] px-[6px] py-[2px] text-[10px] font-bold uppercase tracking-[0.04em] text-[#6d6a63]"

  @impl true
  def cell_stats(assigns) do
    assigns =
      assigns
      |> assign_new(:items, fn -> [] end)
      |> assign_new(:chips, fn -> [] end)
      |> assign_new(:empty, fn -> nil end)

    assigns =
      assigns
      |> assign(:empty, assigns.empty || "—")
      |> assign(:row_class, @stats_row)
      |> assign(:chip_class, @stats_chip)
      |> assign(:any?, assigns.items != [] or assigns.chips != [])

    ~H"""
    <div :if={@any?} class={@row_class}>
      <span
        :for={item <- @items}
        class={["inline-flex items-center gap-[5px]", item[:class]]}
        title={item[:label]}
      >
        <.render_icon
          :if={item[:icon]}
          name={item.icon}
          class={["size-[13px]", item[:class] || "text-[#c3c0b8]"]}
        />
        {item.value}
      </span>

      <span :for={chip <- @chips} class={[@chip_class, chip[:class]]} title={chip[:label]}>
        {chip.text}
      </span>
    </div>
    <span :if={!@any?} class="text-[12px] font-medium text-[#a8a5a0]">{@empty}</span>
    """
  end

  attr :entry, :map, required: true
  attr :size, :string, required: true
  attr :face_class, :string, required: true

  defp avatar_face(assigns) do
    ~H"""
    <img
      :if={@entry[:image]}
      src={@entry[:image]}
      alt={@entry[:label]}
      title={@entry[:label]}
      class={[@face_class, @size, "overflow-hidden text-transparent"]}
    />
    <div
      :if={is_nil(@entry[:image])}
      title={@entry[:label]}
      class={["grid place-items-center", @face_class, @size, @entry[:tint]]}
    >
      <span class="text-[10px] font-bold">{@entry[:initial]}</span>
    </div>
    """
  end

  @doc """
  Render filter reset/clear button.

  ## Assigns
    * `:label` - Button label text
    * `:class` - CSS class
  """
  @impl true
  def filter_reset_button(assigns) do
    assigns =
      assigns
      |> assign_new(:label, fn -> dgettext("mishka_gervaz", "Clear filters") end)
      |> assign_new(:class, fn -> "text-sm text-[#8a877f] hover:text-[#3a382f] underline" end)

    ~H"""
    <button type="reset" name="reset" class={@class}>
      {@label}
    </button>
    """
  end

  @doc """
  Render a `:tabs` filter as a group of radio inputs, one per option, drawn as underlined tabs or, with
  `style: :segments`, as segments. An option's count stands beside it, and a small placeholder while
  the counts are read, when the group is marked `aria-busy`.

  ## Assigns
    Those `MishkaGervaz.Table.Types.Filter.Tabs.render_input/3` hands every adapter.
  """
  @impl true
  def filter_tabs(assigns) do
    ~H"""
    <fieldset
      id={@id}
      data-role="gervaz-tabs-filter"
      data-style={@style}
      aria-busy={@counting? && "true"}
      class={filter_tabs_class(@style)}
    >
      <legend class="sr-only">{@label}</legend>
      <label
        :for={option <- @options}
        id={option.id}
        data-role="gervaz-tabs-option"
        class={filter_tab_class(@style)}
      >
        <input
          type="radio"
          name={@name}
          value={option.value}
          checked={option.picked?}
          class="sr-only"
        />
        <span>{option.label}</span>
        <span
          :if={option.count}
          data-role="gervaz-filter-count"
          class="rounded-full bg-[#f1f0ec] px-1.5 text-[10.5px] font-semibold tabular-nums text-[#8a877f]"
        >
          {option.count}
        </span>
        <span
          :if={@counting?}
          aria-hidden="true"
          data-role="gervaz-filter-count-loading"
          class="h-[14px] w-4 animate-pulse rounded-full bg-[#f1f0ec]"
        />
      </label>
    </fieldset>
    """
  end

  defp filter_tabs_class(:segments),
    do:
      "m-0 inline-flex min-w-0 flex-wrap items-center gap-[3px] rounded-[11px] border border-[#ecebe6] bg-[#f6f5f2] p-[3px]"

  defp filter_tabs_class(_tabs),
    do: "m-0 flex min-w-0 flex-wrap items-end gap-1 border-0 border-b border-[#ecebe6] p-0"

  defp filter_tab_class(:segments),
    do:
      "inline-flex h-[34px] cursor-pointer items-center gap-1.5 rounded-[8px] px-3 text-[12px] font-semibold text-[#8a877f] transition-colors hover:text-[#3a382f] has-checked:bg-white has-checked:text-[#3a382f] has-checked:shadow-[0_1px_2px_rgba(30,28,24,0.08)] has-focus-visible:ring-2 has-focus-visible:ring-[#c3c1f0]"

  defp filter_tab_class(_tabs),
    do:
      "-mb-px inline-flex cursor-pointer items-center gap-1.5 border-b-2 border-transparent px-3 py-2 text-[12.5px] font-semibold text-[#8a877f] transition-colors hover:text-[#3a382f] has-checked:border-[#5b57d6] has-checked:text-[#3a382f] has-focus-visible:ring-2 has-focus-visible:ring-[#c3c1f0]"

  @doc """
  Render archive status toggle.

  ## Assigns
    * `:archive_status` - Current status (:active or :archived)
    * `:myself` - LiveComponent target
    * `:active_label` - Label for active option
    * `:archived_label` - Label for archived option
    * `:status_label` - Label prefix
  """
  @impl true
  def archive_toggle(assigns) do
    assigns =
      assigns
      |> assign_new(:table_id, fn -> "archive" end)
      |> assign_new(:active_label, fn -> dgettext("mishka_gervaz", "Active") end)
      |> assign_new(:archived_label, fn -> dgettext("mishka_gervaz", "Archived") end)

    ~H"""
    <div class="flex rounded-[10px] border border-[#ecebe6] bg-[#f6f5f2] p-[3px]">
      <button
        :for={{label, value} <- [{@active_label, "active"}, {@archived_label, "archived"}]}
        type="button"
        phx-click="archive_filter"
        phx-value-status={value}
        phx-target={@myself}
        class={[
          "cursor-pointer rounded-[8px] px-[15px] py-[7px] text-[12px] font-semibold transition-colors",
          (to_string(@archive_status) == value &&
             "bg-white text-[#17161a] shadow-[0_1px_2px_rgba(30,28,24,0.06)]") ||
            "text-[#8a877f] hover:text-[#3a382f]"
        ]}
      >
        {label}
      </button>
    </div>
    """
  end

  @doc """
  Render bulk actions bar container.

  ## Assigns
    * `:select_all` - Whether all are selected
    * `:selected_count` - Number of selected items
    * `:excluded_count` - Number of excluded items
    * `:inner_block` - Slot for action buttons
  """
  @impl true
  def bulk_action_bar(assigns) do
    assigns =
      assigns
      |> assign_new(:id, fn -> nil end)
      |> assign_new(:all_selected_label, fn -> dgettext("mishka_gervaz", "All selected") end)
      |> assign_new(:all_except_label, fn ->
        dgettext("mishka_gervaz", "All except %{count} selected", count: assigns[:excluded_count])
      end)
      |> assign_new(:selected_label, fn ->
        dgettext("mishka_gervaz", "%{count} selected", count: assigns[:selected_count])
      end)
      |> assign_new(:clear_label, fn -> dgettext("mishka_gervaz", "Clear selection") end)
      |> assign_new(:class, fn ->
        "mb-[14px] flex flex-wrap items-center gap-[14px] rounded-[14px] border border-[#d9dcf5] bg-[#eef1fc] px-4 py-3"
      end)

    ~H"""
    <div class={@class}>
      <span class="text-[12.5px] font-bold text-[#3a3f8f]">
        <%= cond do %>
          <% @select_all and @excluded_count == 0 -> %>
            {@all_selected_label}
          <% @select_all and @excluded_count > 0 -> %>
            {String.replace(@all_except_label, "%{count}", to_string(@excluded_count))}
          <% true -> %>
            {String.replace(@selected_label, "%{count}", to_string(@selected_count))}
        <% end %>
      </span>
      <div class="flex flex-wrap items-center gap-2">
        {render_slot(@inner_block)}
      </div>
      <button
        type="button"
        phx-click={clear_selection_js(@myself, @id)}
        class="ms-auto text-[12px] font-semibold text-[#6d6a99] transition-colors hover:text-[#3a3f8f]"
      >
        {@clear_label}
      </button>
    </div>
    """
  end

  @doc """
  Render individual bulk action button.

  ## Assigns
    * `:action` - The action map
    * `:myself` - LiveComponent target
    * `:count` - The number of rows the action runs on, or `nil` when the table cannot tell.
      The `%{count}` placeholder in the action's `confirm` becomes this number.

  A `confirm` that is a question (a keyword list, see `MishkaGervaz.Question`) makes the press send
  `"ask"` with the action, and the table asks it in its question window before the action runs.
  While the event runs the button takes no pointer and reads its `ui` `loading_label` (default
  "Working…") beside a spinner (see `working/1`).
  """
  @impl true
  def bulk_action_button(assigns) do
    action = assigns.action
    {variant, glyph} = bulk_variant(action)

    assigns =
      assigns
      |> assign(:glyph, glyph)
      |> assign(:hero_icon, action.ui && action.ui.icon)
      |> assign(
        :label,
        resolve_ui_label(action) || translate_text(Phoenix.Naming.humanize(action.name))
      )
      |> assign(
        :loading_label,
        resolve_label(action.ui && action.ui[:loading_label]) ||
          dgettext("mishka_gervaz", "Working…")
      )
      |> assign(:confirm, resolve_bulk_confirm(action.confirm, assigns[:count]))
      |> assign(:ask?, MishkaGervaz.Question.question?(action.confirm))
      |> assign(:btn_class, (action.ui && action.ui.class) || bulk_button_class(variant))
      |> assign(:working_class, @working_class)

    ~H"""
    <button
      type="button"
      phx-click={(@ask? && "ask") || "bulk_action"}
      phx-value-ask={@ask? && "bulk_action"}
      phx-value-question={@ask? && @action.name}
      phx-value-scope={@ask? && "bulk"}
      phx-value-action={@action.name}
      phx-target={@myself}
      class={[@btn_class, @working_class]}
      data-confirm={@confirm}
    >
      <.working label={@loading_label}>
        <.bulk_glyph :if={@glyph} glyph={@glyph} />
        <.render_icon :if={is_nil(@glyph) and @hero_icon} name={@hero_icon} class="size-[14px]" />
        {@label}
      </.working>
    </button>
    """
  end

  @bulk_btn_base "inline-flex h-[34px] items-center gap-1.5 rounded-[9px] border px-[13px] text-[12px] font-semibold transition-colors [&_svg]:size-[14px]"

  defp bulk_variant(action) do
    case bulk_kind(action) do
      :destroy -> {:neutral, :archive}
      :unarchive -> {:success, :unarchive}
      :permanent_destroy -> {:danger, :trash}
      :activate -> {:success, :check}
      _ -> {:primary, nil}
    end
  end

  @bulk_kinds [:destroy, :unarchive, :permanent_destroy, :activate]
  defp bulk_kind(%{type: t}) when t in @bulk_kinds, do: t
  defp bulk_kind(%{handler: {_scope, kind}}) when kind in @bulk_kinds, do: kind
  defp bulk_kind(%{handler: h}) when h in @bulk_kinds, do: h
  defp bulk_kind(%{name: :archive}), do: :destroy
  defp bulk_kind(%{name: n}) when n in @bulk_kinds, do: n
  defp bulk_kind(_action), do: nil

  defp bulk_button_class(:success),
    do: @bulk_btn_base <> " border-[#cfe6d8] bg-white text-[#177a53] hover:bg-[#eefaf2]"

  defp bulk_button_class(:primary),
    do: @bulk_btn_base <> " border-[#dcdbf5] bg-white text-[#4f4bcc] hover:bg-[#f2f1fc]"

  defp bulk_button_class(:danger),
    do: @bulk_btn_base <> " border-[#f0dcd8] bg-[#fdf3f1] text-[#c0473d] hover:bg-[#fbe9e7]"

  defp bulk_button_class(_neutral),
    do: @bulk_btn_base <> " border-[#e6e4de] bg-white text-[#5c5a54] hover:bg-[#f7f6f3]"

  attr :glyph, :atom, required: true

  defp bulk_glyph(%{glyph: :archive} = assigns) do
    ~H"""
    <svg
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      stroke-width="1.9"
      stroke-linecap="round"
      stroke-linejoin="round"
    >
      <rect x="3" y="4" width="18" height="4" rx="1" />
      <path d="M5 8v11a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1V8" />
      <path d="M10 12h4" />
    </svg>
    """
  end

  defp bulk_glyph(%{glyph: :unarchive} = assigns) do
    ~H"""
    <svg
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      stroke-width="1.9"
      stroke-linecap="round"
      stroke-linejoin="round"
    >
      <rect x="3" y="4" width="18" height="4" rx="1" />
      <path d="M5 8v11a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1V8" />
      <path d="M12 18v-6M9.5 14.5 12 12l2.5 2.5" />
    </svg>
    """
  end

  defp bulk_glyph(%{glyph: :trash} = assigns) do
    ~H"""
    <svg
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      stroke-width="1.9"
      stroke-linecap="round"
      stroke-linejoin="round"
    >
      <path d="M4 7h16M9 7V5h6v2M6 7l1 13h10l1-13" />
    </svg>
    """
  end

  defp bulk_glyph(%{glyph: :check} = assigns) do
    ~H"""
    <svg
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      stroke-width="2"
      stroke-linecap="round"
      stroke-linejoin="round"
    >
      <path d="M20 6 9 17l-5-5" />
    </svg>
    """
  end

  @doc """
  Render pagination container with page info.

  ## Assigns
    * `:page` - Current page
    * `:total_pages` - Total pages
    * `:total_count` - Total record count
    * `:show_total` - Whether to show total info
    * `:page_info_format` - The page info message, untranslated: it is translated here with
      `%{page}`, `%{total}` and `%{count}` as its bindings
    * `:inner_block` - Slot for pagination buttons
  """
  @pagination_nav "h-9 rounded-[9px] border border-[#ecebe6] bg-white px-3.5 text-[12px] " <>
                    "font-semibold text-[#6d6a63] transition-colors hover:bg-[#f7f6f3] " <>
                    "disabled:cursor-default disabled:bg-[#f6f5f2] disabled:text-[#c3c0b8]"

  @pagination_page "h-9 min-w-9 rounded-[9px] border px-2.5 text-[12px] font-bold transition-colors"

  @impl true
  def pagination_container(assigns) do
    assigns =
      assigns
      |> assign_new(:show_total, fn -> true end)
      |> assign_new(:page_info_format, fn ->
        dgettext_noop("mishka_gervaz", "Page %{page} of %{total}")
      end)

    ~H"""
    <div class="mt-5 flex flex-wrap items-center justify-center gap-2">
      {render_slot(@inner_block)}
    </div>
    <div :if={@show_total} class="mt-2 text-center text-[12px] font-semibold text-[#a8a5a0]">
      {format_page_info(@page_info_format, @page, @total_pages, @total_count)}
    </div>
    """
  end

  @doc """
  Render pagination nav button (prev/next/first/last).

  ## Assigns
    * `:label` - Button label
    * `:disabled` - Whether button is disabled
    * `:event` - Event name to trigger
    * `:page` - Page value (for go_to_page)
    * `:myself` - LiveComponent target
  """
  @impl true
  def pagination_nav_button(assigns) do
    assigns =
      assigns
      |> assign_new(:disabled, fn -> false end)
      |> assign_new(:page, fn -> nil end)
      |> assign_new(:class, fn -> @pagination_nav end)

    ~H"""
    <button
      type="button"
      phx-click={@event}
      phx-value-page={@page}
      phx-target={@myself}
      disabled={@disabled}
      class={[@class, working_class()]}
    >
      <.working>{@label}</.working>
    </button>
    """
  end

  @doc """
  Render pagination page number button.

  ## Assigns
    * `:page_num` - Page number to display
    * `:current_page` - Currently active page
    * `:disabled` - Whether button is disabled
    * `:myself` - LiveComponent target
  """
  @impl true
  def pagination_page_button(assigns) do
    assigns =
      assigns
      |> assign_new(:disabled, fn -> false end)

    assigns =
      assigns
      |> assign(:is_active, assigns.page_num == assigns.current_page)
      |> assign(:page_class, @pagination_page)

    ~H"""
    <button
      type="button"
      phx-click="go_to_page"
      phx-value-page={@page_num}
      phx-target={@myself}
      disabled={@disabled}
      class={[
        @page_class,
        (@is_active && "border-[#dcdbf5] bg-[#f2f1fc] text-[#4f4bcc]") ||
          "border-[#ecebe6] bg-white text-[#6d6a63] hover:bg-[#f7f6f3]",
        working_class()
      ]}
    >
      <.working>{@page_num}</.working>
    </button>
    """
  end

  @doc """
  Render a loading state.

  This is an optional function that templates can use for customizable loading UI.
  Supports `:spinner` (default), `:skeleton`, and `:dots` types.

  ## Assigns

    * `:type` - Loading type: `:initial`, `:reset`, `:more` (default: `:initial`)
    * `:style` - Loading style: `:spinner`, `:skeleton`, `:dots` (default: `:spinner`)
    * `:text` - Optional loading text
    * `:class` - Additional CSS classes

  ## Examples

      <.loading type={:initial} />
      <.loading type={:reset} style={:skeleton} />
  """
  def loading(assigns) do
    assigns =
      assigns
      |> assign_new(:type, fn -> :initial end)
      |> assign_new(:style, fn -> :spinner end)
      |> assign_new(:text, fn -> nil end)
      |> assign_new(:class, fn -> nil end)

    case assigns.style do
      :skeleton -> render_skeleton_loading(assigns)
      :dots -> render_dots_loading(assigns)
      _ -> render_spinner_loading(assigns)
    end
  end

  @doc """
  Render loading state.

  ## Assigns
    * `:type` - Loading type (:initial, :reset, :more)
    * `:text` - Loading text
    * `:style` - Style (:spinner, :skeleton, :dots)
  """
  @impl true
  def loading_state(assigns) do
    assigns =
      assigns
      |> assign_new(:type, fn -> :initial end)
      |> assign_new(:style, fn -> :spinner end)
      |> assign_new(:text, fn -> dgettext("mishka_gervaz", "Loading...") end)
      |> assign_new(:class, fn -> nil end)

    case assigns.style do
      :skeleton -> render_skeleton_loading(assigns)
      :dots -> render_dots_loading(assigns)
      _ -> render_spinner_loading(assigns)
    end
  end

  @doc """
  Placeholder rows, or a placeholder block, that stand where content goes while it loads and hold
  its room, so the page does not shrink and grow again: a table's rows while it reads with none to
  show, a card's body while its `assign_async` read runs. Its bars pulse; it is marked busy, and a
  screen reader hears its `text`.

  ## Assigns
    * `:type` - `:rows` (the default), rows the height of a table row, or `:block`, one box
    * `:rows` - how many rows (default 5); draw as many as the content will likely show, such as
      the rows shown before a reload
    * `:row_class` - replaces a row's height and rule (`h-[49px] border-b border-[#f4f3ee]`), for
      rows taller than a table's
    * `:lines` - how many lines a block draws (default 3)
    * `:class` - extra classes of the whole, such as a block's height (`h-[180px]`)
    * `:text` - what a screen reader hears (default "Loading...")

  ## Example

      <.async_result :let={orders} assign={@orders}>
        <:loading>
          <MishkaGervaz.UIAdapters.Tailwind.skeleton rows={@orders_shown || 5} />
        </:loading>
        ...
      </.async_result>
  """
  @impl true
  def skeleton(assigns) do
    assigns =
      assigns
      |> assign_new(:type, fn -> :rows end)
      |> assign_new(:rows, fn -> 5 end)
      |> assign_new(:row_class, fn -> "h-[49px] border-b border-[#f4f3ee] last:border-b-0" end)
      |> assign_new(:lines, fn -> 3 end)
      |> assign_new(:class, fn -> nil end)
      |> assign_new(:text, fn -> nil end)

    assigns =
      assigns
      |> assign(:text, assigns.text || dgettext("mishka_gervaz", "Loading..."))
      |> assign(
        :widths,
        skeleton_widths(if(assigns.type == :block, do: assigns.lines, else: assigns.rows))
      )

    ~H"""
    <div
      data-role="gervaz-skeleton"
      data-type={@type}
      data-rows={@type == :rows && @rows}
      aria-busy="true"
      class={[
        @type == :block &&
          "flex flex-col gap-3 rounded-[14px] border border-[#ecebe6] bg-white p-5",
        @class
      ]}
    >
      <span class="sr-only">{@text}</span>
      <div
        :for={width <- @widths}
        :if={@type != :block}
        data-role="gervaz-skeleton-row"
        aria-hidden="true"
        class={["flex items-center px-[16px]", @row_class]}
      >
        <span class="block h-3 animate-pulse rounded-full bg-[#efeee9]" style={"width: #{width}"} />
      </div>
      <span
        :for={width <- @widths}
        :if={@type == :block}
        data-role="gervaz-skeleton-line"
        aria-hidden="true"
        class="block h-3 animate-pulse rounded-full bg-[#efeee9]"
        style={"width: #{width}"}
      />
    </div>
    """
  end

  defp skeleton_widths(count) when is_integer(count) and count > 0 do
    ["92%", "78%", "86%", "70%", "96%", "82%"]
    |> Stream.cycle()
    |> Enum.take(count)
  end

  defp skeleton_widths(_count), do: []

  @doc """
  The list/grid switch — one recessed tray with the active view lifted onto a white tile. The single
  switcher every admin page (and every `fallback: __MODULE__` adapter) uses.

  The buttons are inlined here rather than drawn as a child component, and each glyph goes through
  `switcher_icon_class/1` so its name reaches the CSS compiler as a literal.

  ## Assigns
    * `:switchable_templates` - List of template modules
    * `:current_template` - Currently active template module
    * `:myself` - LiveComponent target
  """
  @impl true
  def template_switcher(assigns) do
    ~H"""
    <div
      :if={length(@switchable_templates) > 1}
      class="flex flex-none rounded-[11px] border border-[#ecebe6] bg-[#efeee9] p-[3px]"
    >
      <button
        :for={template <- @switchable_templates}
        type="button"
        phx-click="switch_template"
        phx-value-template={template.name()}
        phx-target={@myself}
        title={template.label()}
        aria-pressed={to_string(@current_template.name() == template.name())}
        class={[
          "grid size-[34px] place-items-center rounded-[9px] transition-colors",
          (@current_template.name() == template.name() &&
             "bg-white text-[#4f4bcc] shadow-[0_1px_2px_rgba(30,28,24,0.06)]") ||
            "text-[#8a877f] hover:text-[#3a382f]"
        ]}
      >
        <span class={switcher_icon_class(template.icon())} />
      </button>
    </div>
    """
  end

  @doc """
  The class that draws a switcher button's glyph, written literally per icon name so the runtime CSS
  compiler emits its mask. Falls back to the raw name for any icon not named here (which the compiler
  only sees if it appears literally elsewhere in the source).
  """
  @spec switcher_icon_class(String.t()) :: String.t()
  def switcher_icon_class("hero-squares-2x2"), do: "hero-squares-2x2 size-4"
  def switcher_icon_class("hero-table-cells"), do: "hero-table-cells size-4"
  def switcher_icon_class("hero-queue-list"), do: "hero-queue-list size-4"
  def switcher_icon_class("hero-bars-3"), do: "hero-bars-3 size-4"
  def switcher_icon_class("hero-photo"), do: "hero-photo size-4"
  def switcher_icon_class("hero-document-text"), do: "hero-document-text size-4"
  def switcher_icon_class(name), do: "#{name} size-4"

  @doc """
  A single switcher button, for the behaviour's `template_switcher_button` callback.
  `template_switcher/1` inlines its own buttons rather than calling this.
  """
  @impl true
  def template_switcher_button(assigns) do
    is_active = assigns.current_template.name() == assigns.template.name()
    assigns = assign(assigns, :is_active, is_active)

    ~H"""
    <button
      type="button"
      phx-click="switch_template"
      phx-value-template={@template.name()}
      phx-target={@myself}
      class={[
        "grid size-[34px] place-items-center rounded-[9px] transition-colors",
        (@is_active && "bg-white text-[#4f4bcc] shadow-[0_1px_2px_rgba(30,28,24,0.06)]") ||
          "text-[#8a877f] hover:text-[#3a382f]"
      ]}
      title={@template.label()}
      aria-pressed={to_string(@is_active)}
    >
      <span class={switcher_icon_class(@template.icon())} />
    </button>
    """
  end

  @impl true
  def form_container(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> "space-y-6" end)
      |> assign_new(:phx_change, fn -> nil end)
      |> assign_new(:phx_submit, fn -> nil end)
      |> assign_new(:phx_target, fn -> nil end)

    ~H"""
    <form
      id={@id}
      phx-change={@phx_change}
      phx-submit={@phx_submit}
      phx-target={@phx_target}
      class={@class}
      novalidate
    >
      {render_slot(@inner_block)}
    </form>
    """
  end

  @doc """
  Render a field wrapper with label, input, error display and help text.

  ## Assigns
    * `:label` - label text above the input
    * `:required` - whether to mark the label required
    * `:field_name` - the input's id, used as the label's `for`; leave it out for a control that is
      not one labelable element, and name the control with `:label_id` instead
    * `:label_id` - the label's own id, for a control that names itself with `aria-labelledby`
    * `:errors` - error messages, rendered below the input; a field in error rings its input red
    * `:error_id` - the id of the error messages' box, which the control names in its
      `aria-describedby`
    * `:group` - true when the control is a group of inputs (a key map, a key list, nested rows,
      cards); its error is said below it and no ring is drawn round the whole group, since each
      input of the group with an error of its own is ringed by itself
    * `:description` - help text, rendered below the errors
    * `:class` - the wrapper's classes (`flex flex-col gap-[7px]`)
    * `:label_class` - the label's classes (`block text-[10.5px] font-bold text-[#8a877f]`); the
      form gives it from a field's `ui` `label_class` or its `theme` `label_class`. An adapter sets
      its own default with `assign_new(assigns, :label_class, fn -> ... end)` before `super/1`,
      and the rest of the wrapper stays the stock one
    * `:description_class` - the help text's classes (`text-[11.5px] font-medium leading-[1.5]
      text-[#8a877f]`)
    * `:error_class` - the classes of its error messages' box, given to `field_error/1` as its
      `:class`; the form gives it from its `theme` `error_class`, and `nil` keeps `field_error/1`'s
  """
  @impl true
  def field_wrapper(assigns) do
    assigns =
      assigns
      |> assign_new(:label, fn -> nil end)
      |> assign_new(:field_name, fn -> nil end)
      |> assign_new(:label_id, fn -> nil end)
      |> assign_new(:required, fn -> false end)
      |> assign_new(:errors, fn -> [] end)
      |> assign_new(:error_id, fn -> nil end)
      |> assign_new(:group, fn -> false end)
      |> assign_new(:description, fn -> nil end)
      |> assign_new(:class, fn -> "flex flex-col gap-[7px]" end)
      |> assign_new(:label_class, fn -> "block text-[10.5px] font-bold text-[#8a877f]" end)
      |> assign_new(:error_class, fn -> nil end)
      |> assign_new(:description_class, fn ->
        "text-[11.5px] font-medium leading-[1.5] text-[#8a877f]"
      end)

    has_errors = assigns.errors != []

    assigns =
      assigns
      |> assign(:has_errors, has_errors)
      |> assign(:ringed, has_errors and not assigns.group)

    ~H"""
    <div class={@class}>
      <label
        :if={@label}
        id={@label_id}
        class={@label_class}
        for={@field_name}
      >
        {@label}
        <span :if={@required} class="ms-0.5 text-[#e5484d]">*</span>
      </label>
      <div
        data-invalid={@has_errors && "true"}
        class={[
          @ringed &&
            "rounded-[11px] ring-1 ring-[#f0dcd8] [&_[data-role=gervaz-input-units]]:border-[#c0392b]!"
        ]}
      >
        {render_slot(@inner_block)}
      </div>
      <.field_error :if={@has_errors} id={@error_id} errors={@errors} {error_class(@error_class)} />
      <p
        :if={@description}
        data-role="gervaz-field-description"
        class={@description_class}
      >
        {@description}
      </p>
    </div>
    """
  end

  @doc """
  A group of fields in a fieldset, under its label and description.

  ## Assigns
    * `:label` - the group's label
    * `:description` - help text under the label
    * `:collapsible` - draw the group as a `<details>` the reader opens and closes by its label
    * `:collapsed` - a collapsible group starts closed
    * `:class` - the fieldset's classes

  The fields sit below the label and description with a gap; a group with neither starts with its
  fields, without one.

  A collapsible group keeps the reader's open or closed choice while the form redraws: its
  `<details>` ignores the server's `open` attribute once mounted (`Phoenix.LiveView.JS.ignore_attributes/1`).

  A collapsible group with no label draws no summary to press (the summary is hidden), so the group
  is opened and closed by something else, such as a button running
  `Phoenix.LiveView.JS.toggle_attribute({"open", ""}, to: "[data-group=name] details")`.
  """
  @impl true
  def field_group(assigns) do
    assigns =
      assigns
      |> assign_new(:label, fn -> nil end)
      |> assign_new(:description, fn -> nil end)
      |> assign_new(:collapsible, fn -> false end)
      |> assign_new(:collapsed, fn -> false end)
      |> assign_new(:class, fn -> "rounded-[16px] border border-[#ecebe6] p-5" end)

    assigns =
      assigns
      |> assign(:label, present(assigns.label))
      |> assign(:description, present(assigns.description))

    ~H"""
    <fieldset class={["min-w-0", @class]}>
      <%= if @collapsible do %>
        <details open={!@collapsed} phx-mounted={JS.ignore_attributes("open")}>
          <summary
            class={[
              "cursor-pointer select-none px-2 text-[13px] font-bold text-[#17161a]",
              !@label && "hidden"
            ]}
            data-role={!@label && "gervaz-group-headless"}
          >
            {@label}
          </summary>
          <p :if={@description} class="mt-1 text-[12px] font-medium text-[#8a877f]">
            {@description}
          </p>
          <div class={[(@label || @description) && "mt-4", "space-y-4"]}>
            {render_slot(@inner_block)}
          </div>
        </details>
      <% else %>
        <legend :if={@label} class="px-2 text-[13px] font-bold text-[#17161a]">
          {@label}
        </legend>
        <p :if={@description} class="mt-1 text-[12px] font-medium text-[#8a877f]">
          {@description}
        </p>
        <div class={[(@label || @description) && "mt-4", "space-y-4"]}>
          {render_slot(@inner_block)}
        </div>
      <% end %>
    </fieldset>
    """
  end

  defp error_class(nil), do: %{}
  defp error_class(class), do: %{class: class}

  defp present(text) when text in [nil, ""], do: nil
  defp present(text), do: text

  @doc """
  The steps of a wizard or tabs form as numbered circles joined by lines.

  ## Assigns
    * `:steps` - each step as `%{name: atom, label: String.t(), status: status}`, with an optional
      `:icon`; `status` is `:pending`, `:active`, `:completed` or `:error`
    * `:current_step` - the name of the step shown, marked `aria-current="step"`
    * `:class` - the `<nav>`'s classes

  A completed step shows a check, a step with an error is drawn in the error colour.

  ## Tabs

  Given `tabs: true`, as a `:tabs` form gives it, the steps are a `tablist` of buttons instead, each
  a `tab` sending `goto_step` with its step's name. Its own assigns:

    * `:id` - the form's id: each tab is `<id>-tab-<step>` and controls the panel `<id>-step-<step>`
    * `:navigable` - the names of the steps the reader may open; the others are disabled
    * `:target` - the form's LiveComponent, which `goto_step` is sent to
    * `:tab_class` - each tab's shape and type (`inline-flex … border-b-2 px-[14px] py-[10px]
      text-[12.5px] font-semibold`); the current tab's underline colour and the others' colours
      stay. An adapter sets it with `assign_new/3` before `super/1`

  The current tab is `aria-selected`; a tab whose step holds an error carries a dot in the error
  colour. The strip, `<id>-tabs`, scrolls sideways when its tabs are wider than it, on a phone say,
  and a small hook scrolls it as the form moves so the current tab is always in view
  (`Phoenix.LiveView.JS` has no command that scrolls an element into view). It scrolls the strip
  alone, never the page.

  The strip's line under the tabs is an inset shadow at its own bottom, and the current tab's
  underline is drawn over it. Every tab stays inside the strip, so the strip never scrolls up and
  down and shows no scrollbar beside its tabs. A `:class` replaces the strip's classes, its line
  among them.
  """
  @impl true
  def step_indicator(%{tabs: true} = assigns) do
    assigns =
      assigns
      |> assign_new(:steps, fn -> [] end)
      |> assign_new(:current_step, fn -> nil end)
      |> assign_new(:navigable, fn -> [] end)
      |> assign_new(:target, fn -> nil end)
      |> assign_new(:class, fn ->
        "flex gap-1 overflow-x-auto shadow-[inset_0_-1px_0_#ecebe6]"
      end)
      |> assign_new(:tab_class, fn ->
        "inline-flex flex-none items-center gap-2 border-b-2 px-[14px] py-[10px] text-[12.5px] font-semibold transition-colors max-[640px]:min-h-11"
      end)

    ~H"""
    <div
      id={"#{@id}-tabs"}
      role="tablist"
      data-role="gervaz-step-tabs"
      class={@class}
      phx-hook=".ShownTab"
    >
      <script :type={Phoenix.LiveView.ColocatedHook} name=".ShownTab">
        export default {
          mounted() {
            this.show();
          },
          updated() {
            this.show();
          },
          show() {
            const tab = this.el.querySelector('[role="tab"][aria-selected="true"]');
            if (!tab || this.el.scrollWidth <= this.el.clientWidth) return;

            const strip = this.el.getBoundingClientRect();
            const shown = tab.getBoundingClientRect();

            if (shown.left < strip.left) this.el.scrollLeft -= strip.left - shown.left;
            else if (shown.right > strip.right) this.el.scrollLeft += shown.right - strip.right;
          }
        }
      </script>
      <button
        :for={step <- @steps}
        type="button"
        role="tab"
        id={"#{@id}-tab-#{step.name}"}
        aria-selected={to_string(step.name == @current_step)}
        aria-controls={"#{@id}-step-#{step.name}"}
        data-step={step.name}
        data-status={step.status}
        disabled={step.name not in @navigable}
        phx-click="goto_step"
        phx-value-step={step.name}
        phx-target={@target}
        class={[
          @tab_class,
          "disabled:cursor-not-allowed disabled:opacity-50",
          if(step.name == @current_step,
            do: "border-[#5b57d6] text-[#1b1a18]",
            else: "border-transparent text-[#8a877f] hover:text-[#1b1a18]"
          )
        ]}
      >
        <.render_icon :if={step[:icon]} name={step.icon} class="size-4" />
        {step.label}
        <span
          :if={step.status == :error}
          data-role="gervaz-step-error"
          class="size-1.5 rounded-full bg-[#c0392b]"
        />
      </button>
    </div>
    """
  end

  def step_indicator(assigns) do
    assigns =
      assigns
      |> assign_new(:steps, fn -> [] end)
      |> assign_new(:current_step, fn -> nil end)
      |> assign_new(:class, fn -> "flex items-center justify-center" end)

    ~H"""
    <nav class={@class} aria-label={dgettext("mishka_gervaz", "Progress")}>
      <ol class="flex flex-wrap items-center justify-center gap-y-2 space-x-2">
        <%= for {step, index} <- Enum.with_index(@steps) do %>
          <li
            class="flex items-center"
            data-step={step.name}
            data-status={step.status}
            aria-current={step.name == @current_step && "step"}
          >
            <div
              :if={index > 0}
              class={[
                "w-8 h-0.5 mx-1",
                step_connector_class(step.status)
              ]}
            />
            <div class="flex flex-col items-center">
              <div class={[
                "flex items-center justify-center w-8 h-8 rounded-full border-2 text-xs font-medium",
                step_circle_class(step.status, step.name == @current_step)
              ]}>
                <%= cond do %>
                  <% step.status == :completed -> %>
                    <.render_icon name="hero-check" class="w-4 h-4" />
                  <% step[:icon] -> %>
                    <.render_icon name={step.icon} class="w-4 h-4" />
                  <% true -> %>
                    {index + 1}
                <% end %>
              </div>
              <span class={[
                "mt-1 text-xs",
                step_label_class(step.status, step.name == @current_step)
              ]}>
                {step.label}
              </span>
            </div>
          </li>
        <% end %>
      </ol>
    </nav>
    """
  end

  @doc """
  The Back and Next buttons of a wizard or tabs form.

  ## Assigns
    * `:can_go_back` - draw Back, which sends `prev_step`
    * `:is_last_step` - draw no Next: the form's own submit button follows on the last step
    * `:can_advance` - Next is enabled
    * `:next_submits` - `true` (the default): Next is the form's submit button. `false`: Next is a
      plain button sending `next_step` to `:phx_target`, as free tabs draw it beside their own
      submit button (`free_next true`), so it opens the next tab and saves nothing
    * `:prev_label`, `:next_label` - the buttons' labels, "Back" and "Next" by default
    * `:next_loading_label` - what Next reads while it runs, "Working…" by default; Back reads
      "Working…" too (see `working/1`)
    * `:phx_target` - the form's LiveComponent, which Back's `prev_step` is sent to; given through
      `MishkaGervaz.Helpers.dynamic_component/1`, it arrives as `:"phx-target"`
    * `:class` - the container's classes

  Next is the form's submit button, so Enter in a field presses it, and the form's `phx-submit`
  moves a step that is not the last one on rather than saving: see
  `MishkaGervaz.Form.Web.Events.StepHandler`.
  """
  @impl true
  def step_navigation(assigns) do
    assigns =
      assigns
      |> assign_new(:can_go_back, fn -> false end)
      |> assign_new(:can_advance, fn -> true end)
      |> assign_new(:is_last_step, fn -> false end)
      |> assign_new(:next_submits, fn -> true end)
      |> assign_new(:prev_label, fn -> dgettext("mishka_gervaz", "Back") end)
      |> assign_new(:next_label, fn -> dgettext("mishka_gervaz", "Next") end)
      |> assign_new(:next_loading_label, fn -> dgettext("mishka_gervaz", "Working…") end)
      |> assign(:working_class, @working_class)
      |> assign(:phx_target, assigns[:"phx-target"] || assigns[:phx_target])
      |> assign_new(:class, fn -> "flex items-center gap-2" end)

    ~H"""
    <div class={@class} data-role="gervaz-step-navigation">
      <button
        :if={@can_go_back}
        type="button"
        data-role="gervaz-step-back"
        phx-click="prev_step"
        phx-target={@phx_target}
        class={[secondary_button_class(), @working_class]}
      >
        <.working label={dgettext("mishka_gervaz", "Working…")}>
          <.render_icon name="hero-arrow-left" class="size-4 rtl:rotate-180" />
          {@prev_label}
        </.working>
      </button>

      <button
        :if={!@is_last_step}
        type={if @next_submits, do: "submit", else: "button"}
        data-role="gervaz-step-next"
        phx-click={!@next_submits && "next_step"}
        phx-target={!@next_submits && @phx_target}
        disabled={!@can_advance}
        class={[primary_button_class(@can_advance), @working_class]}
      >
        <.working label={@next_loading_label}>
          {@next_label}
          <.render_icon name="hero-arrow-right" class="size-4 rtl:rotate-180" />
        </.working>
      </button>
    </div>
    """
  end

  @doc """
  The form's primary button — the same gradient the submit row wears.

  Call it from a template drawing its own navigation, so its primary button matches the submit row.
  """
  @spec primary_button_class(boolean()) :: list()
  def primary_button_class(enabled?) do
    [
      "inline-flex h-[42px] items-center gap-2 rounded-[11px] px-[18px] text-[12.5px] font-bold max-[640px]:h-11",
      "text-white transition-opacity",
      if(enabled?,
        do:
          "bg-[linear-gradient(140deg,#6d69e6,#4f4bcc)] shadow-[0_5px_14px_rgba(79,75,204,0.28)] hover:opacity-95",
        else: "cursor-not-allowed bg-[#c3c0b8]"
      )
    ]
  end

  @doc """
  The bordered companion to `primary_button_class/1` — Back, Cancel, and anything else that sits
  beside the primary action without competing with it.
  """
  @spec secondary_button_class() :: String.t()
  def secondary_button_class do
    "inline-flex h-[42px] items-center gap-[7px] rounded-[11px] border border-[#ecebe6] max-[640px]:h-11 " <>
      "bg-white px-[15px] text-[12.5px] font-semibold text-[#5c5a54] transition-colors " <>
      "hover:bg-[#f7f6f3]"
  end

  @doc """
  The dropzone of a form's upload: a label around the upload's file input that a click opens and a
  drop fills.

  It takes no click and no drop while its files upload (`:busy`), reading "Uploading…", and while
  its form saves, so files are not added twice to work under way.

  ## Assigns
    * `:upload_ref` - the upload's ref, its `phx-drop-target`
    * `:accept`, `:max_entries` - what it takes, said under it
    * `:busy` - its files are uploading
    * `:class` - its classes
  """
  @impl true
  def upload_dropzone(assigns) do
    assigns =
      assigns
      |> assign_new(:accept, fn -> nil end)
      |> assign_new(:max_entries, fn -> 1 end)
      |> assign_new(:busy, fn -> false end)
      |> assign_new(:class, fn ->
        "flex w-full cursor-pointer flex-col items-center justify-center rounded-[14px] border-[1.5px] border-dashed border-[#d9d7d0] bg-[#faf9f6] px-4 py-[34px] text-center transition-colors hover:border-[#5b57d6] hover:bg-[#f7f6fd]"
      end)

    ~H"""
    <%!-- `relative`: the file input inside is `sr-only` (absolute), and with no positioned box around
    it, it stands against the page's body and makes the whole window scroll past its bottom. --%>
    <label
      class={[
        "relative",
        @class,
        "[.phx-submit-loading_&]:pointer-events-none [.phx-submit-loading_&]:cursor-wait [.phx-submit-loading_&]:opacity-60",
        @busy && "pointer-events-none cursor-wait opacity-60"
      ]}
      phx-drop-target={@upload_ref}
      aria-busy={@busy && "true"}
      data-role="gervaz-upload-dropzone"
    >
      <span class="mb-3 grid size-[50px] place-items-center rounded-[14px] bg-[#f2f1fc] text-[#5b57d6]">
        <svg
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          stroke-width="1.8"
          stroke-linecap="round"
          stroke-linejoin="round"
          class="size-6"
        >
          <path d="M12 16V4M8 8l4-4 4 4" />
          <path d="M4 16v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-2" />
        </svg>
      </span>
      <p :if={@busy} class="text-[13.5px] font-semibold text-[#3a382f]">
        {dgettext("mishka_gervaz", "Uploading…")}
      </p>
      <p :if={!@busy} class="text-[13.5px] font-semibold text-[#3a382f]">
        <span class="text-[#4f4bcc]">{dgettext("mishka_gervaz", "Click to upload")}</span>
        {dgettext("mishka_gervaz", "or drag and drop")}
      </p>
      <p :if={@accept} class="mt-[5px] text-[11px] font-medium text-[#a8a5a0]">
        {format_accept(@accept)}
      </p>
      <p :if={@max_entries > 1} class="mt-1 text-[11px] font-medium text-[#a8a5a0]">
        {dngettext("mishka_gervaz", "Up to %{count} file", "Up to %{count} files", @max_entries)}
      </p>
      {render_slot(@inner_block)}
    </label>
    """
  end

  @impl true
  def upload_preview(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn ->
        "flex items-center gap-3 rounded-[12px] border border-[#ecebe6] bg-white p-[10px]"
      end)

    ~H"""
    <div class={@class}>
      <.render_icon name="hero-document" class="size-8 shrink-0 text-[#8a877f]" />
      <div class="min-w-0 flex-1">
        <p class="truncate text-[12.5px] font-semibold text-[#1b1a18]" dir="auto">
          {@entry.client_name}
        </p>
        <p class="font-['Space_Grotesk'] text-[11px] font-medium text-[#8a877f]">
          {format_filesize(@entry.client_size)}
        </p>
      </div>
    </div>
    """
  end

  @doc """
  Upload progress bar: the entry's filename, its percentage, and a track filled to that percentage.

  ## Assigns
    * `:entry` - a `Phoenix.LiveView.UploadEntry`
    * `:class` - wrapper classes (default `"w-full"`)

  The fill width rides an inline `style`, not a Tailwind class, as in `cell_bars/1`: the percentage
  arrives from LiveView's upload state as the bytes land, so there is no literal for Tailwind to
  find.
  """
  @impl true
  def upload_progress(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> "w-full" end)

    ~H"""
    <div class={@class}>
      <div class="mb-1 flex items-center justify-between">
        <span class="truncate text-[11.5px] font-semibold text-[#3a382f]" dir="auto">
          {@entry.client_name}
        </span>
        <span class="font-['Space_Grotesk'] text-[10.5px] font-semibold text-[#8a877f]">
          {@entry.progress}%
        </span>
      </div>
      <div class="h-[5px] w-full overflow-hidden rounded-full bg-[#efeee9]">
        <div
          class="h-full rounded-full bg-[#5b57d6] transition-all duration-300 ease-out"
          style={"width: #{@entry.progress}%"}
        />
      </div>
    </div>
    """
  end

  @doc """
  A switch: a checkbox drawn as a track and a knob, after a hidden `false` so an unticked switch
  still sends the field.

  ## Assigns
    * `:name`, `:id` - the checkbox's attributes
    * `:checked` - the switch is on
    * `:disabled` - the switch cannot be flipped
    * `:note` - text beside the switch, inside its label, so a click on it flips the switch

  The checkbox lies unseen over the whole label, so the switch and its note are one target, at
  least 44 px tall on a touch screen.
  """
  @impl true
  def toggle_input(assigns) do
    assigns =
      assigns
      |> assign_new(:checked, fn -> false end)
      |> assign_new(:disabled, fn -> false end)
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()
      |> assign_new(:note, fn -> nil end)

    ~H"""
    <label class={[
      "relative inline-flex cursor-pointer items-center gap-3 pointer-coarse:min-h-11",
      @disabled && "opacity-50 cursor-not-allowed"
    ]}>
      <input type="hidden" name={@name} value="false" />
      <input
        type="checkbox"
        id={@id}
        name={@name}
        value="true"
        checked={@checked}
        disabled={@disabled}
        class="absolute inset-0 z-[1] m-0 size-full cursor-pointer appearance-none opacity-0 disabled:cursor-not-allowed"
        role="switch"
        aria-checked={to_string(@checked)}
        aria-invalid={@aria_invalid && "true"}
        aria-describedby={@aria_describedby}
      />
      <div class="relative h-6 w-11 flex-none">
        <div class={[
          "h-6 w-11 rounded-full transition-colors duration-200 ease-in-out",
          if(@checked, do: "bg-[#5b57d6]", else: "bg-[#dcdad2]")
        ]} />
        <div class={[
          "absolute left-0.5 top-0.5 size-5 rounded-full bg-white shadow-[0_1px_2px_rgba(30,28,24,0.12)] transition-transform duration-200 ease-in-out",
          if(@checked, do: "translate-x-5", else: "translate-x-0")
        ]} />
      </div>
      <span
        :if={@note}
        data-role="gervaz-toggle-note"
        class="text-[12.5px] font-medium leading-[1.45] text-[#5c5a54]"
      >
        {@note}
      </span>
    </label>
    """
  end

  @impl true
  def range_input(assigns) do
    assigns =
      assigns
      |> assign_new(:min, fn -> 0 end)
      |> assign_new(:max, fn -> 100 end)
      |> assign_new(:step, fn -> 1 end)
      |> assign_new(:class, fn ->
        "h-2 w-full cursor-pointer appearance-none rounded-full bg-[#efeee9] accent-[#5b57d6]"
      end)
      |> assign_new(:show_value, fn -> false end)
      |> assign_new(:disabled, fn -> false end)
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()

    ~H"""
    <div class="flex items-center gap-3">
      <input
        type="range"
        id={@id}
        name={@name}
        value={shown_value(@value)}
        min={@min}
        max={@max}
        step={@step}
        disabled={@disabled}
        aria-invalid={@aria_invalid && "true"}
        aria-describedby={@aria_describedby}
        class={[@class, @disabled && "cursor-not-allowed"]}
      />
      <span
        :if={@show_value}
        class="text-sm font-medium text-[#3a382f] tabular-nums min-w-[3ch] text-end"
      >
        {shown_value(@value)}
      </span>
    </div>
    """
  end

  @impl true
  def textarea(assigns) do
    assigns =
      assigns
      |> assign_new(:placeholder, fn -> nil end)
      |> assign_new(:class, fn -> multiline_class("") end)
      |> assign_new(:rows, fn -> 4 end)
      |> assign_new(:phx_debounce, fn ->
        case Map.fetch(assigns, :"phx-debounce") do
          {:ok, value} -> value
          :error -> 300
        end
      end)
      |> assign_new(:disabled, fn -> false end)
      |> with_error_state()
      |> assign_new(:readonly, fn -> false end)
      |> assign_new(:id, fn -> nil end)
      |> assign_new(:maxlength, fn -> nil end)
      |> assign_new(:required, fn -> false end)
      |> assign(:dir, input_dir(assigns, "auto"))

    ~H"""
    <textarea
      id={@id}
      name={@name}
      placeholder={@placeholder}
      maxlength={@maxlength}
      required={@required}
      aria-invalid={@aria_invalid && "true"}
      aria-describedby={@aria_describedby}
      rows={@rows}
      disabled={@disabled}
      readonly={@readonly}
      dir={@dir}
      class={[@class, (@disabled || @readonly) && disabled_class()]}
      phx-debounce={@phx_debounce}
    >{shown_value(@value)}</textarea>
    """
  end

  @impl true
  def json_editor(assigns) do
    assigns =
      assigns
      |> assign_new(:class, fn -> multiline_class("font-mono ") end)
      |> assign_new(:rows, fn -> 8 end)
      |> assign_new(:disabled, fn -> false end)
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()
      |> assign(:dir, input_dir(assigns, "ltr"))

    ~H"""
    <textarea
      id={@id}
      name={@name}
      rows={@rows}
      disabled={@disabled}
      aria-invalid={@aria_invalid && "true"}
      aria-describedby={@aria_describedby}
      dir={@dir}
      class={[@class, @disabled && disabled_class()]}
      spellcheck="false"
    >{@value}</textarea>
    """
  end

  @impl true
  def nested_fields(assigns) do
    assigns =
      assigns
      |> assign_new(:label, fn -> nil end)
      |> assign_new(:class, fn -> "space-y-4" end)
      |> assign_new(:add_label, fn -> dgettext("mishka_gervaz", "Add item") end)
      |> assign_new(:phx_target, fn -> nil end)
      |> assign_new(:field_path, fn -> nil end)

    ~H"""
    <div class={@class}>
      <div :if={@label} class="flex items-center justify-between">
        <h4 class="text-sm font-semibold text-[#17161a]">{@label}</h4>
      </div>
      <div class="space-y-3">
        {render_slot(@inner_block)}
      </div>
      <button
        type="button"
        phx-click="add_nested"
        phx-target={@phx_target}
        phx-value-path={@field_path}
        class="inline-flex h-9 items-center gap-[7px] rounded-[10px] border border-[#dcdbf5] bg-[#f2f1fc] px-[13px] text-[12px] font-semibold text-[#4f4bcc] transition-colors hover:bg-[#e9e7fb]"
      >
        <.render_icon name="hero-plus" class="w-4 h-4" />
        {@add_label}
      </button>
    </div>
    """
  end

  @impl true
  def array_fields(assigns) do
    assigns =
      assigns
      |> assign_new(:label, fn -> nil end)
      |> assign_new(:class, fn -> "space-y-3" end)
      |> assign_new(:add_label, fn -> dgettext("mishka_gervaz", "Add item") end)
      |> assign_new(:phx_target, fn -> nil end)
      |> assign_new(:field_path, fn -> nil end)

    ~H"""
    <div class={@class}>
      <div :if={@label} class="flex items-center justify-between">
        <h4 class="text-sm font-semibold text-[#17161a]">{@label}</h4>
      </div>
      <div class="space-y-2">
        {render_slot(@inner_block)}
      </div>
      <button
        type="button"
        phx-click="add_array_item"
        phx-target={@phx_target}
        phx-value-path={@field_path}
        class="inline-flex h-9 items-center gap-[7px] rounded-[10px] border border-[#dcdbf5] bg-[#f2f1fc] px-[13px] text-[12px] font-semibold text-[#4f4bcc] transition-colors hover:bg-[#e9e7fb]"
      >
        <.render_icon name="hero-plus" class="w-4 h-4" />
        {@add_label}
      </button>
    </div>
    """
  end

  @doc """
  A list of text inputs with a remove button on each row and an Add button under them.

  Add always sends `add_list_item`, so the server decides from the rows it holds: pressing it blurs
  a row being typed in, which sends that row's change first. The server adds a row, or with the last
  row still empty adds none, and raises `:focus_mark`, a count: the hidden mark named after it puts
  the cursor in the last row, the new one or the empty one kept. At `:max_items` rows Add is
  switched off and says how many the field takes. The button reads `:add_label` alone ("+ Add" by
  default) with no icon of its own, as a nested field's Add does, so a label starting with "+"
  shows one plus.
  """
  @impl true
  def string_list_input(assigns) do
    assigns =
      assigns
      |> assign_new(:items, fn -> [] end)
      |> assign_new(:field_name, fn -> "" end)
      |> assign_new(:add_label, fn -> dgettext("mishka_gervaz", "+ Add") end)
      |> assign_new(:remove_label, fn -> dgettext("mishka_gervaz", "Remove") end)
      |> assign_new(:placeholder, fn -> nil end)
      |> assign_new(:target, fn -> nil end)
      |> assign_new(:table_id, fn -> nil end)
      |> assign_new(:class, fn -> "space-y-2" end)
      |> assign_new(:disabled, fn -> false end)
      |> assign_new(:input_class, fn -> "flex-1 " <> input_class(false) end)
      |> assign_new(:label_id, fn -> nil end)
      |> with_error_state()
      |> assign_new(:max_items, fn -> nil end)
      |> assign_new(:focus_mark, fn -> nil end)
      |> assign(:items_with_index, Enum.with_index(assigns[:items] || []))

    assigns =
      assign(assigns,
        full?: is_integer(assigns.max_items) and length(assigns.items) >= assigns.max_items,
        focus_last: list_focus_last(assigns)
      )

    ~H"""
    <div
      id={"string-list-#{@table_id}-#{@field_name}"}
      class={@class}
      role={@label_id && "group"}
      aria-labelledby={@label_id}
      aria-invalid={@aria_invalid && "true"}
      aria-describedby={@aria_describedby}
    >
      <input type="hidden" name={"form[#{@field_name}][]"} value="" />

      <%= for {item, idx} <- @items_with_index do %>
        <div class="flex items-center gap-2" id={"string-list-#{@table_id}-#{@field_name}-#{idx}"}>
          <input
            type="text"
            dir="auto"
            name={"form[#{@field_name}][]"}
            aria-labelledby={@label_id}
            value={item}
            placeholder={@placeholder}
            disabled={@disabled}
            class={[@input_class, @disabled && disabled_class()]}
          />
          <button
            :if={!@disabled}
            type="button"
            phx-click="remove_list_item"
            phx-value-field={@field_name}
            phx-value-index={idx}
            phx-target={@target}
            class="inline-flex items-center rounded-[8px] p-1.5 text-[#a8a5a0] transition-colors hover:bg-[#fdf4f3] hover:text-[#c0392b]"
            title={@remove_label}
          >
            <.render_icon name="hero-x-mark" class="w-5 h-5" />
          </button>
        </div>
      <% end %>

      <div :if={!@disabled} data-role="gervaz-list-add" class="flex h-11 items-center">
        <button
          type="button"
          phx-click="add_list_item"
          phx-value-field={@field_name}
          phx-target={@target}
          disabled={@full?}
          class="inline-flex h-9 items-center gap-[7px] rounded-[10px] border border-[#dcdbf5] bg-[#f2f1fc] px-[13px] text-[12px] font-semibold text-[#4f4bcc] transition-colors hover:bg-[#e9e7fb] disabled:cursor-not-allowed disabled:opacity-50"
        >
          {@add_label}
        </button>
        <span
          :if={@full?}
          data-role="gervaz-list-full"
          class="ms-3 text-[12px] font-medium text-[#8a877f]"
        >
          {dgettext("mishka_gervaz", "Up to %{count}", count: @max_items)}
        </span>
      </div>

      <span
        :if={@focus_last}
        id={"string-list-#{@table_id}-#{@field_name}-focus-#{@focus_mark}"}
        hidden
        phx-mounted={@focus_last}
      />
    </div>
    """
  end

  # The server answers each Add by raising `:focus_mark`; the mark named after it is new each time,
  # so LiveView mounts it again and the cursor goes to the last row.
  defp list_focus_last(%{focus_mark: mark, items: [_ | _] = items} = assigns)
       when is_integer(mark) do
    JS.focus(
      to: "#string-list-#{assigns.table_id}-#{assigns.field_name}-#{length(items) - 1} input"
    )
  end

  defp list_focus_last(_assigns), do: nil

  @doc """
  One choice drawn as a card per option: a radio input in each card, the option's icon and label,
  and its second line under them. The chosen card is drawn in the accent colour. The radio itself
  lies unseen over its whole card, so the card is what a finger or a pointer presses, and a drawn
  dot shows the choice; the keyboard reaches the radio as before.

  ## Assigns
    * `:name` - the radio inputs' name
    * `:value` - the value chosen, as a string
    * `:options` - maps of `:label`, `:value`, `:description`, `:icon` and `:disabled` (an option
      that is seen but cannot be picked), as `MishkaGervaz.Helpers.choice_options/1` gives them
    * `:id` - the group's id; each radio is `<id>-<index>`
    * `:label_id` - the id of the label naming the group
    * `:disabled` - no option can be picked
    * `:class` - replaces the grid's classes
  """
  @impl true
  def choice_cards(assigns) do
    assigns =
      assigns
      |> assign_new(:value, fn -> nil end)
      |> assign_new(:options, fn -> [] end)
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()
      |> assign_new(:label_id, fn -> nil end)
      |> assign_new(:disabled, fn -> false end)
      |> assign_new(:class, fn -> "grid grid-cols-1 gap-2.5 sm:grid-cols-2" end)

    ~H"""
    <div
      id={@id}
      role="radiogroup"
      aria-labelledby={@label_id}
      aria-invalid={@aria_invalid && "true"}
      aria-describedby={@aria_describedby}
      data-role="gervaz-choice-cards"
      class={@class}
    >
      <label
        :for={{option, index} <- Enum.with_index(@options)}
        data-value={option.value}
        class={[
          "relative flex items-start gap-3 rounded-[13px] border border-[#ecebe6] bg-white p-[13px] transition-colors",
          "has-checked:border-[#5b57d6] has-checked:bg-[#f6f5fe] has-checked:shadow-[0_0_0_3px_rgba(91,87,214,0.1)]",
          "has-focus-visible:border-[#5b57d6]",
          if(@disabled or option[:disabled] == true,
            do: "cursor-not-allowed opacity-60",
            else: "cursor-pointer hover:bg-[#faf9f6]"
          )
        ]}
      >
        <input
          type="radio"
          id={"#{@id}-#{index}"}
          name={@name}
          value={option.value}
          checked={option.value == @value}
          disabled={@disabled or option[:disabled] == true}
          class="peer absolute inset-0 z-[1] m-0 size-full cursor-pointer appearance-none rounded-[13px] opacity-0 disabled:cursor-not-allowed"
        />
        <span
          aria-hidden="true"
          data-role="gervaz-choice-dot"
          class="mt-0.5 grid size-4 flex-none place-items-center rounded-full border-[1.5px] border-[#c2bfb6] bg-white transition-colors peer-checked:border-[#5b57d6] peer-checked:[&>span]:scale-100"
        >
          <span class="size-2 scale-0 rounded-full bg-[#5b57d6] transition-transform duration-150 motion-reduce:transition-none"></span>
        </span>
        <.render_icon
          :if={option.icon}
          name={option.icon}
          class="mt-px size-[18px] flex-none text-[#5b57d6]"
        />
        <span class="min-w-0 flex-1">
          <span class="block text-[13px] font-bold text-[#1b1a18]">{option.label}</span>
          <span
            :if={option.description}
            data-role="gervaz-choice-description"
            class="mt-0.5 block text-[11.5px] font-medium leading-[1.45] text-[#8a877f]"
          >
            {option.description}
          </span>
        </span>
      </label>
    </div>
    """
  end

  @doc """
  One choice drawn as a segmented control: every option a segment of one bar, the chosen one
  raised. Each segment holds a radio input, unseen over the whole segment (the segment is what is
  pressed, 44 px tall on a touch screen) but reached by the keyboard, its icon, its label on one
  line and, smaller, its second line.

  ## Assigns
    Those of `choice_cards/1`; `:class` replaces the bar's classes.
  """
  @impl true
  def segmented_control(assigns) do
    assigns =
      assigns
      |> assign_new(:value, fn -> nil end)
      |> assign_new(:options, fn -> [] end)
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()
      |> assign_new(:label_id, fn -> nil end)
      |> assign_new(:disabled, fn -> false end)
      |> assign_new(:class, fn ->
        "inline-flex max-w-full flex-wrap gap-1 rounded-[12px] border border-[#ecebe6] bg-[#f6f5f2] p-1"
      end)

    ~H"""
    <div
      id={@id}
      role="radiogroup"
      aria-labelledby={@label_id}
      aria-invalid={@aria_invalid && "true"}
      aria-describedby={@aria_describedby}
      data-role="gervaz-segmented-control"
      class={@class}
    >
      <label
        :for={{option, index} <- Enum.with_index(@options)}
        data-value={option.value}
        class={[
          "relative flex min-h-[34px] flex-1 flex-col items-center justify-center rounded-[9px] px-[14px] py-1.5 text-center transition-colors pointer-coarse:min-h-11",
          "has-checked:bg-white has-checked:shadow-[0_1px_3px_rgba(30,28,24,0.12)]",
          "has-focus-visible:ring-2 has-focus-visible:ring-[#c3c1f0]",
          if(@disabled or option[:disabled] == true,
            do: "cursor-not-allowed opacity-60",
            else: "cursor-pointer"
          )
        ]}
      >
        <input
          type="radio"
          id={"#{@id}-#{index}"}
          name={@name}
          value={option.value}
          checked={option.value == @value}
          disabled={@disabled or option[:disabled] == true}
          class="peer absolute inset-0 m-0 size-full cursor-pointer appearance-none rounded-[9px] opacity-0 disabled:cursor-not-allowed"
        />
        <span class="inline-flex items-center gap-1.5 whitespace-nowrap text-[12.5px] font-semibold text-[#8a877f] peer-checked:text-[#1b1a18]">
          <.render_icon :if={option.icon} name={option.icon} class="size-4" />
          {option.label}
        </span>
        <span
          :if={option.description}
          data-role="gervaz-choice-description"
          class="text-[10.5px] font-medium text-[#a8a5a0]"
        >
          {option.description}
        </span>
      </label>
    </div>
    """
  end

  @doc """
  A text input that takes a typed value or one picked from `:options`.

  The input is a combobox over a listbox, as `search_select/1`'s is: it carries `role="combobox"`,
  `aria-haspopup="listbox"` and `aria-expanded`, `"true"` while the list is open, and each option
  is a `role="option"` that says whether it holds the input's value. The chevron a `select/1` draws
  sits at the input's end, so a reader sees there is a list to pick from, and the input keeps room
  for it so typed text never runs under it.

  The list opens and closes with `Phoenix.LiveView.JS` on the client. The `.SearchSelect` hook
  closes it on Escape and Tab out, and moves a highlight through it with ArrowDown and ArrowUp;
  Enter picks the highlighted option, and with none highlighted submits the form as usual, so a
  typed value is never swapped for the first option.

  A typed value that is not one of the options narrows the list to the options whose label or
  value holds it, case aside, and the list shows at most `limit` options (50 by default) with a
  line that says how many more there are, so a long list stays short and is found by typing.
  """
  @impl true
  def combobox(assigns) do
    normalized = normalize_options(assigns[:options] || [])
    {shown, more} = narrowed(normalized, shown_value(assigns[:value]), assigns[:limit] || 50)

    assigns =
      assigns
      |> assign(:options, shown)
      |> assign(:more, more)
      |> assign(:no_match?, shown == [] and normalized != [])
      |> assign_new(:class, fn ->
        "h-[42px] w-full rounded-[11px] border border-[#ecebe6] bg-white px-[13px] text-[12.5px] font-medium text-[#3a382f] outline-none transition-shadow focus:border-[#c3c1f0] focus:shadow-[0_0_0_3px_rgba(91,87,214,0.1)] w-full"
      end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:disabled, fn -> false end)
      |> assign_new(:phx_debounce, fn ->
        case Map.fetch(assigns, :"phx-debounce") do
          {:ok, value} -> value
          :error -> 300
        end
      end)
      |> assign_new(:field_name, fn -> nil end)
      |> assign_new(:target, fn -> nil end)
      |> assign_new(:table_id, fn -> nil end)
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()
      |> assign(
        :dropdown_id,
        "combobox-dropdown-#{assigns[:table_id]}-#{assigns[:field_name] || assigns[:name]}"
      )

    ~H"""
    <div
      class="relative"
      id={"#{@dropdown_id}-box"}
      phx-hook=".SearchSelect"
      data-open={combobox_open(@dropdown_id)}
      data-close={combobox_close(@dropdown_id)}
      phx-click-away={combobox_close(@dropdown_id)}
    >
      <.render_icon
        :if={@icon}
        name={@icon}
        class="absolute start-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#a8a5a0]"
      />
      <input
        type="text"
        id={@id}
        dir={icon_dir(@icon, "auto")}
        name={@name}
        value={shown_value(@value)}
        data-label={shown_value(@value) || ""}
        placeholder={@placeholder}
        disabled={@disabled}
        class={[
          @class,
          "pe-[32px]!",
          @icon && "ps-9 [unicode-bidi:plaintext]",
          @disabled && disabled_class()
        ]}
        phx-debounce={@phx_debounce}
        role="combobox"
        aria-haspopup="listbox"
        aria-controls={@dropdown_id}
        aria-expanded="false"
        aria-invalid={@aria_invalid && "true"}
        aria-describedby={@aria_describedby}
        data-free-text
        phx-click={combobox_open(@dropdown_id)}
        phx-focus={combobox_open(@dropdown_id)}
        phx-keyup={combobox_open(@dropdown_id)}
        autocomplete="off"
      />
      <.select_chevron />
      <div
        id={@dropdown_id}
        data-role="gervaz-relation-list"
        role="listbox"
        aria-labelledby={@id && "#{@id}-label"}
        class="absolute z-50 mt-1 hidden max-h-80 w-full overflow-auto rounded-[11px] border border-[#ecebe6] bg-white shadow-[0_10px_30px_rgba(23,22,26,0.08)]"
      >
        <%= for {{label, value}, index} <- Enum.with_index(@options) do %>
          <button
            type="button"
            id={"#{@dropdown_id}-#{index}"}
            role="option"
            aria-selected={to_string(to_string(shown_value(@value)) == to_string(value))}
            phx-click={
              JS.push("combobox_select",
                value: %{field: to_string(@field_name), value: value},
                target: @target
              )
              |> combobox_close(@dropdown_id)
            }
            class="block w-full px-3 py-2 text-start text-[12.5px] font-medium text-[#3a382f] transition-colors hover:bg-[#f2f1fc] hover:text-[#4f4bcc] data-[active]:bg-[#f2f1fc] data-[active]:text-[#4f4bcc]"
          >
            {label}
          </button>
        <% end %>
        <p
          :if={@more > 0}
          data-role="gervaz-combobox-more"
          class="m-0 px-3 py-2 text-[11.5px] font-medium text-[#8a877f]"
        >
          {dngettext(
            "mishka_gervaz",
            "1 more: type to narrow the list",
            "%{count} more: type to narrow the list",
            @more
          )}
        </p>
        <p
          :if={@no_match?}
          data-role="gervaz-combobox-none"
          class="m-0 px-3 py-2 text-[11.5px] font-medium text-[#8a877f]"
        >
          {dgettext("mishka_gervaz", "Nothing in the list holds it: what you typed is kept.")}
        </p>
      </div>
    </div>
    """
  end

  # The options a typed `value` leaves: all of them while it is empty or one of them, else those
  # whose label or value holds it, case aside; at most `limit`, and how many more there are.
  defp narrowed(options, value, limit) do
    value = to_string(value)
    typed = value |> search_text() |> String.trim()

    kept =
      case typed == "" or List.keymember?(options, value, 1) do
        true -> options
        false -> Enum.filter(options, &holds?(&1, typed))
      end

    {Enum.take(kept, limit), max(length(kept) - limit, 0)}
  end

  defp holds?({label, value}, typed),
    do: label_holds?(label, typed) or label_holds?(value, typed)

  defp calendar(assigns) do
    {day, {hour, minute}} = DateTimeField.shown_parts(assigns[:value], assigns.kind)
    {held_day, held_time} = DateTimeField.parts(assigns[:value])
    {first_day, _time} = DateTimeField.parts(assigns[:min])
    {last_day, _time} = DateTimeField.parts(assigns[:max])
    month = assigns.picker[:month]
    week_start = assigns[:first_day_of_week] || :monday

    assigns =
      assigns
      |> assign_new(:class, fn -> input_class(false) end)
      |> assign_new(:disabled, fn -> false end)
      |> assign_new(:readonly, fn -> false end)
      |> assign_new(:id, fn -> nil end)
      |> with_error_state()
      |> assign_new(:placeholder, fn -> nil end)
      |> assign(
        day: day,
        hour: hour,
        minute: minute,
        month: month,
        today: assigns[:today] || MishkaGervaz.Clock.today(),
        stored:
          if(held_day, do: DateTimeField.value(held_day, held_time, assigns.kind), else: ""),
        days: month && calendar_days(month, week_start),
        weekdays: weekday_names(week_start),
        minutes: minutes(assigns[:step], minute),
        first_day: first_day,
        last_day: last_day,
        off?: assigns[:disabled] == true or assigns[:readonly] == true
      )

    ~H"""
    <div
      class="relative"
      id={"#{@id}-calendar"}
      phx-hook=".SearchSelect"
      data-close={JS.push("picker_close", value: %{field: @field_name}, target: @target)}
      phx-click-away={
        @month && JS.push("picker_close", value: %{field: @field_name}, target: @target)
      }
    >
      <input type="hidden" name={@name} value={@stored} disabled={@disabled} />
      <button
        type="button"
        id={@id}
        aria-haspopup="dialog"
        aria-expanded={to_string(!is_nil(@month))}
        aria-invalid={@aria_invalid && "true"}
        aria-describedby={@aria_describedby}
        disabled={@off?}
        phx-click={JS.push("picker_open", value: %{field: @field_name}, target: @target)}
        class={[
          @class,
          "flex items-center justify-between gap-2 text-start",
          is_nil(@day) && "text-[#a8a5a0]",
          @off? && disabled_class()
        ]}
      >
        <span class="truncate" dir="auto">
          {shown_date(@day, @hour, @minute, @kind) || @placeholder || pick_label(@kind)}
        </span>
        <.render_icon name="hero-calendar-days" class="w-4 h-4 shrink-0 text-[#a8a5a0]" />
      </button>

      <div
        :if={@month}
        data-role="gervaz-relation-list"
        role="dialog"
        aria-label={month_label(@month)}
        class="absolute z-50 mt-1 w-[19.5rem] max-w-full rounded-[14px] border border-[#ecebe6] bg-white p-3 shadow-[0_10px_30px_-12px_rgba(30,28,24,0.25)]"
      >
        <div class="mb-2 flex items-center gap-0.5">
          <button
            :for={
              {step, icon, label} <- [
                {"-12", "hero-chevron-double-left", dgettext("mishka_gervaz", "Previous year")},
                {"-1", "hero-chevron-left", dgettext("mishka_gervaz", "Previous month")}
              ]
            }
            type="button"
            phx-click={
              JS.push("picker_month", value: %{field: @field_name, step: step}, target: @target)
            }
            aria-label={label}
            title={label}
            class="grid size-7 place-items-center rounded-[8px] text-[#8a877f] hover:bg-[#f2f1ec] hover:text-[#3a382f]"
          >
            <.render_icon name={icon} class="w-4 h-4 rtl:rotate-180" />
          </button>
          <span
            id={"#{@id}-month"}
            class="flex-1 text-center text-[13px] font-bold text-[#1b1a18]"
            aria-live="polite"
          >
            {month_label(@month)}
          </span>
          <button
            :for={
              {step, icon, label} <- [
                {"1", "hero-chevron-right", dgettext("mishka_gervaz", "Next month")},
                {"12", "hero-chevron-double-right", dgettext("mishka_gervaz", "Next year")}
              ]
            }
            type="button"
            phx-click={
              JS.push("picker_month", value: %{field: @field_name, step: step}, target: @target)
            }
            aria-label={label}
            title={label}
            class="grid size-7 place-items-center rounded-[8px] text-[#8a877f] hover:bg-[#f2f1ec] hover:text-[#3a382f]"
          >
            <.render_icon name={icon} class="w-4 h-4 rtl:rotate-180" />
          </button>
        </div>

        <div class="grid grid-cols-7 gap-0.5 text-center text-[10.5px] font-bold uppercase text-[#a8a5a0]">
          <span :for={name <- @weekdays}>{name}</span>
        </div>
        <div class="mt-1 grid grid-cols-7 gap-0.5">
          <%= for d <- @days do %>
            <span :if={is_nil(d)}></span>
            <button
              :if={d}
              type="button"
              id={"#{@id}-day-#{Date.to_iso8601(d)}"}
              phx-click={
                JS.push("picker_day",
                  value: %{field: @field_name, date: Date.to_iso8601(d)},
                  target: @target
                )
              }
              aria-pressed={to_string(d == @day)}
              disabled={outside?(d, @first_day, @last_day)}
              class={[
                "h-8 rounded-[8px] text-[12.5px] font-semibold",
                (d == @day && "bg-[#5b57d6] text-white") ||
                  "text-[#3a382f] hover:bg-[#f2f1fc] disabled:cursor-not-allowed disabled:text-[#d4d2cb] disabled:hover:bg-transparent",
                d == @today && d != @day && "ring-1 ring-inset ring-[#c3c1f0]"
              ]}
            >
              {d.day}
            </button>
          <% end %>
        </div>

        <div
          :if={@kind == :datetime}
          class="mt-3 flex items-center gap-1.5 text-[12px] font-semibold text-[#5c5a54]"
        >
          <span class="me-1">{dgettext("mishka_gervaz", "Time")}</span>
          <div
            :for={
              {part, options, now, label} <- [
                {"hour", 0..23, @hour, dgettext("mishka_gervaz", "Hour")},
                {"minute", @minutes, @minute, dgettext("mishka_gervaz", "Minute")}
              ]
            }
            dir="ltr"
            class="relative"
          >
            <select
              id={"#{@id}-#{part}"}
              name={"_gvz_picker[#{@field_name}][#{part}]"}
              phx-change="picker_time"
              phx-target={@target}
              aria-label={label}
              class="h-9 cursor-pointer appearance-none rounded-[9px] border border-[#ecebe6] bg-[#faf9f6] ps-2.5 pe-7 text-[12.5px] font-semibold text-[#1b1a18] outline-none focus:border-[#c3c1f0]"
            >
              <option :for={n <- options} value={n} selected={n == now}>{two_digits(n)}</option>
            </select>
            <.select_chevron class="end-[9px] size-3" />
          </div>
        </div>

        <div class="mt-3 flex items-center justify-between">
          <button
            type="button"
            phx-click={JS.push("picker_clear", value: %{field: @field_name}, target: @target)}
            class="h-8 rounded-[9px] px-2.5 text-[12px] font-semibold text-[#8a877f] hover:bg-[#f2f1ec] hover:text-[#3a382f]"
          >
            {dgettext("mishka_gervaz", "Clear")}
          </button>
          <button
            type="button"
            phx-click={JS.push("picker_close", value: %{field: @field_name}, target: @target)}
            class="h-8 rounded-[9px] bg-[#f2f1fc] px-3 text-[12px] font-semibold text-[#4f4bcc] hover:bg-[#e9e7fb]"
          >
            {dgettext("mishka_gervaz", "Done")}
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp calendar_days(%Date{} = month, week_start) do
    last = Date.end_of_month(month)

    List.duplicate(nil, Date.day_of_week(month, week_start) - 1) ++
      Enum.to_list(Date.range(month, last))
  end

  defp outside?(day, first_day, last_day),
    do:
      (first_day != nil and Date.before?(day, first_day)) or
        (last_day != nil and Date.after?(day, last_day))

  defp minutes(step, minute) when is_integer(step) and step > 1,
    do: Enum.uniq(Enum.sort([minute | Enum.to_list(0..59//step)]))

  defp minutes(_step, _minute), do: Enum.to_list(0..59)

  defp shown_date(nil, _hour, _minute, _kind), do: nil

  defp shown_date(%Date{} = day, _hour, _minute, :date),
    do: "#{two_digits(day.day)} #{month_short(day.month)} #{day.year}"

  defp shown_date(%Date{} = day, hour, minute, :datetime),
    do: "#{shown_date(day, hour, minute, :date)}, #{two_digits(hour)}:#{two_digits(minute)}"

  defp pick_label(:date), do: dgettext("mishka_gervaz", "Pick a date")
  defp pick_label(:datetime), do: dgettext("mishka_gervaz", "Pick a date and time")

  defp month_label(%Date{} = month), do: "#{month_name(month.month)} #{month.year}"

  defp two_digits(n), do: n |> Integer.to_string() |> String.pad_leading(2, "0")

  defp month_name(1), do: dgettext("mishka_gervaz", "January")
  defp month_name(2), do: dgettext("mishka_gervaz", "February")
  defp month_name(3), do: dgettext("mishka_gervaz", "March")
  defp month_name(4), do: dgettext("mishka_gervaz", "April")
  defp month_name(5), do: dgettext("mishka_gervaz", "May")
  defp month_name(6), do: dgettext("mishka_gervaz", "June")
  defp month_name(7), do: dgettext("mishka_gervaz", "July")
  defp month_name(8), do: dgettext("mishka_gervaz", "August")
  defp month_name(9), do: dgettext("mishka_gervaz", "September")
  defp month_name(10), do: dgettext("mishka_gervaz", "October")
  defp month_name(11), do: dgettext("mishka_gervaz", "November")
  defp month_name(12), do: dgettext("mishka_gervaz", "December")

  defp month_short(1), do: dgettext("mishka_gervaz", "Jan")
  defp month_short(2), do: dgettext("mishka_gervaz", "Feb")
  defp month_short(3), do: dgettext("mishka_gervaz", "Mar")
  defp month_short(4), do: dgettext("mishka_gervaz", "Apr")
  defp month_short(5), do: dgettext("mishka_gervaz", "May")
  defp month_short(6), do: dgettext("mishka_gervaz", "Jun")
  defp month_short(7), do: dgettext("mishka_gervaz", "Jul")
  defp month_short(8), do: dgettext("mishka_gervaz", "Aug")
  defp month_short(9), do: dgettext("mishka_gervaz", "Sep")
  defp month_short(10), do: dgettext("mishka_gervaz", "Oct")
  defp month_short(11), do: dgettext("mishka_gervaz", "Nov")
  defp month_short(12), do: dgettext("mishka_gervaz", "Dec")

  defp weekday_names(week_start) do
    names = [
      dgettext("mishka_gervaz", "Mo"),
      dgettext("mishka_gervaz", "Tu"),
      dgettext("mishka_gervaz", "We"),
      dgettext("mishka_gervaz", "Th"),
      dgettext("mishka_gervaz", "Fr"),
      dgettext("mishka_gervaz", "Sa"),
      dgettext("mishka_gervaz", "Su")
    ]

    {head, tail} = Enum.split(names, 7 - Date.day_of_week(~D[2024-01-01], week_start) + 1)
    tail ++ head
  end

  defp combobox_open(dropdown_id) do
    JS.show(to: "##{dropdown_id}")
    |> JS.set_attribute({"aria-expanded", "true"}, to: "[aria-controls='#{dropdown_id}']")
  end

  defp combobox_close(js \\ %JS{}, dropdown_id) do
    js
    |> JS.hide(to: "##{dropdown_id}")
    |> JS.set_attribute({"aria-expanded", "false"}, to: "[aria-controls='#{dropdown_id}']")
  end

  @impl true
  def field_error(assigns) do
    assigns =
      assigns
      |> assign_new(:errors, fn -> [] end)
      |> assign_new(:class, fn -> "mt-1" end)
      |> assign_new(:id, fn -> nil end)

    ~H"""
    <div :if={@errors != []} id={@id} class={@class}>
      <p
        :for={error <- @errors}
        class="flex items-center gap-1 text-[11.5px] font-medium text-[#c0392b]"
      >
        <.render_icon name="hero-exclamation-circle" class="size-4 shrink-0" />
        {error}
      </p>
    </div>
    """
  end

  @impl true
  def upload_file_input(assigns) do
    assigns =
      assigns
      |> assign_new(:busy, fn -> false end)
      |> assign_new(:accept, fn -> nil end)
      |> assign_new(:max_entries, fn -> 1 end)
      |> assign_new(:class, fn ->
        "block w-full text-[12.5px] font-medium text-[#8a877f] " <>
          "file:me-4 file:rounded-[10px] file:border file:border-[#dcdbf5] file:bg-[#f2f1fc] " <>
          "file:px-[13px] file:py-[9px] file:text-[12px] file:font-semibold file:text-[#4f4bcc] " <>
          "hover:file:bg-[#e9e7fb]"
      end)

    ~H"""
    <div class="space-y-2">
      <div
        class={[
          @class,
          "[.phx-submit-loading_&]:pointer-events-none [.phx-submit-loading_&]:opacity-60",
          @busy && "pointer-events-none opacity-60"
        ]}
        aria-busy={@busy && "true"}
      >
        {render_slot(@inner_block)}
      </div>
      <p :if={@accept} class="text-[11px] font-medium text-[#a8a5a0]">
        {dgettext("mishka_gervaz", "Accepted: %{types}", types: format_accept(@accept))}
      </p>
      <p :if={@max_entries > 1} class="text-[11px] font-medium text-[#a8a5a0]">
        {dngettext("mishka_gervaz", "Up to %{count} file", "Up to %{count} files", @max_entries)}
      </p>
    </div>
    """
  end

  @impl true
  def upload_existing_file(assigns) do
    file = assigns[:file] || %{}

    assigns =
      assigns
      |> assign_new(:class, fn ->
        "group flex items-center gap-3 rounded-[12px] border border-[#ecebe6] bg-[#faf9f6] p-3"
      end)
      |> assign_new(:filename, fn ->
        file[:filename] || file[:name] || dgettext("mishka_gervaz", "File")
      end)
      |> assign_new(:url, fn -> file[:url] end)
      |> assign_new(:size, fn -> file[:size] end)
      |> assign_new(:format, fn -> file[:format] end)
      |> assign_new(:is_image, fn -> image_file?(file) end)
      |> assign_new(:phx_target, fn -> nil end)

    ~H"""
    <div class={@class}>
      <div class="size-14 flex-shrink-0 overflow-hidden rounded-[10px] bg-[#f0efea]">
        <%= if @is_image && @url do %>
          <img src={@url} alt={@filename} class="size-full object-cover" />
        <% else %>
          <div class="grid size-full place-items-center">
            <.render_icon name={file_type_icon(@format)} class="size-7 text-[#c3c0b8]" />
          </div>
        <% end %>
      </div>
      <div class="min-w-0 flex-1">
        <p class="truncate text-[13px] font-semibold text-[#17161a]" dir="auto">{@filename}</p>
        <p :if={@size || @format} class="text-[11px] font-medium text-[#a8a5a0]">
          <span :if={@format}>{@format}</span>
          <span :if={@size && @format} class="mx-1">&middot;</span>
          <span :if={@size}>{format_filesize(@size)}</span>
        </p>
      </div>
      <button
        type="button"
        phx-click="delete_existing_file"
        phx-value-upload={@upload_name}
        phx-value-file-id={@file_id}
        phx-target={@phx_target}
        class="flex-shrink-0 rounded-[8px] p-1.5 text-[#a8a5a0] opacity-0 transition-colors hover:bg-[#fdf4f3] hover:text-[#c0392b] group-hover:opacity-100"
        title={dgettext("mishka_gervaz", "Remove file")}
      >
        <.render_icon name="hero-x-mark" class="w-5 h-5" />
      </button>
    </div>
    """
  end

  defp image_file?(%{type: "images"}), do: true
  defp image_file?(%{type: :images}), do: true

  defp image_file?(%{format: fmt}) when is_binary(fmt) do
    String.downcase(fmt) in ~w(jpg jpeg png gif webp svg bmp ico tiff)
  end

  defp image_file?(%{filename: name}) when is_binary(name) do
    ext = name |> Path.extname() |> String.downcase() |> String.trim_leading(".")
    ext in ~w(jpg jpeg png gif webp svg bmp ico tiff)
  end

  defp image_file?(_), do: false

  defp file_type_icon(nil), do: "hero-document"

  defp file_type_icon(fmt) when is_binary(fmt) do
    case String.downcase(fmt) do
      f when f in ~w(pdf) -> "hero-document-text"
      f when f in ~w(mp4 webm mov avi) -> "hero-film"
      f when f in ~w(doc docx txt csv) -> "hero-document-text"
      f when f in ~w(xls xlsx) -> "hero-table-cells"
      f when f in ~w(ppt pptx) -> "hero-presentation-chart-bar"
      _ -> "hero-document"
    end
  end

  defp file_type_icon(_), do: "hero-document"

  defp selected?(value, selected_set), do: to_string(value) in selected_set

  defp checkbox_class(value, selected_set) do
    base = "grid size-4 shrink-0 place-items-center rounded-[5px] border transition-colors"

    if selected?(value, selected_set) do
      "#{base} border-[#5b57d6] bg-[#5b57d6] text-white"
    else
      "#{base} border-[#dcdad2] bg-white"
    end
  end

  # Every pick is in the list while nothing is searched; during a search a pick joins it only when
  # its label holds the text, as the search's own answer holds the picks it found.
  defp searched_picks(selected_options, term) when term in [nil, ""], do: selected_options

  defp searched_picks(selected_options, term) do
    term = search_text(term)
    Enum.filter(selected_options, fn {label, _} -> label_holds?(label, term) end)
  end

  defp label_holds?(label, term), do: String.contains?(search_text(label), term)

  # The options in the order they were loaded, and after them the picks they do not hold: a press
  # moves no row, so a second quick press lands on the row it aims at. The picks lead the list as it
  # opens, because the handler of `"focus"` puts them first.
  # Each picked value with its label, for the chips.
  # What the shut box of a `multi_select/1` without chips says in place of its placeholder.
  defp said_picks(%{show_selected: true}), do: nil
  defp said_picks(%{dropdown_open?: true}), do: nil
  defp said_picks(%{picks: []}), do: nil
  defp said_picks(%{picks: [{label, _value}]}), do: label

  defp said_picks(%{picks: picks}),
    do: dgettext("mishka_gervaz", "%{count} selected", count: length(picks))

  defp named_picks(selected, choices) do
    labels = Map.new(choices, fn {label, value} -> {to_string(value), label} end)
    Enum.map(selected, &{labels[to_string(&1)] || own_name(to_string(&1)) || "—", &1})
  end

  # What a value no option names says by itself: a word a person can read, but nothing for an id. Only
  # the written form of an id is asked about: any word of 16 letters casts to a UUID as its raw bytes.
  defp own_name(""), do: nil

  defp own_name(<<_::binary-size(36)>> = value) do
    case Ash.Type.UUID.cast_input(value, []) do
      {:ok, _id} -> nil
      _a_word -> value
    end
  end

  defp own_name(value), do: value

  defp build_display_options(options, selected_options),
    do: Enum.uniq_by(options ++ selected_options, fn {_label, value} -> to_string(value) end)

  @row_action_btn "grid size-[30px] place-items-center rounded-[8px] border border-[#ecebe6] bg-[#faf9f6] text-[#5c5a54] transition-colors hover:bg-[#f2f1fc] hover:text-[#4f4bcc] [&_[data-role=gervaz-working-idle]>span:not(.lbl)]:size-[15px]! [&_.lbl]:hidden phx-click-loading:pointer-events-none phx-click-loading:opacity-70"

  @row_action_danger "grid size-[30px] place-items-center rounded-[8px] border border-[#f0dcd8] bg-[#fdf3f1] text-[#c0473d] transition-colors hover:bg-[#fbe9e7] [&_[data-role=gervaz-working-idle]>span:not(.lbl)]:size-[15px]! [&_.lbl]:hidden phx-click-loading:pointer-events-none phx-click-loading:opacity-70"

  @row_action_success "grid size-[30px] place-items-center rounded-[8px] border border-[#cfe8dd] bg-[#eaf6ee] text-[#177a53] transition-colors hover:bg-[#dcefe4] [&_[data-role=gervaz-working-idle]>span:not(.lbl)]:size-[15px]! [&_.lbl]:hidden phx-click-loading:pointer-events-none phx-click-loading:opacity-70"

  defp button_class(:primary),
    do:
      "inline-flex h-[38px] items-center gap-2 rounded-xl bg-[linear-gradient(140deg,#6d69e6,#4f4bcc)] px-[15px] text-[12.5px] font-bold text-white shadow-[0_5px_14px_rgba(79,75,204,0.28)] transition-opacity hover:opacity-95"

  defp button_class(:danger), do: @row_action_danger
  defp button_class(:destroy), do: @row_action_danger
  defp button_class(:permanent_destroy), do: @row_action_danger
  defp button_class(:unarchive), do: @row_action_success

  defp button_class(:secondary),
    do:
      "inline-flex h-[38px] items-center gap-1.5 rounded-[10px] border border-[#ecebe6] bg-white px-[13px] text-[12px] font-semibold text-[#5c5a54] transition-colors hover:bg-[#f7f6f3]"

  defp button_class(_), do: @row_action_btn

  defp button_icon(_variant), do: nil

  defp nav_link_class(:edit), do: @row_action_btn
  defp nav_link_class(:show), do: @row_action_btn
  defp nav_link_class(:external), do: @row_action_btn
  defp nav_link_class(_), do: @row_action_btn

  defp nav_link_icon(:edit), do: "hero-pencil"
  defp nav_link_icon(:show), do: "hero-eye"
  defp nav_link_icon(_), do: nil

  defp icon_name(:boolean_true), do: "hero-check"
  defp icon_name(:boolean_false), do: "hero-x-mark"
  defp icon_name(_), do: nil

  defp icon_class(:boolean_true), do: "size-5 text-[#177a53]"
  defp icon_class(:boolean_false), do: "size-5 text-[#c0473d]"
  defp icon_class(_), do: "size-5"

  defp cell_datetime_class(:relative), do: "text-[#5c5a54]"
  defp cell_datetime_class(_), do: nil

  defp clear_selection_js(myself, scope) do
    JS.push("clear_selection", target: myself)
    |> Shared.uncheck_all(scope)
  end

  defp format_page_info(format, page, total_pages, total_count),
    do: translate_text(format, page: page, total: total_pages || "?", count: total_count || "")

  defp step_circle_class(:completed, _current),
    do: "border-[#5b57d6] bg-[#5b57d6] text-white"

  defp step_circle_class(_status, true),
    do: "border-[#5b57d6] bg-white text-[#4f4bcc]"

  defp step_circle_class(:error, _current),
    do: "border-[#e5484d] bg-white text-[#c0392b]"

  defp step_circle_class(_status, false),
    do: "border-[#e0ded7] bg-white text-[#a8a5a0]"

  defp step_connector_class(:completed), do: "bg-[#5b57d6]"
  defp step_connector_class(_), do: "bg-[#e0ded7]"

  defp step_label_class(:completed, _current), do: "font-semibold text-[#4f4bcc]"
  defp step_label_class(_status, true), do: "font-semibold text-[#4f4bcc]"
  defp step_label_class(:error, _current), do: "font-semibold text-[#c0392b]"
  defp step_label_class(_, _), do: "font-medium text-[#8a877f]"

  defp format_accept(accept) when is_binary(accept), do: accept
  defp format_accept(accept) when is_list(accept), do: Enum.join(accept, ", ")

  defp format_filesize(nil), do: "-"

  defp format_filesize(size) when is_integer(size) do
    cond do
      size < 1024 -> "#{size} B"
      size < 1024 * 1024 -> "#{Float.round(size / 1024, 1)} KB"
      size < 1024 * 1024 * 1024 -> "#{Float.round(size / (1024 * 1024), 1)} MB"
      true -> "#{Float.round(size / (1024 * 1024 * 1024), 1)} GB"
    end
  end

  defp format_filesize(_), do: "-"

  defp render_spinner_loading(assigns) do
    ~H"""
    <div class={["py-12 text-center", @class]}>
      <div class="inline-block size-8 animate-spin rounded-full border-4 border-[#dcdbf5] border-t-[#5b57d6]">
      </div>
      <p :if={@text} class="mt-2 text-[#8a877f]">{@text}</p>
      <p :if={!@text} class="mt-2 text-[#8a877f]">{dgettext("mishka_gervaz", "Loading...")}</p>
    </div>
    """
  end

  defp render_skeleton_loading(assigns) do
    ~H"""
    <div class={["space-y-3 p-4", @class]}>
      <div class="animate-pulse space-y-4">
        <div class="flex items-center space-x-4">
          <div class="rounded-full bg-[#efeee9] h-10 w-10"></div>
          <div class="flex-1 space-y-2">
            <div class="h-4 bg-[#efeee9] rounded w-3/4"></div>
            <div class="h-4 bg-[#efeee9] rounded w-1/2"></div>
          </div>
        </div>
        <div class="h-4 bg-[#efeee9] rounded"></div>
        <div class="h-4 bg-[#efeee9] rounded w-5/6"></div>
        <div class="h-4 bg-[#efeee9] rounded w-4/6"></div>
        <div class="flex items-center space-x-4 pt-2">
          <div class="rounded-full bg-[#efeee9] h-10 w-10"></div>
          <div class="flex-1 space-y-2">
            <div class="h-4 bg-[#efeee9] rounded w-2/3"></div>
            <div class="h-4 bg-[#efeee9] rounded w-1/3"></div>
          </div>
        </div>
        <div class="h-4 bg-[#efeee9] rounded w-full"></div>
        <div class="h-4 bg-[#efeee9] rounded w-3/4"></div>
      </div>
    </div>
    """
  end

  defp render_dots_loading(assigns) do
    ~H"""
    <div class={["py-12 text-center", @class]}>
      <div class="flex justify-center space-x-2">
        <div class="size-3 animate-bounce rounded-full bg-[#5b57d6] [animation-delay:-0.3s]"></div>
        <div class="size-3 animate-bounce rounded-full bg-[#5b57d6] [animation-delay:-0.15s]"></div>
        <div class="size-3 animate-bounce rounded-full bg-[#5b57d6]"></div>
      </div>
      <p :if={@text} class="mt-4 text-[#8a877f]">{@text}</p>
      <p :if={!@text} class="mt-4 text-[#8a877f]">{dgettext("mishka_gervaz", "Loading...")}</p>
    </div>
    """
  end

  @drawer_motion {"transition-transform",
                  "translate-y-full sm:translate-y-0 sm:translate-x-full sm:rtl:-translate-x-full",
                  "translate-y-0 sm:translate-x-0"}
  @sheet_motion {"transition-transform", "translate-y-full", "translate-y-0"}
  @window_motion {"transition-[translate,scale,opacity]",
                  "translate-y-full sm:translate-y-0 sm:scale-95 sm:opacity-0",
                  "translate-y-0 sm:scale-100 sm:opacity-100"}

  @doc """
  A drawer from the right side (the left in a right-to-left page), for a form or a page. Below
  640px it is a bottom sheet instead, rising from the bottom edge.

  It is drawn hidden and opens through `show_drawer/2`: render it with `show` (as
  `:if={@open?} show`, so it opens as it is drawn), or keep it rendered and run
  `show_drawer(id)` from a click. The close button and the backdrop run `hide_drawer/2` after
  `:on_close`; Escape closes it too, unless `:confirm_close` is given, and first sends what the
  focused field holds, so typing still waiting on its `phx-debounce` reaches the server before the
  close does (a `Phoenix.LiveView.JS` blur on the field, which keeps the focus). While a list of a
  select in its body is open (`search_select/1`, `multi_select/1`), Escape closes only that list,
  wherever the focus is (see `search_select/1`).

  Opening it focuses the first field in its body, so what the reader types goes there at once; a
  body with no field takes the focus at its own top (`<id>-body-start`). An element in the body
  marked `data-panel-focus` takes the focus in place of the whole body, its first field focused:
  a gervaz form with tabs or steps marks its current step so, and the reader lands in the step's
  first field and not on its tabs. The panel itself takes no focus (it has no `tabindex`): LiveView's
  focus wrap focuses its panel as the open's transition ends, which would take the focus from that
  field. The close button comes before the body, so Shift+Tab reaches it, as does Escape. Closing it scrolls its body back to the
  top, so it opens at the top again and not where the reader left it. From the moment a close
  starts, the panel and its backdrop take no clicks, so a click during their fade reaches the page
  under them, and the focus goes back to the element that opened the panel while it is still in
  the page (`Phoenix.LiveView.JS.pop_focus/1`): the element clicked for `show_drawer(id)`, or the
  `:return_focus` element for a panel drawn with `show`.

  While it is open the page's `<body>` carries `data-gervaz-panel="drawer"` (`"sheet"` for
  `sheet/1`, `"window"` for `window/1`), so what sits fixed over the page can make room for the
  panel: `MishkaGervaz.Toast.toasts/1` lifts its toasts above the panel's buttons. Every close takes
  it away again, the close button, the backdrop, Escape, `hide_drawer/2` and the panel being taken
  out of the page by the server (its `phx-remove` runs the same close).

  ## Assigns
    * `:id` - required; the panel is `<id>-panel`, its title `<id>-title`, its sub line `<id>-sub`,
      its body `<id>-body`, the body's top `<id>-body-start` and its close button `<id>-close`
    * `:show` - open it as it is drawn
    * `:title` - the heading at its top
    * `:icon` - an icon name drawn in a tile before the title, such as `"hero-receipt-percent"`,
      through the `icon/1` of `:ui`
    * `:ui` - the UI adapter whose `icon/1` draws `:icon`; this module when not given. An adapter
      made with `use MishkaGervaz.Behaviours.UIAdapter` passes itself, so a name from its own icon
      set is drawn in the tile
    * `:tone` - the tile's colours: `:info` (the default), `:ok`, `:warn`, `:danger` or `:mute`
    * `:sub` - a line under the title, such as the record's number and owner; the dialog is
      described by it
    * `:chips` - chips under the title, each a label or a `{tone, label}` pair, tones as `:tone`
    * `:on_close` - a `Phoenix.LiveView.JS` run as it closes, such as `JS.push("close_drawer")`
    * `:return_focus` - a selector of the element that takes the focus back when a panel drawn with
      `show` closes, such as `"#open-rules"` for the button whose event asked the server to open
      it; without it a panel opened by a click on `show_drawer(id)` hands the focus back to what
      was clicked, and one drawn with `show` to the page
    * `:confirm_close` - a question the close button and the backdrop ask first through
      `data-confirm`, such as "Discard your changes?" while the form in it holds changes (see
      `MishkaGervaz.Form.Web.Live`'s `notify_dirty`); `nil` closes at once
    * `:request_close` - a `Phoenix.LiveView.JS`, or the name of an event to push, the close
      button, the backdrop and Escape run instead of closing, such as `JS.push("close_editor")` or
      `"close_editor"`, for a page that decides on the server
      whether the panel closes (it may ask "Discard your changes?" first) and then closes it with
      `hide_drawer/2` or takes it away; `nil` (the default) closes at once
    * `:class` - replaces the panel's width classes (`sm:w-[min(520px,100vw)]`)
    * `:inner_block` - its body, which scrolls; it is marked `data-role="gervaz-panel-body"`, and a
      gervaz form in it keeps its tabs at the body's top and its submit row at the body's bottom
      while its fields scroll between them (see `MishkaGervaz.Form.Templates.Standard`). The body's
      scroll padding keeps a field the browser scrolls to as it takes the focus (a refused save's
      first error, say) clear of those two bars, with its label above and its error under it in
      view
    * `:actions` - an optional slot of buttons; drawn in the foot unless `:actions_at` is `:head`
    * `:actions_at` - `:foot` (the default), the row pinned under the body, or `:head`, beside
      the close button
    * `:footer` - an optional slot pinned under the body, before the foot's actions. Its children
      stand in one row, so a page can put a note, Cancel, Next and its submit button in one bar
      (see "A footer bar")

  ## The look of the head, body and foot

  Each class below replaces the stock classes of one part, and every part keeps its ids, roles and
  behaviour, so an adapter draws its own head without copying the panel:

    * `:head_class` - the head row holding the tile, the title and the close button
    * `:tile_class` - the tile's size and shape (`grid size-10 flex-none place-items-center
      rounded-[12px]`); its colours still come from `:tone`
    * `:icon_class` - the icon in the tile (`size-[18px]`)
    * `:title_class` - the title
    * `:sub_class` - the sub line
    * `:body_class` - the body's padding (`px-5 py-5`); its scrolling stays. Keep a top padding of
      `1.25rem` (`py-5` or `pt-5`): the body's focus point stands in it
    * `:footer_class` - the foot row
    * `:footer_fill` - `true` (the default): below 640px each child of the foot grows to share
      the row and stands at least 48px tall, for a thumb. `false` leaves the children as drawn, for
      a foot whose own classes lay it out on a phone too, a note beside its buttons say
    * `:radius_class` - the panel's corners, in place of the stock ones: a window's
      `rounded-t-[18px] sm:rounded-[18px]`, a drawer's `rounded-t-[18px] sm:rounded-none
      sm:rounded-s-[18px]`, a sheet's `rounded-t-[18px]` (`:class` sets its width)
    * `:close_class` - the close button, in the head or in the top corner of a window without one
      (`pointer-events-auto` stays on the corner's)
    * `:close_icon` - the close button's icon name, drawn through the `icon/1` of `:ui`
      (`"hero-x-mark"`), and `:close_icon_class` its classes (`size-5`)

      def window(assigns) do
        assigns
        |> assign_new(:head_class, fn -> "flex flex-none items-start gap-[13px] px-6 pt-5 pb-3.5" end)
        |> assign_new(:tile_class, fn -> "grid size-[42px] flex-none place-items-center rounded-[13px]" end)
        |> assign_new(:title_class, fn -> "text-[19px] font-semibold text-[#17161a]" end)
        |> assign_new(:footer_class, fn -> "flex flex-wrap items-center gap-2.5 bg-[#faf9f6] px-6 py-3.5" end)
        |> super()
      end

  ## A footer bar

  A form mounted with `submit={:external}` draws no submit row, and the page draws the bar in the
  `:footer`: a note, Cancel, Next (`MishkaGervaz.Form.Web.Live.next_step/2`, shown while
  `MishkaGervaz.Form.Web.Live.step_after/2` names a step) and a submit button that names the form
  with its `form` attribute:

      <:footer>
        <p class="me-auto">A draft costs nothing.</p>
        <button type="button" phx-click={close_js}>Cancel</button>
        <button :if={Live.step_after(Post, @step)} type="button" phx-click={Live.next_step("post-form")}>
          Next
        </button>
        <button type="submit" form="post-form-form">Create</button>
      </:footer>
  """
  @impl true
  def drawer(assigns) do
    assigns
    |> assign(:kind, :drawer)
    |> assign_new(:class, fn -> "sm:w-[min(520px,100vw)]" end)
    |> side_panel()
  end

  @doc """
  A bottom sheet, rising from the bottom edge at every width, for a form or a page.

  It opens and closes as `drawer/1` does, through `show_sheet/2` and `hide_sheet/2`, and takes its
  assigns; `:class` replaces the panel's width classes (`sm:mx-auto sm:max-w-[640px]`).
  """
  @impl true
  def sheet(assigns) do
    assigns
    |> assign(:kind, :sheet)
    |> assign_new(:class, fn -> "sm:mx-auto sm:max-w-[640px]" end)
    |> side_panel()
  end

  @doc """
  A window in the middle of the screen, for a form or a short page, that is a bottom sheet below
  640px. It grows from a little smaller as it opens and rises from the bottom edge on a phone.

  It opens and closes as `drawer/1` does, through `show_window/2` and `hide_window/2`, and takes its
  assigns. Its body scrolls when it is taller than the screen, its head and its foot stay. Without
  a `:title`, `:icon`, `:sub` or `:chips` it draws no head and its close button stands in the top
  corner, for a body that draws its own head, such as a gervaz form with a header. The corner keeps
  the room the body's scrollbar takes, so the button stands beside the scrollbar, never over it.
  `:class` replaces the panel's width classes (`sm:w-[min(560px,calc(100vw-48px))]`).
  """
  @impl true
  def window(assigns) do
    assigns
    |> assign(:kind, :window)
    |> assign_new(:class, fn -> "sm:w-[min(560px,calc(100vw-48px))]" end)
    |> side_panel()
  end

  @doc "The `Phoenix.LiveView.JS` that opens the drawer `id`: its backdrop fades in, its panel slides in."
  @spec show_drawer(JS.t(), String.t()) :: JS.t()
  def show_drawer(js \\ %JS{}, id), do: show_panel(js, id, :drawer, @drawer_motion)

  @doc "The `Phoenix.LiveView.JS` that closes the drawer `id`."
  @spec hide_drawer(JS.t(), String.t()) :: JS.t()
  def hide_drawer(js \\ %JS{}, id), do: hide_panel(js, id, @drawer_motion)

  @doc "The `Phoenix.LiveView.JS` that opens the bottom sheet `id`."
  @spec show_sheet(JS.t(), String.t()) :: JS.t()
  def show_sheet(js \\ %JS{}, id), do: show_panel(js, id, :sheet, @sheet_motion)

  @doc "The `Phoenix.LiveView.JS` that closes the bottom sheet `id`."
  @spec hide_sheet(JS.t(), String.t()) :: JS.t()
  def hide_sheet(js \\ %JS{}, id), do: hide_panel(js, id, @sheet_motion)

  @doc "The `Phoenix.LiveView.JS` that opens the window `id`: its backdrop fades in, its panel grows in."
  @spec show_window(JS.t(), String.t()) :: JS.t()
  def show_window(js \\ %JS{}, id), do: show_panel(js, id, :window, @window_motion)

  @doc "The `Phoenix.LiveView.JS` that closes the window `id`."
  @spec hide_window(JS.t(), String.t()) :: JS.t()
  def hide_window(js \\ %JS{}, id), do: hide_panel(js, id, @window_motion)

  defp show_panel(js, id, kind, {property, away, shown}, return_focus \\ nil) do
    js
    |> push_focus(return_focus)
    |> JS.remove_class("pointer-events-none", to: panel_layers(id))
    |> JS.show(to: "#" <> id)
    |> JS.show(
      to: "#" <> id <> "-backdrop",
      time: 200,
      transition: {"transition-opacity ease-out duration-200", "opacity-0", "opacity-100"}
    )
    |> JS.show(
      to: "#" <> id <> "-panel",
      display: "flex",
      time: 200,
      transition:
        {property <> " ease-out duration-200 motion-reduce:transition-none", away, shown}
    )
    |> JS.add_class("overflow-hidden", to: "body")
    |> JS.set_attribute({"data-gervaz-panel", Atom.to_string(kind)}, to: "body")
    |> JS.set_attribute({"data-open", "true"}, to: "#" <> id)
    |> JS.focus_first(to: panel_focus(id))
  end

  # Two elements are kept, for `focus_back/0` to give the focus to the last that takes it: the one
  # that runs the JS, which is the button pressed (Safari does not focus it), and the one that has
  # the focus, which is the button when the server opens the panel and the panel itself runs the JS.
  defp push_focus(js, nil),
    do: js |> JS.push_focus(to: "body:not(:has(:focus)), :focus") |> JS.push_focus()

  defp push_focus(js, return_focus),
    do: js |> JS.push_focus(to: return_focus) |> JS.push_focus(to: return_focus)

  # Kept on the panel and run by a close only while it is open. Every panel of a page hears an
  # Escape, and a closed one would take the focus that the open one is to give back.
  defp focus_back, do: JS.pop_focus() |> JS.pop_focus()

  defp panel_layers(id), do: "#" <> id <> ", #" <> id <> "-backdrop, #" <> id <> "-panel"

  defp panel_focus(id) do
    body = "#" <> id <> "-body"
    body <> ":not(:has([data-panel-focus])), " <> body <> " [data-panel-focus]"
  end

  defp hide_panel(js, id, {property, away, shown}) do
    js
    |> JS.add_class("pointer-events-none", to: panel_layers(id))
    |> JS.focus(to: "#" <> id <> "-body-start")
    |> JS.hide(
      to: "#" <> id <> "-backdrop",
      time: 200,
      transition: {"transition-opacity ease-in duration-200", "opacity-100", "opacity-0"}
    )
    |> JS.hide(
      to: "#" <> id <> "-panel",
      time: 200,
      transition: {property <> " ease-in duration-200 motion-reduce:transition-none", shown, away}
    )
    |> JS.hide(to: "#" <> id, time: 200, transition: {"block", "block", "block"})
    |> JS.remove_class("overflow-hidden", to: "body")
    |> JS.remove_attribute("data-gervaz-panel", to: "body")
    |> JS.exec("data-focus-back", to: "#" <> id <> "[data-open]")
    |> JS.remove_attribute("data-open", to: "#" <> id)
  end

  defp side_panel(assigns) do
    assigns =
      assigns
      |> assign_new(:show, fn -> false end)
      |> assign_new(:title, fn -> nil end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:tone, fn -> :info end)
      |> assign_new(:sub, fn -> nil end)
      |> assign_new(:chips, fn -> [] end)
      |> assign_new(:on_close, fn -> %JS{} end)
      |> assign_new(:confirm_close, fn -> nil end)
      |> assign_new(:return_focus, fn -> nil end)
      |> assign_new(:request_close, fn -> nil end)
      |> assign_new(:footer, fn -> [] end)
      |> assign_new(:actions, fn -> [] end)
      |> assign_new(:actions_at, fn -> :foot end)
      |> assign_new(:ui, fn -> __MODULE__ end)
      |> assign_new(:head_class, fn ->
        "flex flex-none items-start justify-between gap-3 border-b border-[#f0efea] px-5 py-4"
      end)
      |> assign_new(:tile_class, fn ->
        "grid size-10 flex-none place-items-center rounded-[12px]"
      end)
      |> assign_new(:icon_class, fn -> "size-[18px]" end)
      |> assign_new(:title_class, fn -> "text-[15px] font-bold text-[#17161a]" end)
      |> assign_new(:sub_class, fn -> "mt-0.5 text-[12px] font-medium text-[#6f6d68]" end)
      |> assign_new(:body_class, fn -> "px-5 py-5" end)
      |> assign_new(:footer_class, fn ->
        "flex flex-wrap items-center justify-end gap-3 border-t border-[#f0efea] px-5 py-4"
      end)
      |> assign_new(:close_class, fn -> nil end)
      |> assign_new(:radius_class, fn -> panel_radius(assigns.kind) end)
      |> assign_new(:footer_fill, fn -> true end)
      |> assign_new(:close_icon, fn -> "hero-x-mark" end)
      |> assign_new(:close_icon_class, fn -> "size-5" end)

    assigns =
      assigns
      |> assign(:open_js, open_js(assigns.kind, assigns.id, assigns.return_focus))
      |> assign(
        :close_js,
        assigns.request_close || close_js(assigns.kind, assigns.on_close, assigns.id)
      )
      |> assign(:hide_js, close_js(assigns.kind, %JS{}, assigns.id))
      |> assign(:confirm_close, assigns.confirm_close || nil)
      |> assign(
        :head?,
        assigns.kind != :window or
          Enum.any?([assigns.title, assigns.icon, assigns.sub], & &1) or assigns.chips != [] or
          (assigns.actions != [] and assigns.actions_at == :head)
      )

    ~H"""
    <div
      id={@id}
      data-role={"gervaz-#{@kind}"}
      phx-mounted={@show && @open_js}
      phx-remove={@hide_js}
      data-focus-back={focus_back()}
      class="relative z-50 hidden"
    >
      <div
        id={@id <> "-backdrop"}
        data-role="gervaz-panel-backdrop"
        class="fixed inset-0 bg-[#17161a]/40 transition-opacity"
        aria-hidden="true"
        data-confirm={@confirm_close}
        phx-click={@close_js}
      />
      <.focus_wrap
        id={@id <> "-panel"}
        role="dialog"
        aria-modal="true"
        aria-labelledby={@title && @id <> "-title"}
        aria-describedby={@sub && @id <> "-sub"}
        phx-window-keydown={is_nil(@confirm_close) && escape_js(@close_js, @id)}
        phx-key="escape"
        class={[
          "fixed inset-x-0 bottom-0 flex max-h-[88vh] flex-col bg-white shadow-[0_-12px_40px_rgba(20,18,26,.18)]",
          @kind == :drawer &&
            "sm:inset-y-0 sm:start-auto sm:end-0 sm:max-h-none sm:shadow-[-12px_0_40px_rgba(20,18,26,.18)]",
          @kind == :window &&
            "sm:inset-0 sm:m-auto sm:h-fit sm:max-h-[min(88vh,820px)] sm:shadow-[0_30px_80px_rgba(23,22,26,0.32)]",
          @radius_class,
          @class
        ]}
      >
        <div
          :if={@kind != :drawer}
          aria-hidden="true"
          class={[
            "mx-auto mt-2.5 h-1 w-10 flex-none rounded-full bg-[#dcdad2]",
            @kind == :window && "sm:hidden"
          ]}
        />
        <div
          :if={not @head?}
          data-role="gervaz-panel-corner"
          class="pointer-events-none absolute inset-x-0 top-1.5 z-10 flex justify-end overflow-hidden py-1.5 pe-3 [scrollbar-gutter:stable]"
        >
          <button
            id={@id <> "-close"}
            type="button"
            data-role="gervaz-panel-close"
            aria-label={dgettext("mishka_gervaz", "Close")}
            data-confirm={@confirm_close}
            phx-click={@close_js}
            class={[
              "pointer-events-auto",
              @close_class ||
                "grid size-11 place-items-center rounded-[10px] text-[#8a877f] transition-colors hover:bg-[#f6f5f2] hover:text-[#1b1a18]"
            ]}
          >
            <.dynamic_component
              module={@ui}
              function={:icon}
              name={@close_icon}
              class={@close_icon_class}
            />
          </button>
        </div>
        <div
          :if={@head?}
          data-role="gervaz-panel-head"
          class={@head_class}
        >
          <span
            :if={@icon}
            data-role="gervaz-panel-tile"
            data-tone={panel_tone(@tone)}
            class={[@tile_class, panel_tile_class(panel_tone(@tone))]}
          >
            <.dynamic_component module={@ui} function={:icon} name={@icon} class={@icon_class} />
          </span>
          <div class="min-w-0 flex-1 self-center">
            <h2
              :if={@title}
              id={@id <> "-title"}
              class={[@title_class, "[overflow-wrap:anywhere]"]}
            >
              {@title}
            </h2>
            <p
              :if={@sub}
              id={@id <> "-sub"}
              class={[@sub_class, "[overflow-wrap:anywhere]"]}
            >
              {@sub}
            </p>
            <div :if={@chips != []} class="mt-2 flex flex-wrap gap-1.5">
              <span
                :for={{chip_tone, label} <- Enum.map(@chips, &panel_chip/1)}
                data-role="gervaz-panel-chip"
                data-tone={chip_tone}
                class={[
                  "inline-flex items-center rounded-[7px] px-2 py-[3px] text-[10.5px] font-bold",
                  panel_tile_class(chip_tone)
                ]}
              >
                {label}
              </span>
            </div>
          </div>
          <div
            :if={@actions != [] and @actions_at == :head}
            data-role="gervaz-panel-actions"
            class={["flex flex-none items-center gap-2", working_inside_class()]}
          >
            {render_slot(@actions)}
          </div>
          <button
            id={@id <> "-close"}
            type="button"
            data-role="gervaz-panel-close"
            aria-label={dgettext("mishka_gervaz", "Close")}
            data-confirm={@confirm_close}
            phx-click={@close_js}
            class={
              @close_class ||
                "grid size-8 flex-none place-items-center rounded-[9px] text-[#8a877f] transition-colors hover:bg-[#f6f5f2] hover:text-[#1b1a18] max-[640px]:-m-1.5 max-[640px]:size-11"
            }
          >
            <.dynamic_component
              module={@ui}
              function={:icon}
              name={@close_icon}
              class={@close_icon_class}
            />
          </button>
        </div>
        <div
          id={@id <> "-body"}
          data-role="gervaz-panel-body"
          class={[
            "min-h-0 flex-1 overflow-y-auto scroll-pt-24 scroll-pb-28 [border-bottom-left-radius:inherit] [border-bottom-right-radius:inherit]",
            @body_class
          ]}
        >
          <span
            id={@id <> "-body-start"}
            data-role="gervaz-panel-body-start"
            tabindex="-1"
            class="-mt-5 mb-5 block h-0 outline-none"
          />
          {render_slot(@inner_block)}
        </div>
        <div
          :if={@footer != [] or (@actions != [] and @actions_at != :head)}
          data-role="gervaz-panel-footer"
          class={[
            "flex-none [border-bottom-left-radius:inherit] [border-bottom-right-radius:inherit]",
            @footer_fill && "max-[640px]:[&>*]:min-h-[48px] max-[640px]:[&>*]:flex-1",
            @footer_class,
            working_inside_class()
          ]}
        >
          {render_slot(@footer)}
          {if @actions_at != :head, do: render_slot(@actions)}
        </div>
      </.focus_wrap>
    </div>
    """
  end

  defp panel_radius(:drawer), do: "rounded-t-[18px] sm:rounded-none sm:rounded-s-[18px]"
  defp panel_radius(:window), do: "rounded-t-[18px] sm:rounded-[18px]"
  defp panel_radius(_sheet), do: "rounded-t-[18px]"

  defp panel_tone(tone) when tone in [:ok, :success], do: :ok
  defp panel_tone(tone) when tone in [:warn, :warning], do: :warn
  defp panel_tone(tone) when tone in [:danger, :error], do: :danger
  defp panel_tone(:mute), do: :mute
  defp panel_tone(_info), do: :info

  defp panel_chip({tone, label}), do: {panel_tone(tone), label}
  defp panel_chip(label), do: {:mute, label}

  defp panel_tile_class(:ok), do: "bg-[#edf7f1] text-[#177a53]"
  defp panel_tile_class(:warn), do: "bg-[#fdf3dc] text-[#8a5a00]"
  defp panel_tile_class(:danger), do: "bg-[#fbeef1] text-[#a23a52]"
  defp panel_tile_class(:mute), do: "bg-[#f2f1ec] text-[#5c5a54]"
  defp panel_tile_class(_info), do: "bg-[#f2f1fc] text-[#4f4bcc]"

  defp open_js(:drawer, id, to), do: show_panel(%JS{}, id, :drawer, @drawer_motion, to)
  defp open_js(:sheet, id, to), do: show_panel(%JS{}, id, :sheet, @sheet_motion, to)
  defp open_js(:window, id, to), do: show_panel(%JS{}, id, :window, @window_motion, to)

  # Escape sends the panel's focused field first, then runs the close. A field's typing waits out
  # its debounce before the server hears it, and a blur sends it at once, so the server knows the
  # form holds changes when the close asks it. The blur is an event only, so the focus stays.
  defp escape_js(event, id) when is_binary(event), do: escape_js(JS.push(event), id)

  defp escape_js(%JS{} = close_js, id) do
    "blur"
    |> JS.dispatch(to: "#" <> id <> "-panel :is(input, textarea, select):focus", bubbles: false)
    |> JS.concat(close_js)
  end

  defp close_js(:drawer, on_close, id), do: hide_drawer(on_close, id)
  defp close_js(:sheet, on_close, id), do: hide_sheet(on_close, id)
  defp close_js(:window, on_close, id), do: hide_window(on_close, id)

  @doc """
  A question window, the confirm dialog a row action, a bulk action or a form's submit button asks
  before it acts (see `MishkaGervaz.Question`): an alert dialog in the middle of the screen, a
  bottom sheet below 640px, over a backdrop. It is drawn while the server holds the question and
  taken away when it does not. A click or tap on its confirm button counts from half a second after
  it opened, so the second tap of a double tap on the button that asked never answers it.

  The window is a form: its button submits it with `on_confirm`, so Enter answers too. With an
  `answer`, a field named `answer` asks the reader to type it, each change is sent with
  `on_change`, and the button stays off until what was typed is the answer.

  ## Assigns
    * `:id` - required; the dialog is `<id>-dialog`, its title `<id>-title`, the field `<id>-answer`
    * `:title` - the question
    * `:body` - a sentence under it
    * `:tone` - `:danger` (the default), `:warn` or `:info`: the colour of the answering button
    * `:answer` - the word to type before the button answers, or `nil`
    * `:answer_label` - the field's label (default "Type this to confirm"), followed by the answer
      in a code chip with a copy button, so the reader can copy it into the field as on GitHub
    * `:typed` - what was typed so far
    * `:error` - a refusal, said under the field
    * `:confirm_label` / `:cancel_label` - the buttons' words (default "Confirm" and "Cancel")
    * `:loading_label` - what the confirm button reads beside a spinner while its answer is sent
      (default "Working…"); the form's own submit disables it in the meantime
    * `:on_confirm` - the event the form submits with
    * `:on_change` - the event the field's typing sends
    * `:on_cancel` - the event or `Phoenix.LiveView.JS` of Cancel, the backdrop and Escape
    * `:target` - the `phx-target` of its events
  """
  @impl true
  def question(assigns) do
    assigns =
      assigns
      |> assign_new(:tone, fn -> :danger end)
      |> assign_new(:body, fn -> nil end)
      |> assign_new(:answer, fn -> nil end)
      |> assign_new(:answer_label, fn -> nil end)
      |> assign_new(:typed, fn -> "" end)
      |> assign_new(:error, fn -> nil end)
      |> assign_new(:confirm_label, fn -> nil end)
      |> assign_new(:loading_label, fn -> nil end)
      |> assign_new(:cancel_label, fn -> nil end)
      |> assign_new(:on_change, fn -> nil end)
      |> assign_new(:target, fn -> nil end)

    assigns =
      assigns
      |> assign(:confirm_label, assigns.confirm_label || dgettext("mishka_gervaz", "Confirm"))
      |> assign(:loading_label, assigns.loading_label || dgettext("mishka_gervaz", "Working…"))
      |> assign(:working_class, @working_class)
      |> assign(:cancel_label, assigns.cancel_label || dgettext("mishka_gervaz", "Cancel"))
      |> assign(
        :answer_label,
        assigns.answer && (assigns.answer_label || answer_label(assigns.answer))
      )
      |> assign(
        :answered?,
        is_nil(assigns.answer) or String.trim(assigns.typed || "") == assigns.answer
      )

    ~H"""
    <div
      id={@id}
      data-role="gervaz-question"
      data-tone={@tone}
      phx-hook=".QuestionFocus"
      data-focus={(@answer && "#" <> @id <> "-answer") || "#" <> @id <> "-focus"}
      phx-window-keydown={@on_cancel}
      phx-key="escape"
      phx-target={@target}
      class="fixed inset-0 z-[60] flex items-center justify-center px-6 py-8 max-[640px]:items-end max-[640px]:p-0"
    >
      <div
        id={@id <> "-backdrop"}
        aria-hidden="true"
        phx-click={@on_cancel}
        phx-target={@target}
        class="absolute inset-0 bg-[#17161a]/40"
      />
      <form
        id={@id <> "-dialog"}
        role="alertdialog"
        aria-modal="true"
        aria-labelledby={@id <> "-title"}
        aria-describedby={@body && @id <> "-body"}
        phx-submit={@on_confirm}
        phx-change={@answer && @on_change}
        phx-target={@target}
        class="relative w-[440px] max-w-full rounded-[18px] bg-white px-[22px] pt-[22px] pb-[18px] shadow-[0_30px_80px_rgba(23,22,26,0.32)] max-[640px]:w-full max-[640px]:rounded-b-none"
      >
        <script :type={Phoenix.LiveView.ColocatedHook} name=".QuestionFocus">
          export default {
            mounted() {
              this.back = document.activeElement;
              const target = document.querySelector(this.el.dataset.focus);
              const first = target?.matches("input")
                ? target
                : target?.querySelector("button:not([disabled])");
              first?.focus();

              // On a phone the question is a sheet, and its confirm can open right under the finger
              // that asked for it: a press by a pointer counts only once the reader had time to see
              // it. Enter, whose click has no `detail`, is let through.
              const opened = Date.now();
              this.el.addEventListener(
                "click",
                (e) => {
                  const confirm = e.target.closest("[data-role=gervaz-question-confirm]");
                  if (confirm && e.detail > 0 && Date.now() - opened < 500) {
                    e.preventDefault();
                    e.stopPropagation();
                  }
                },
                true
              );
            },
            destroyed() {
              const back = this.back;
              if (back && back.isConnected && back.getClientRects().length > 0) back.focus();
            }
          }
        </script>
        <.focus_wrap id={@id <> "-focus"}>
          <h2
            id={@id <> "-title"}
            class="min-w-0 break-words text-[17px] font-semibold text-[#17161a] [overflow-wrap:anywhere]"
          >
            {@title}
          </h2>
          <p
            :if={@body}
            id={@id <> "-body"}
            class="mt-[7px] min-w-0 break-words text-[12.5px] font-medium leading-[1.6] text-[#5c5a54] [overflow-wrap:anywhere]"
          >
            {@body}
          </p>
          <div :if={@answer} class="mt-[13px]">
            <div
              data-role="gervaz-question-answer"
              class="mb-[7px] flex flex-wrap items-center gap-x-1.5 gap-y-1"
            >
              <label for={@id <> "-answer"} class="text-[12px] font-bold text-[#3a382f]">
                {@answer_label}
              </label>
              <span class="inline-flex min-w-0 max-w-full items-center gap-1 rounded-[7px] border border-[#ecebe6] bg-[#f6f5f2] py-[2px] ps-2 pe-[3px]">
                <code
                  data-role="gervaz-question-answer-text"
                  class="min-w-0 truncate font-mono text-[12.5px] font-semibold text-[#17161a]"
                >
                  {@answer}
                </code>
                <.copy_button
                  id={@id <> "-copy"}
                  value={@answer}
                  label={dgettext("mishka_gervaz", "Copy")}
                  class="group relative grid size-[24px] flex-none place-items-center rounded-[6px] text-[#8a877f] transition-colors hover:bg-white hover:text-[#3a382f] focus:outline-none focus-visible:outline-2 focus-visible:outline-[#5b57d6] data-[copied]:text-[#177a53] max-[640px]:size-9"
                />
              </span>
            </div>
            <input
              id={@id <> "-answer"}
              type="text"
              name="answer"
              value={@typed}
              autocomplete="off"
              aria-invalid={@error && "true"}
              aria-describedby={@error && @id <> "-error"}
              class="box-border h-[42px] w-full rounded-[11px] border border-[#e2e0d9] px-3 text-[13px] font-semibold text-[#17161a] outline-none focus:border-[#8b87ea] focus:shadow-[0_0_0_3px_rgba(109,105,230,0.16)]"
            />
            <p
              :if={@error}
              id={@id <> "-error"}
              role="alert"
              class="mt-[6px] text-[12px] font-semibold text-[#a23a52]"
            >
              {@error}
            </p>
          </div>
          <div class="mt-[18px] flex justify-end gap-2 max-[640px]:flex-col-reverse">
            <button
              type="button"
              data-role="gervaz-question-cancel"
              phx-click={@on_cancel}
              phx-target={@target}
              class="h-10 rounded-[11px] border border-[#ecebe6] bg-white px-[15px] text-[12.5px] font-semibold text-[#3a382f] transition-colors hover:bg-[#f7f6f3] max-[640px]:min-h-[48px]"
            >
              {@cancel_label}
            </button>
            <button
              type="submit"
              data-role="gervaz-question-confirm"
              disabled={not @answered?}
              class={[
                "h-10 rounded-[11px] px-[17px] text-[13px] font-bold text-white transition-opacity disabled:cursor-not-allowed disabled:opacity-50 max-[640px]:min-h-[48px]",
                "[&.phx-submit-loading]:opacity-100!",
                question_tone_class(@tone),
                @working_class
              ]}
            >
              <.working label={@loading_label}>{@confirm_label}</.working>
            </button>
          </div>
        </.focus_wrap>
      </form>
    </div>
    """
  end

  # The question takes the keyboard as it opens (its `.QuestionFocus` hook), so a keyboard or screen
  # reader user is in it and not in the page or window behind: the field to type the answer in,
  # else the first button (Cancel). Tab stays inside it (`focus_wrap`), and as it goes the focus
  # returns to the element that had it when it opened, while that element is still on the page.
  # `JS.push_focus/1` cannot do this from the question's own mount: it saves the question itself.

  defp answer_label(_answer), do: dgettext("mishka_gervaz", "Type this to confirm")

  defp question_tone_class(:warn), do: "bg-[#a5691a] hover:bg-[#8a5a00]"

  defp question_tone_class(:info),
    do: "bg-[linear-gradient(140deg,#625ee0,#4f4bcc)] hover:opacity-95"

  defp question_tone_class(_danger), do: "bg-[#b3445c] hover:bg-[#9c3a50]"

  @doc """
  Render a static alert/notice.

  ## Assigns
    * `:type` - `:info` | `:warning` | `:error` | `:success` | `:neutral`
    * `:title` - optional headline string
    * `:content` - body string or pre-rendered inner block
    * `:icon` - optional heroicon name
    * `:dismissible` - boolean
    * `:dismiss_event` - phx-click event name for the dismiss button
    * `:dismiss_value` - phx-value-name payload for dismiss
    * `:phx_target` - LiveComponent target
    * `:class` - extra wrapper classes
    * `:inner_block` - optional slot for HEEx content (overrides `:content`)
  """
  @impl true
  def alert(assigns) do
    assigns =
      assigns
      |> assign_new(:type, fn -> :info end)
      |> assign_new(:title, fn -> nil end)
      |> assign_new(:content, fn -> nil end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:dismissible, fn -> false end)
      |> assign_new(:dismiss_event, fn -> "dismiss_notice" end)
      |> assign_new(:dismiss_value, fn -> nil end)
      |> assign_new(:phx_target, fn -> nil end)
      |> assign_new(:class, fn -> nil end)
      |> assign_new(:inner_block, fn -> nil end)
      |> assign(:tone, alert_tone(Map.get(assigns, :type, :info)))

    ~H"""
    <div
      class={[
        "flex items-start gap-3 rounded-[12px] border p-4",
        @tone.wrapper,
        @class
      ]}
      role="alert"
    >
      <.render_icon
        :if={@icon}
        name={@icon}
        class={["w-5 h-5 mt-0.5 shrink-0", @tone.icon]}
      />
      <div class="flex-1 min-w-0">
        <h3 :if={@title} class={["text-sm font-semibold", @tone.title]}>
          {@title}
        </h3>
        <div
          :if={@content && !@inner_block}
          class={["text-sm", @tone.body, if(@title, do: "mt-1", else: "")]}
        >
          {@content}
        </div>
        <div :if={@inner_block} class={["text-sm", @tone.body, if(@title, do: "mt-1", else: "")]}>
          {render_slot(@inner_block)}
        </div>
      </div>
      <button
        :if={@dismissible}
        type="button"
        phx-click={@dismiss_event}
        phx-value-name={@dismiss_value}
        phx-target={@phx_target}
        class={["shrink-0 rounded p-1 hover:bg-black/5 transition-colors", @tone.icon]}
        aria-label={dgettext("mishka_gervaz", "Dismiss")}
      >
        <span class="hero-x-mark w-4 h-4"></span>
      </button>
    </div>
    """
  end

  defp alert_tone(:info),
    do: %{
      wrapper: "border-[#dcdbf5] bg-[#f2f1fc]",
      icon: "text-[#5b57d6]",
      title: "text-[#3a3f8f]",
      body: "text-[#4f4bcc]"
    }

  defp alert_tone(:warning),
    do: %{
      wrapper: "border-[#f0e2c4] bg-[#fbf1df]",
      icon: "text-[#a5691a]",
      title: "text-[#7a4d13]",
      body: "text-[#a5691a]"
    }

  defp alert_tone(:error),
    do: %{
      wrapper: "border-[#f0dcd8] bg-[#fdf3f1]",
      icon: "text-[#c0392b]",
      title: "text-[#8f2c21]",
      body: "text-[#c0473d]"
    }

  defp alert_tone(:success),
    do: %{
      wrapper: "border-[#cfe8da] bg-[#eaf6ee]",
      icon: "text-[#177a53]",
      title: "text-[#11593c]",
      body: "text-[#177a53]"
    }

  defp alert_tone(_),
    do: %{
      wrapper: "border-[#ecebe6] bg-[#faf9f6]",
      icon: "text-[#a8a5a0]",
      title: "text-[#17161a]",
      body: "text-[#6d6a63]"
    }

  @doc """
  One toast, a short dark note at the bottom of the screen (see `MishkaGervaz.Toast`): a dot in its
  tone's colour, its sentence, an Undo button and a link when it has them, and a Close. It is no
  live region of its own: the toasts' container is the page's one polite live region, so a screen
  reader reads each toast once as it arrives. Its buttons
  send `gervaz_toast_undo` and `gervaz_toast_close` with the toast's id to the page, whose
  `MishkaGervaz.Toast.attach/1` hook answers them.

  ## Assigns
    * `:id` - the toast's DOM id
    * `:toast_id` - the toast's id, sent with its buttons' events
    * `:tone` - `:ok`, `:info`, `:warn` or `:error`
    * `:text` - its sentence
    * `:undo_label` - the Undo button's words; no button when `nil`
    * `:navigate` - a path inside the app it links to
    * `:href` - a plain address it links to instead, such as a file
    * `:link_label` - the link's words
  """
  @impl true
  def toast(assigns) do
    assigns =
      assigns
      |> assign_new(:tone, fn -> :ok end)
      |> assign_new(:undo_label, fn -> nil end)
      |> assign_new(:navigate, fn -> nil end)
      |> assign_new(:href, fn -> nil end)
      |> assign_new(:link_label, fn -> nil end)

    ~H"""
    <div
      id={@id}
      data-role="gervaz-toast"
      data-tone={@tone}
      class="pointer-events-auto flex max-w-[420px] items-center gap-2.5 rounded-[13px] bg-[#17161a] px-3.5 py-[11px] text-[12.5px] font-semibold leading-[1.45] text-white shadow-[0_14px_34px_rgba(23,22,26,0.3)] max-[640px]:max-w-none max-[640px]:w-full"
    >
      <span aria-hidden="true" class={["size-2 flex-none rounded-full", toast_dot(@tone)]}></span>
      <span data-role="gervaz-toast-text" class="flex-1">{@text}</span>
      <button
        :if={@undo_label}
        type="button"
        data-role="gervaz-toast-undo"
        phx-click="gervaz_toast_undo"
        phx-value-id={@toast_id}
        class={[
          "flex-none rounded-[8px] border border-white/20 px-[9px] py-[3px] text-[11.5px] font-extrabold text-white hover:bg-white/10 pointer-coarse:-my-2.5 pointer-coarse:min-h-11",
          working_class()
        ]}
      >
        <.working label={dgettext("mishka_gervaz", "Working…")}>{@undo_label}</.working>
      </button>
      <.link
        :if={@navigate}
        navigate={@navigate}
        data-role="gervaz-toast-link"
        class={[
          "flex-none text-[11.5px] font-extrabold no-underline pointer-coarse:-my-2.5 pointer-coarse:inline-flex pointer-coarse:min-h-11 pointer-coarse:items-center",
          toast_link(@tone)
        ]}
      >
        {@link_label}
      </.link>
      <a
        :if={is_nil(@navigate) and @href}
        href={@href}
        data-role="gervaz-toast-link"
        class={[
          "flex-none text-[11.5px] font-extrabold no-underline pointer-coarse:-my-2.5 pointer-coarse:inline-flex pointer-coarse:min-h-11 pointer-coarse:items-center",
          toast_link(@tone)
        ]}
      >
        {@link_label}
      </a>
      <button
        type="button"
        data-role="gervaz-toast-close"
        phx-click="gervaz_toast_close"
        phx-value-id={@toast_id}
        aria-label={dgettext("mishka_gervaz", "Close")}
        class="grid size-5 flex-none place-items-center text-white/60 hover:text-white pointer-coarse:-my-3 pointer-coarse:-me-3 pointer-coarse:size-11"
      >
        <.render_icon name="hero-x-mark" class="size-[13px]" />
      </button>
    </div>
    """
  end

  defp toast_dot(:warn), do: "bg-[#e0a23a]"
  defp toast_dot(:error), do: "bg-[#c8546d]"
  defp toast_dot(:info), do: "bg-[#6d69e6]"
  defp toast_dot(_ok), do: "bg-[#1f9d6b]"

  defp toast_link(:warn), do: "text-[#f0b453]"
  defp toast_link(:error), do: "text-[#f08aa0]"
  defp toast_link(:info), do: "text-[#a5a1ff]"
  defp toast_link(_ok), do: "text-[#4fd39f]"

  @doc """
  Render the form header (title + description).

  ## Assigns
    * `:title` - heading text
    * `:description` - subtitle text
    * `:icon` - optional heroicon name
    * `:class` - extra wrapper classes
  """
  @impl true
  def form_header(assigns) do
    assigns =
      assigns
      |> assign_new(:title, fn -> nil end)
      |> assign_new(:description, fn -> nil end)
      |> assign_new(:icon, fn -> nil end)
      |> assign_new(:class, fn -> nil end)

    ~H"""
    <div class={["mb-6 flex items-start gap-3", @class]}>
      <.render_icon :if={@icon} name={@icon} class="mt-1 size-[18px] shrink-0 text-[#a8a5a0]" />
      <div class="min-w-0 flex-1">
        <h2 :if={@title} class="text-[15px] font-bold tracking-[-0.01em] text-[#17161a]">
          {@title}
        </h2>
        <p :if={@description} class="mt-[5px] text-[12.5px] font-medium text-[#8a877f]">
          {@description}
        </p>
      </div>
    </div>
    """
  end

  @doc """
  Render the form footer (content below the submit row).

  ## Assigns
    * `:content` - footer text
    * `:class` - extra wrapper classes
    * `:inner_block` - optional slot
  """
  @impl true
  def form_footer(assigns) do
    assigns =
      assigns
      |> assign_new(:content, fn -> nil end)
      |> assign_new(:class, fn -> nil end)
      |> assign_new(:inner_block, fn -> nil end)

    ~H"""
    <div class={["mt-4 text-[12px] font-medium text-[#8a877f]", @class]}>
      <div :if={@content && !@inner_block}>{@content}</div>
      <div :if={@inner_block}>{render_slot(@inner_block)}</div>
    </div>
    """
  end

  defp render_icon(assigns) do
    name = assigns[:name] || ""

    assigns = %{
      icon: String.starts_with?(name, "hero-") && name,
      class: assigns[:class] || "w-5 h-5"
    }

    ~H"""
    <span class={[@icon, @class]}></span>
    """
  end
end
