defmodule MishkaGervaz.Form.Templates.Standard do
  @moduledoc """
  Default form template for MishkaGervaz.

  Implements `MishkaGervaz.Form.Behaviours.Template` and serves as the
  out-of-the-box renderer for every `mishka_gervaz form do … end` block.
  Custom templates inherit from this module via `use
  MishkaGervaz.Form.Behaviours.Template`, which delegates the four
  optional callbacks (`render_loading/1`, `render_field/1`,
  `render_group/1`, `render_step_indicator/1`) here.

  ## Layout modes

    * `:standard` — single-page form, fields rendered in their declared
      groups (or flat when no groups are declared).
    * `:wizard`   — multi-step form with a sequential step indicator and
      step-aware submit / next / previous buttons.
    * `:tabs`     — same step structure as `:wizard` but with free
      navigation between tabs.

  Mode selection is read from `@state.static.layout_mode`. The render
  pipeline (`render/1`) dispatches notices (`render_notices_at/2`),
  the form header / footer chrome, the body (`render_groups/1` or
  `render_steps/1`), upload sections, and submit buttons
  in a fixed order so notice positioning stays predictable.

  ## Field errors

  An error under a field names the field: a message that is a phrase is joined to the field's
  label, so `"is required"` under Name reads "Name is required". A message that ends a sentence is a
  resource's own words and is shown as written. A sub-field of a nested field is named the same way,
  by its own label.

  A text, password, number, textarea or select input of a field that says `required true` carries
  `required`, beside the asterisk on its label, and a text input its `maxlength`. A `:number` field
  is drawn as a text input with the phone's decimal keyboard (when its `min` is 0 or more), so what
  is typed reaches the form as typed and `3-1` is refused as "must be a number"; a number input
  would send it as an empty value, read as "is required" or saved as nothing. Its `min` and `max`
  are checked on save and named in the message. The form is `novalidate`, so these mark the input for the
  browser and for assistive technology but never stop a save on their own: every message comes from
  the form, under its field and in the person's language, and an input in a closed group or a
  hidden step, which the browser cannot point at, never blocks the save without a word.

  ## Steps

  A `:wizard` or `:tabs` form draws the groups of every step, each step in a `data-step` container
  that is `hidden` unless it is the current one. Every input stays in the form, so a step left
  keeps what was typed into it, a password and a picked file included, and the save sends them all.

  The submit row holds Cancel, the UI adapter's `step_navigation` (Back on every step but the first,
  Next on every step but the last) and, on the last step only, the submit button. Next is a submit
  button, so Enter in a field presses it: see `MishkaGervaz.Form.Web.Events.StepHandler` for what
  a submit does on each step.

  A `:tabs` form draws its steps as tabs (`render_step_indicator/1`) and each step's container as
  the tab's panel, `"<id>-step-<name>"`. With `navigation :free` any tab opens and the submit row
  holds the submit button on every tab, with no Back or Next; with `free_next true` in the layout it
  holds Next too, on every tab but the last, a plain button that opens the next tab
  (`next_submits: false` to the adapter's `step_navigation`). With `:sequential` the visited tabs
  open, every tab once the record is saved, and the submit row is a wizard's.

  ## In a drawer, a sheet or a window

  A form drawn in the body of a UI adapter's panel (an element marked
  `data-role="gervaz-panel-body"`, as `MishkaGervaz.UIAdapters.Tailwind.drawer/1`, `sheet/1` and
  `window/1` mark theirs) keeps its tabs or steps (`data-role="gervaz-form-steps"`) stuck to the
  body's top and its submit row (`data-role="gervaz-form-submit"`) stuck to the body's bottom, so
  only the fields scroll and the save button is always in reach, after a failed save too. Each
  sticks where it rests, inside the body's padding, so neither moves when the body scrolls, and a
  white band over that padding hides the fields that scroll past it. Outside a panel both stay in
  the page's flow. The current step's container is marked `data-panel-focus`, so the panel, as it
  opens, focuses the step's first field and not its tab or step button.

  A form that starts over draws a new `<form>` (see "Opening a form again" in
  `MishkaGervaz.Form.Web.Live`), and the field the panel focused goes away with the old one: an
  opener that pushes the form's `reset` focuses the old form's field before the new one arrives. So
  the `<form>`, as it is drawn in a panel's body, focuses that field again, the current step's first
  field or its own first one, and an edit drawn once its record has loaded takes the focus the same
  way. A page that mounts the form with `focus_field` has that field's box marked in place of the
  step, so the panel and the form open on it. In a hidden panel, outside a panel, and in a panel
  whose body marks an element outside the form `data-panel-focus` (a list above the form, say), it
  focuses nothing: the mark has the focus.

  ## Placed groups

  A `:standard` form mounted with a `:body` slot draws that slot in place of its groups, inside the
  one `<form>`, and the page puts each group where it wants with `MishkaGervaz.Form.Web.Live.group/1`.
  The header, notices, upload section, form errors and submit row stay where they are; the fields
  no group holds are drawn after the slot. While the form loads, and when the reader may not use
  it, the slot is still drawn, outside the `<form>`, so the page around the groups never goes away.
  A `:wizard` or `:tabs` form ignores the slot.

  ## The page's markup in a step

  A `:wizard` or `:tabs` form mounted with an `:in_step` slot draws each entry in the panel of the
  step it names, after the step's groups and their notices, given the form as the `:body` slot is
  (see "The page's markup in a step" in `MishkaGervaz.Form.Web.Live`). An entry naming a step the
  form has not raises an `ArgumentError`. A `:standard` form ignores the slot.

  ## Two-axis composition

    * **Template** (this module) — *where* things go: groups, steps,
      notices, submit area.
    * **UI adapter** (e.g. `MishkaGervaz.UIAdapters.Tailwind`) — *how*
      things look: every concrete element (`field_group`, `alert`,
      `button`, `step_indicator`, …) is dispatched through
      `MishkaGervaz.Helpers.dynamic_component/1`, which forwards to the
      adapter declared on the resource.

  ## Field-type dispatch

  `render_field/1` delegates per-type rendering to modules under
  `MishkaGervaz.Form.Types.Field.*` (e.g.
  `MishkaGervaz.Form.Types.Field.Hidden`,
  `MishkaGervaz.Form.Types.Field.Relation`). Built-in types are wired
  through `render_input/4`; custom types implement
  `MishkaGervaz.Form.Behaviours.FieldType` and are referenced directly
  in the field DSL (`field :foo, MyApp.FieldTypes.Color`).

  ## Input scoping

  `render_input/4` puts `:table_id` — the UI adapter's name for the scope a control belongs to —
  on the base assigns of every field, alongside the `:id` taken from the Phoenix form field. The
  adapter's searchable controls (`search_select`, `load_more_select`, `multi_select`, `combobox`,
  `string_list_input`) build their wrapper id from that scope plus the field name, so two forms on
  one page may share a field name without their ids colliding.

  `render_string_list_input/4` sets the same scope itself, since it builds its assigns from the
  template assigns rather than from that base.

  ## Upload progress

  `render_upload_entries/1` sets its track width with an inline `style="width: N%"` rather than a
  Tailwind width class, as does `MishkaGervaz.UIAdapters.Tailwind.upload_progress/1`.

  See `MishkaGervaz.Form.Behaviours.Template`,
  `MishkaGervaz.Form.Behaviours.FieldType`,
  `MishkaGervaz.Behaviours.UIAdapter`,
  `MishkaGervaz.Helpers`, and
  `MishkaGervaz.Form.Web.UploadHelpers`.
  """

  @behaviour MishkaGervaz.Form.Behaviours.Template
  use Phoenix.Component
  use MishkaGervaz.Messages
  alias Phoenix.LiveView.JS

  import MishkaGervaz.Helpers,
    only: [
      get_ui_label: 1,
      dynamic_component: 1,
      resolve_label: 1,
      has_value?: 1,
      find_by_name: 2,
      resolve_ui_label: 1,
      resolve_dynamic: 2,
      resolve_translated_options: 1,
      search_text: 1,
      translate_options: 1,
      translate_text: 1,
      accessible?: 2,
      format_filesize: 1
    ]

  import MishkaGervaz.Form.Web.UploadHelpers, only: [has_uploads?: 1, namespaced_upload_name: 2]

  alias MishkaGervaz.Form.Types.Field.DateTime, as: DateTimeField
  alias MishkaGervaz.Form.Types.Field.Nested
  alias MishkaGervaz.Form.Types.Field.Time, as: TimeField
  alias MishkaGervaz.Form.Web.Events.StepHandler
  alias MishkaGervaz.Form.Web.State
  alias MishkaGervaz.Form.Web.UploadHelpers
  alias MishkaGervaz.LatePicks
  alias MishkaGervaz.UIAdapters.Tailwind

  @impl true
  def name, do: :standard

  @impl true
  def label, do: dgettext("mishka_gervaz", "Standard Form")

  @impl true
  def icon, do: "hero-document-text"

  @impl true
  def render(assigns) do
    assigns =
      assigns
      |> assign(:init_js, resolve_js_hook(assigns, :on_init))
      |> assign(:placed?, placed?(assigns))

    ~H"""
    <div
      id={@static.id <> "-form-wrapper"}
      data-dirty={to_string(@state.dirty? == true)}
      phx-mounted={@init_js}
      hidden={@state.loading == :denied and not @placed?}
    >
      <script :type={Phoenix.LiveView.ColocatedHook} name=".DrawnAnew">
        export default {
          // LiveView leaves the value of the input that has the focus alone, so typing is not
          // lost to a redraw. A form that is drawn anew (a record read again, a Discard) is not
          // such a redraw: the value kept there would be posted as a change nobody made.
          beforeUpdate(next) {
            const box = document.activeElement;
            this.box = null;
            if (next.dataset.drawn === this.el.dataset.drawn || !this.el.contains(box)) return;
            this.box = box;
            const drawn = box.id && next.querySelector("#" + CSS.escape(box.id));
            if (drawn) drawn.setAttribute("phx-patch-focused", "");
          },
          updated() {
            const box = this.box;
            this.box = null;
            if (box && box.isConnected && box.matches("input:not([type=checkbox]):not([type=radio]), textarea"))
              if (box.value !== box.defaultValue) box.value = box.defaultValue;
          }
        }
      </script>
      <%= cond do %>
        <% @state.loading == :denied -> %>
          <%= if @placed? do %>
            {render_slot(@body, placed_form(assigns))}
          <% end %>
        <% @state.loading in [:loaded, :loading] and @state.form -> %>
          <%= if @state.static.layout_mode in [:wizard, :tabs] do %>
            {render_step_indicator(assigns)}
          <% end %>

          <.form
            for={@state.form}
            id={@static.id <> "-form"}
            class={get_in_map(@static, [:theme, :form_class])}
            data-drawn={"#{@state.opened || 0}-#{@state.loading}"}
            phx-hook=".DrawnAnew"
            phx-mounted={panel_focus_js(@static.id <> "-form")}
            phx-change="validate"
            phx-submit="save"
            phx-target={@myself}
            multipart={has_uploads?(@static)}
            novalidate
          >
            <LatePicks.mark picks={@state.picks} />
            {render_notices_at(assigns, :form_top)}
            {render_notices_at(assigns, :before_header)}
            {render_form_header(assigns)}
            {render_notices_at(assigns, :after_header)}
            {render_notices_at(assigns, :before_groups)}

            <%= cond do %>
              <% @placed? -> %>
                {render_slot(@body, placed_form(assigns))}
                {render_ungrouped(assigns)}
              <% @state.static.layout_mode == :standard -> %>
                {render_groups(assigns)}
              <% true -> %>
                {render_steps(assigns)}
            <% end %>

            {render_uploads_section(assigns)}
            {render_notices_at(assigns, :before_submit)}
            {render_form_errors(assigns)}
            {render_step_moved(assigns)}
            {render_failed_save(assigns)}
            {render_submit(assigns)}
            {render_notices_at(assigns, :form_bottom)}
          </.form>
          <MishkaGervaz.Question.window
            question={assigns[:question]}
            id={@static.id <> "-question"}
            ui={@static.ui_adapter}
            target={@myself}
          />
          {render_form_footer(assigns)}
          {render_notices_at(assigns, :form_footer)}
        <% @placed? -> %>
          {render_slot(@body, placed_form(assigns))}
        <% true -> %>
          {render_loading(assigns)}
      <% end %>
    </div>
    """
  end

  # A page that mounts the form with a `:body` slot places the groups itself, in a `:standard` form.
  defp placed?(%{body: [_ | _], static: %{layout_mode: :standard}}), do: true
  defp placed?(_assigns), do: false

  # What the `:body` slot is given: what `MishkaGervaz.Form.Web.Live.group/1` needs to draw a group.
  defp placed_form(assigns) do
    %{
      __changed__: nil,
      static: assigns.static,
      state: assigns.state,
      myself: assigns[:myself],
      uploads: assigns[:uploads] || %{}
    }
  end

  # A form drawn in an open panel's body focuses the field the panel focuses as it opens: its current
  # step's first field, or its own first one. Outside a panel, in a hidden one, or in one whose mark
  # stands outside the form, nothing is focused.
  defp panel_focus_js(form_id) do
    body = ~s|[data-role="gervaz-panel-body"]|
    form = " #" <> form_id

    JS.focus_first(
      to:
        body <>
          ":not(:has([data-panel-focus]))" <>
          form <>
          ", " <>
          body <> form <> " [data-panel-focus]"
    )
  end

  # The fields no group holds, drawn after a placed body as `render_groups/1` draws them after the
  # groups.
  defp render_ungrouped(assigns) do
    grouped = MapSet.new(Enum.flat_map(assigns.static.groups, &Map.get(&1, :fields, [])))
    ungrouped = Enum.reject(assigns.static.fields, &MapSet.member?(grouped, &1.name))
    assigns = assign(assigns, :ungrouped_fields, ungrouped)

    ~H"""
    <%= if @ungrouped_fields != [] do %>
      {render_notices_at(assigns, :before_fields)}
      {render_group_fields(assigns, @ungrouped_fields, nil)}
    <% end %>
    """
  end

  @doc """
  The form while its record loads: the UI adapter's spinner over a "Loading…" label, in a box at
  least 280px tall, marked `data-role="gervaz-form-loading"`.
  """
  @impl true
  def render_loading(assigns) do
    assigns = assign(assigns, :ui, assigns.static.ui_adapter)

    ~H"""
    <div
      data-role="gervaz-form-loading"
      role="status"
      class="flex min-h-[280px] flex-col items-center justify-center p-8 text-center"
    >
      <.dynamic_component module={@ui} function={:spinner} size={:lg} />
      <p class="mt-2 text-[12.5px] font-medium text-[#8a877f]">
        {dgettext("mishka_gervaz", "Loading…")}
      </p>
    </div>
    """
  end

  @impl true
  def render_field(%{field: %{type: :hidden} = field} = assigns) do
    assigns =
      assigns
      |> assign(:form_field, assigns.state.form[field.name])
      |> assign(:value, form_shown_value(:hidden, assigns.state.form, field.name))

    ~H"""
    <input
      type="hidden"
      id={@form_field.id}
      name={@form_field.name}
      value={@value}
      data-role="gervaz-hidden-field"
    />
    """
  end

  def render_field(assigns) do
    field = assigns.field
    form = assigns.state.form
    label = get_ui_label(field)

    {key_errors, errors} =
      assigns.state.errors
      |> Map.get(field.name, [])
      |> Enum.split_with(&match?({_key, _message}, &1))

    {key_errors, errors} = place_key_errors(field, key_errors, errors, assigns.state)

    assigns =
      assigns
      |> assign(:field_config, field)
      |> assign(:form_field, form[field.name])
      |> assign(:label, label)
      |> assign(:errors, Enum.map(errors, &MishkaGervaz.Errors.label_message(&1, label)))
      |> assign(:key_errors, key_errors)
      |> assign(:ui, assigns.static.ui_adapter)

    render_field_by_type(assigns)
  end

  # An error on one key of a map field (`{key, message}`, see
  # `MishkaGervaz.Form.Web.Events.SubmitHandler.format_form_errors/1`) is drawn under that key's
  # input in a `:key_map` field, joined to the key's label, and handed to a field type of its own
  # that draws its keys as `:key_errors`. Any other field shows it with its own errors, joined to
  # the key's name.
  defp place_key_errors(%{type: type} = field, key_errors, errors, state)
       when type == :key_map or (is_atom(type) and not is_nil(type)) do
    if keyed?(type),
      do: {placed_key_errors(field, key_errors, state), errors},
      else: {%{}, errors ++ named_key_errors(key_errors)}
  end

  defp place_key_errors(_field, key_errors, errors, _state),
    do: {%{}, errors ++ named_key_errors(key_errors)}

  # A `:key_map`, and a field type of its own whose `key_errors?/0` says it draws each key's errors.
  defp keyed?(:key_map), do: true

  defp keyed?(type),
    do: MishkaGervaz.Helpers.exports?(type, :key_errors?, 0) and type.key_errors?() == true

  defp placed_key_errors(field, key_errors, state) do
    labels =
      Map.new(MishkaGervaz.Form.Types.Field.KeyMap.keys(field, state), fn key ->
        {to_string(key.name),
         translate_text(key.label || MishkaGervaz.Helpers.humanize(key.name))}
      end)

    Enum.reduce(key_errors, %{}, fn {key, message}, acc ->
      name = to_string(key)
      labelled = MishkaGervaz.Errors.label_message(message, labels[name] || humanize_key(key))
      Map.update(acc, name, [labelled], &(&1 ++ [labelled]))
    end)
  end

  defp named_key_errors(key_errors) do
    Enum.map(key_errors, fn {key, message} ->
      MishkaGervaz.Errors.label_message(message, key_name(to_string(key)))
    end)
  end

  # Only a key that reads as a word names its message. One made of an id or a path, such as
  # `"0193…-….sku"`, is for the field type to find its box by and says nothing to a reader.
  defp key_name(key), do: if(key =~ ~r/\A\p{L}[\p{L}\d]*(_[\p{L}\d]+)*\z/u, do: humanize_key(key))

  defp humanize_key(key),
    do: key |> to_string() |> String.replace("_", " ") |> String.capitalize()

  @doc """
  One group through the UI adapter's `field_group`, or nothing when none of its fields is shown.
  The adapter is given the group's label and its `ui` `description`, both translated.

  A group declared `collapsed true` is drawn collapsible and closed, whether or not it also says
  `collapsible true`: a group that starts closed can always be opened. A collapsed group opens
  when one of its fields shows an error, and again on each refused save, so a failed save never
  hides the error inside it.
  """
  @impl true
  def render_group(assigns) do
    group = assigns.group
    mode = assigns.state.mode
    group_fields = Map.get(group, :resolved_fields, [])

    visible_fields =
      Enum.filter(group_fields, fn field ->
        accessible?(field, assigns.state) and show_on_mode?(field, mode)
      end)

    if visible_fields == [] do
      ~H""
    else
      group_class = get_in(group, [:ui, :class])

      collapsed = Map.get(group, :collapsed, false)

      assigns =
        assigns
        |> assign(:group_label, translate_text(Map.get(group, :resolved_label)))
        |> assign(:group_description, translate_text(get_in(group, [:ui, :description])))
        |> assign(:group_fields, group_fields)
        |> assign(:group_columns, get_in(group, [:ui, :columns]))
        |> assign(:ui, assigns.static.ui_adapter)
        |> assign(:collapsible, collapsed or Map.get(group, :collapsible, false))
        |> assign(:collapsed, collapsed)
        |> assign(:open_on_error, collapsed and group_has_errors?(visible_fields, assigns.state))
        |> assign(:open_id, open_id(assigns.static, group, assigns.state))
        |> assign(:has_group_class, not is_nil(group_class))
        |> assign(:group_class, group_class || "")

      ~H"""
      <div data-group={@group.name}>
        <%= if @has_group_class do %>
          <.dynamic_component
            module={@ui}
            function={:field_group}
            label={@group_label}
            description={@group_description}
            class={@group_class}
            collapsible={@collapsible}
            collapsed={@collapsed}
          >
            <span :if={@open_on_error} id={@open_id} hidden phx-mounted={open_group()} />
            {render_group_fields(assigns, @group_fields, @group_columns)}
          </.dynamic_component>
        <% else %>
          <.dynamic_component
            module={@ui}
            function={:field_group}
            label={@group_label}
            description={@group_description}
            collapsible={@collapsible}
            collapsed={@collapsed}
          >
            <span :if={@open_on_error} id={@open_id} hidden phx-mounted={open_group()} />
            {render_group_fields(assigns, @group_fields, @group_columns)}
          </.dynamic_component>
        <% end %>
      </div>
      """
    end
  end

  defp group_has_errors?(fields, %{errors: errors}) when is_map(errors) and errors != %{},
    do: Enum.any?(fields, &(Map.get(errors, &1.name, []) not in [[], nil, ""]))

  defp group_has_errors?(_fields, _state), do: false

  defp open_group, do: JS.set_attribute({"open", ""}, to: {:closest, "details"})

  # The mark that opens a collapsed group holding an error is named after the refused saves, so each
  # refusal opens the group again, even one the reader closed since.
  defp open_id(static, group, state),
    do: "#{static.id}-group-#{group.name}-opened-#{Map.get(state, :failed_saves) || 0}"

  @doc """
  The steps of a wizard or tabs form, through the UI adapter's `step_indicator`.

  A `:tabs` form draws them as tabs (`tabs: true`): each a button sending `goto_step`, those the
  reader may open listed in `navigable` (`MishkaGervaz.Form.Web.Events.StepHandler.open_steps/1`:
  every step with `navigation :free` or on a saved record, the steps already visited while a
  record is made with `:sequential`), each naming the panel of its step, `"<id>-step-<name>"`.
  """
  @impl true
  def render_step_indicator(assigns) do
    steps = assigns.static.steps

    step_data =
      Enum.map(steps, fn step ->
        %{
          name: step.name,
          label: translate_text(Map.get(step, :resolved_label, to_string(step.name))),
          icon: get_in_map(step, [:ui, :icon]),
          status: Map.get(assigns.state.step_states, step.name, :pending)
        }
      end)

    assigns =
      assigns
      |> assign(:step_data, step_data)
      |> assign(:current_step, assigns.state.current_step)
      |> assign(:tabs?, assigns.static.layout_mode == :tabs)
      |> assign(:navigable, StepHandler.open_steps(assigns.state))
      |> assign(:ui, assigns.static.ui_adapter)

    ~H"""
    <div
      data-role="gervaz-form-steps"
      class={[
        "mb-6",
        "in-data-[role=gervaz-panel-body]:sticky in-data-[role=gervaz-panel-body]:top-0 in-data-[role=gervaz-panel-body]:z-[1] in-data-[role=gervaz-panel-body]:-mx-5 in-data-[role=gervaz-panel-body]:bg-white in-data-[role=gervaz-panel-body]:px-5 in-data-[role=gervaz-panel-body]:pt-3",
        "in-data-[role=gervaz-panel-body]:before:pointer-events-none in-data-[role=gervaz-panel-body]:before:absolute in-data-[role=gervaz-panel-body]:before:inset-x-0 in-data-[role=gervaz-panel-body]:before:-top-5 in-data-[role=gervaz-panel-body]:before:h-5 in-data-[role=gervaz-panel-body]:before:bg-white"
      ]}
    >
      <.dynamic_component
        :if={!@tabs?}
        module={@ui}
        function={:step_indicator}
        steps={@step_data}
        current_step={@current_step}
      />
      <.dynamic_component
        :if={@tabs?}
        module={@ui}
        function={:step_indicator}
        steps={@step_data}
        current_step={@current_step}
        tabs={true}
        id={@static.id}
        navigable={@navigable}
        target={@myself}
      />
    </div>
    """
  end

  # Draws the groups in order, then the fields no group holds, with the `:before_fields` notices
  # ahead of those fields. They stand apart by the gap the rows of a group keep, so a group's first
  # label never touches the last field of the group above it.
  defp render_groups(assigns) do
    groups = assigns.static.groups

    if groups == [] do
      ~H"""
      {render_notices_at(assigns, :before_fields)}
      {render_group_fields(assigns, @static.fields, nil)}
      """
    else
      visible_groups = Enum.filter(groups, &accessible?(&1, assigns.state))

      grouped_names =
        groups
        |> Enum.flat_map(&Map.get(&1, :fields, []))
        |> MapSet.new()

      ungrouped_fields =
        Enum.reject(assigns.static.fields, &MapSet.member?(grouped_names, &1.name))

      assigns =
        assigns
        |> assign(:all_groups, visible_groups)
        |> assign(:ungrouped_fields, ungrouped_fields)

      ~H"""
      <div data-role="gervaz-form-groups" class="space-y-4">
        <%= for group <- @all_groups do %>
          <% group_assigns = assign(assigns, :group, group) %>
          {render_notices_at(assigns, {:before_group, group.name})}
          {render_group(group_assigns)}
          {render_notices_at(assigns, {:after_group, group.name})}
        <% end %>
        <%= if @ungrouped_fields != [] do %>
          {render_notices_at(assigns, :before_fields)}
          {render_group_fields(assigns, @ungrouped_fields, nil)}
        <% end %>
      </div>
      """
    end
  end

  # A wizard or tabs form draws every step's groups and hides all but the current step, so the
  # inputs of the other steps stay in the form: what was typed into them, a password key included,
  # is kept and sent with each change and with the save, and a file picked on an earlier step is
  # still uploaded by the save.
  defp render_steps(%{static: %{steps: []}} = assigns), do: render_groups(assigns)

  defp render_steps(assigns) do
    groups = Enum.filter(assigns.static.groups, &accessible?(&1, assigns.state))

    steps =
      for step <- assigns.static.steps,
          do: {step, State.Helpers.groups_for_step(groups, assigns.static.steps, step.name)}

    assigns =
      assigns
      |> assign(:steps, steps)
      |> assign(:tabs?, assigns.static.layout_mode == :tabs)
      |> assign(:in_step, in_step_entries(assigns))

    ~H"""
    <div>
      <div
        :for={{step, groups} <- @steps}
        id={@static.id <> "-step-" <> to_string(step.name)}
        data-step={step.name}
        role={@tabs? && "tabpanel"}
        aria-labelledby={@tabs? && @static.id <> "-tab-" <> to_string(step.name)}
        hidden={step.name != @state.current_step}
        data-panel-focus={step.name == @state.current_step and not focus_in?(assigns, groups)}
        data-role="gervaz-form-groups"
        class="space-y-4"
      >
        <%= for group <- groups do %>
          <% ga = assign(assigns, :group, group) %>
          {render_notices_at(assigns, {:before_group, group.name})}
          {render_group(ga)}
          {render_notices_at(assigns, {:after_group, group.name})}
        <% end %>
        <%= for entry <- Map.get(@in_step, step.name, []) do %>
          {render_slot(entry, placed_form(assigns))}
        <% end %>
      </div>
    </div>
    """
  end

  # Whether the page opens the form on the field `name` (`focus_field`), given as an atom or as the
  # string a URL carries.
  defp focus_field?(%{focus_field: asked}, name) when not is_nil(asked),
    do: to_string(asked) == to_string(name)

  defp focus_field?(_assigns, _name), do: false

  # Whether one of `groups` draws the field the page opens the form on, so its step leaves the focus
  # to that field.
  defp focus_in?(assigns, groups) do
    Enum.any?(assigns.static.fields, fn field ->
      focus_field?(assigns, field.name) and
        Enum.any?(groups, &(field.name in Map.get(&1, :fields, []))) and
        accessible?(field, assigns.state) and show_on_mode?(field, assigns.state.mode)
    end)
  end

  # The page's `:in_step` entries by the step they name, in their order.
  defp in_step_entries(%{in_step: [_ | _] = entries, static: %{steps: steps, id: id}}) do
    names = Enum.map(steps, & &1.name)

    Enum.group_by(entries, fn %{name: name} ->
      (name in names && name) ||
        raise ArgumentError,
              "the form #{inspect(id)} has no step #{inspect(name)} for its :in_step slot, it has " <>
                inspect(names)
    end)
  end

  defp in_step_entries(_assigns), do: %{}

  @doc false
  def render_form_header(assigns) do
    case assigns.static.header do
      nil ->
        ~H""

      header ->
        if chrome_visible?(header, assigns.state) do
          do_render_form_header(assigns, header)
        else
          ~H""
        end
    end
  end

  defp do_render_form_header(assigns, header) do
    case header.render do
      fun when is_function(fun, 1) ->
        fun.(assigns)

      fun when is_function(fun, 2) ->
        fun.(assigns, assigns.state)

      _ ->
        title = resolve_dynamic(header.title, assigns.state)
        description = resolve_dynamic(header.description, assigns.state)

        if is_nil(title) and is_nil(description) do
          ~H""
        else
          assigns =
            assigns
            |> assign(:header_title, title)
            |> assign(:header_description, description)
            |> assign(:header_icon, header.icon)
            |> assign(:header_class, header.class)
            |> assign(:ui, assigns.static.ui_adapter)

          ~H"""
          <.dynamic_component
            module={@ui}
            function={:form_header}
            title={@header_title}
            description={@header_description}
            icon={@header_icon}
            class={@header_class}
          />
          """
        end
    end
  end

  @doc false
  def render_form_footer(assigns) do
    case assigns.static.footer do
      nil ->
        ~H""

      footer ->
        if chrome_visible?(footer, assigns.state) do
          do_render_form_footer(assigns, footer)
        else
          ~H""
        end
    end
  end

  defp do_render_form_footer(assigns, footer) do
    case footer.render do
      fun when is_function(fun, 1) ->
        fun.(assigns)

      fun when is_function(fun, 2) ->
        fun.(assigns, assigns.state)

      _ ->
        content = resolve_dynamic(footer.content, assigns.state)

        if is_nil(content) do
          ~H""
        else
          assigns =
            assigns
            |> assign(:footer_content, content)
            |> assign(:footer_class, footer.class)
            |> assign(:ui, assigns.static.ui_adapter)

          ~H"""
          <.dynamic_component
            module={@ui}
            function={:form_footer}
            content={@footer_content}
            class={@footer_class}
          />
          """
        end
    end
  end

  @doc """
  Draws `state.form_errors`, the messages of a failed save that no field shows, as one `:error`
  alert above the submit row. Draws nothing when there are none.
  """
  def render_form_errors(%{state: %{form_errors: [_ | _] = messages}} = assigns) do
    assigns =
      assigns
      |> assign(:form_error_messages, messages)
      |> assign(:ui, assigns.static.ui_adapter)

    ~H"""
    <div id={@static.id <> "-form-errors"} tabindex="-1" class="mb-4 outline-none">
      <.dynamic_component module={@ui} function={:alert} type={:error} icon="hero-exclamation-circle">
        <p :for={message <- @form_error_messages}>{message}</p>
      </.dynamic_component>
    </div>
    """
  end

  def render_form_errors(assigns), do: ~H""

  @doc """
  After a wizard or tabs form moved to another step (Next, Back, a tab, or a `step` the page
  passed), a hidden mark named after `state.step_moves` whose `phx-mounted` focuses the first field
  of the step moved to, its container `"<id>-step-<name>"`, so the focus never falls to the page.
  The form as it first opens draws none. It is drawn before the mark of a refused save, so a save
  refused on another step's field still moves the reader to that field.
  """
  def render_step_moved(%{state: %{step_moves: moves, current_step: step}} = assigns)
      when is_integer(moves) and moves > 0 and not is_nil(step) do
    assigns =
      assign(
        assigns,
        :step_moved_js,
        JS.focus_first(to: "#" <> assigns.static.id <> "-step-" <> to_string(step))
      )

    ~H"""
    <span id={"#{@static.id}-step-moved-#{@state.step_moves}"} hidden phx-mounted={@step_moved_js} />
    """
  end

  def render_step_moved(assigns), do: ~H""

  @doc """
  After a refused save, a hidden mark named after `state.failed_focus` whose `phx-mounted` moves the
  reader to what stopped the save: it focuses the first field with an error, in the order the form
  draws them (the groups of the current step in their order, then the fields no group holds), which
  scrolls it into view; with no field showing one, it focuses the messages above the submit row.

  A browser scrolls to the caret of a text box and not to its end, which leaves the messages under a
  tall one out of view. For a `:textarea` and a `:json` the move therefore ends on those messages,
  the box `"<field's id>-error"`, whatever the UI adapter draws in it; one Shift+Tab leads back into
  the text box.

  Each refusal draws a mark with a new id, so LiveView mounts it again and the reader is moved
  again, even to the same field. Each field's cell is `"<id>-field-<name>"`.
  """
  def render_failed_save(%{state: %{failed_focus: count}} = assigns)
      when is_integer(count) and count > 0 do
    assigns =
      assigns
      |> assign(:failed_save_js, failed_save_js(assigns.static, assigns.state))
      |> assign(:failed_save_count, count)

    ~H"""
    <span
      :if={@failed_save_js}
      id={"#{@static.id}-failed-save-#{@failed_save_count}"}
      hidden
      phx-mounted={@failed_save_js}
    />
    """
  end

  def render_failed_save(assigns), do: ~H""

  defp failed_save_js(static, state) do
    case first_failed_field(static, state) do
      nil when state.form_errors != [] -> JS.focus(to: "##{static.id}-form-errors")
      nil -> nil
      field -> focus_reason(JS.focus_first(to: "##{static.id}-field-#{field.name}"), field, state)
    end
  end

  defp focus_reason(js, %{type: type, name: name}, state) when type in [:textarea, :json] do
    reason = "##{state.form[name].id}-error"

    js
    |> JS.set_attribute({"tabindex", "-1"}, to: reason)
    |> JS.focus(to: reason)
  end

  defp focus_reason(js, _field, _state), do: js

  defp first_failed_field(static, %{errors: errors} = state)
       when is_map(errors) and errors != %{} do
    static
    |> drawn_fields(state)
    |> Enum.find(fn field ->
      field.type != :hidden and accessible?(field, state) and
        show_on_mode?(field, state.mode) and Map.get(errors, field.name) not in [nil, [], ""]
    end)
  end

  defp first_failed_field(_static, _state), do: nil

  # The fields in the order the form draws them: a form without groups draws its fields; a wizard or
  # tabs form only the groups of the current step; a standard form its groups, then the fields no
  # group holds.
  defp drawn_fields(%{groups: []} = static, _state), do: static.fields

  defp drawn_fields(%{layout_mode: mode, steps: [_ | _] = steps} = static, state)
       when mode in [:wizard, :tabs] do
    static.groups
    |> Enum.filter(&accessible?(&1, state))
    |> State.Helpers.groups_for_step(steps, state.current_step)
    |> Enum.flat_map(&Map.get(&1, :resolved_fields, []))
  end

  defp drawn_fields(static, state) do
    grouped = MapSet.new(Enum.flat_map(static.groups, &Map.get(&1, :fields, [])))

    grouped_fields =
      static.groups
      |> Enum.filter(&accessible?(&1, state))
      |> Enum.flat_map(&Map.get(&1, :resolved_fields, []))

    grouped_fields ++ Enum.reject(static.fields, &MapSet.member?(grouped, &1.name))
  end

  @doc false
  def render_notices_at(assigns, position) do
    notices =
      assigns.static.notices
      |> Enum.filter(&(&1.position == position))
      |> Enum.filter(&notice_visible?(&1, assigns.state))

    assigns = assign(assigns, :notices_at_position, notices)

    ~H"""
    <%= for notice <- @notices_at_position do %>
      {render_notice(assigns, notice)}
    <% end %>
    """
  end

  defp render_notice(assigns, notice) do
    case notice.render do
      fun when is_function(fun, 1) ->
        assigns
        |> assign(:notice, notice)
        |> fun.()

      fun when is_function(fun, 2) ->
        assigns_with = assign(assigns, :notice, notice)
        fun.(assigns_with, assigns.state)

      _ ->
        title = resolve_dynamic(notice.title, assigns.state)
        content = resolve_dynamic(notice.content, assigns.state)
        notice_ui = notice.ui || %{}

        assigns =
          assigns
          |> assign(:notice_type, notice.type)
          |> assign(:notice_title, title)
          |> assign(:notice_content, content)
          |> assign(:notice_icon, notice.icon)
          |> assign(:notice_dismissible, notice.dismissible)
          |> assign(:notice_name, notice.name)
          |> assign(:notice_class, Map.get(notice_ui, :class))
          |> assign(:ui, assigns.static.ui_adapter)

        ~H"""
        <div class="mb-4">
          <.dynamic_component
            module={@ui}
            function={:alert}
            type={@notice_type}
            title={@notice_title}
            content={@notice_content}
            icon={@notice_icon}
            dismissible={@notice_dismissible}
            dismiss_event="dismiss_notice"
            dismiss_value={to_string(@notice_name)}
            phx_target={@myself}
            class={@notice_class}
          />
        </div>
        """
    end
  end

  defp notice_visible?(notice, state) do
    cond do
      not chrome_visible?(notice, state) ->
        false

      MapSet.member?(state.dismissed_notices || MapSet.new(), notice.name) ->
        false

      not step_match?(notice, state) ->
        false

      not bind_to_active?(notice, state) ->
        false

      is_function(notice.show_when, 1) ->
        notice.show_when.(state)

      true ->
        true
    end
  end

  defp chrome_visible?(entity, state) do
    restricted_ok? =
      case Map.get(entity, :restricted) do
        true -> state.master_user?
        fun when is_function(fun, 1) -> not fun.(state)
        _ -> true
      end

    visible_ok? =
      case Map.get(entity, :visible) do
        false -> false
        fun when is_function(fun, 1) -> fun.(state)
        _ -> true
      end

    restricted_ok? and visible_ok?
  end

  defp step_match?(%{only_steps: nil}, _state), do: true
  defp step_match?(%{only_steps: []}, _state), do: true

  defp step_match?(%{only_steps: steps}, %{current_step: current}) when is_list(steps),
    do: current in steps

  defp step_match?(_, _), do: true

  defp bind_to_active?(%{bind_to: nil}, _state), do: true

  defp bind_to_active?(%{bind_to: :validation}, state) do
    has_form_errors?(state) or has_field_errors?(state) or has_changeset_errors?(state)
  end

  defp bind_to_active?(%{bind_to: :dirty}, %{dirty?: dirty?}), do: dirty? == true

  defp bind_to_active?(%{bind_to: :uploads}, %{upload_state: upload_state})
       when is_map(upload_state) do
    Enum.any?(upload_state, fn
      {_k, %{errors: errs}} when is_list(errs) -> errs != []
      _ -> false
    end)
  end

  defp bind_to_active?(_, _), do: true

  defp has_form_errors?(%{form_errors: errors}) when is_list(errors), do: errors != []
  defp has_form_errors?(_), do: false

  defp has_field_errors?(%{errors: errors}) when is_map(errors) do
    Enum.any?(errors, fn
      {_k, v} when is_list(v) -> v != []
      {_k, v} when is_binary(v) -> v != ""
      _ -> false
    end)
  end

  defp has_field_errors?(_), do: false

  defp has_changeset_errors?(%{form: %{source: %{submitted_once?: true} = source}}) do
    case source do
      %{errors: errors} when is_list(errors) -> errors != []
      _ -> false
    end
  end

  defp has_changeset_errors?(_), do: false

  defp render_group_fields(assigns, fields, group_columns) do
    columns = group_columns || assigns.static.layout_columns
    mode = assigns.state.mode

    visible_fields =
      Enum.filter(fields, fn field ->
        accessible?(field, assigns.state) and show_on_mode?(field, mode)
      end)

    {col_class, grid_columns} =
      if group_columns do
        shown = min(group_columns, max(length(visible_fields), 1))
        {group_col_class(shown), shown}
      else
        {global_col_class(columns), columns}
      end

    assigns =
      assigns
      |> assign(:col_class, col_class)
      |> assign(:grid_columns, grid_columns)
      |> assign(:render_fields, visible_fields)

    ~H"""
    <div class={@col_class}>
      <%= for field <- @render_fields do %>
        <% field_assigns = assign(assigns, :field, field) %>
        <div
          id={"#{@static.id}-field-#{field.name}"}
          data-panel-focus={focus_field?(assigns, field.name)}
          class={field_span_class(get_in_map(field, [:ui, :span]), @grid_columns)}
        >
          {render_field(field_assigns)}
        </div>
      <% end %>
    </div>
    """
  end

  defp group_col_class(1), do: "grid grid-cols-1 gap-4"
  defp group_col_class(2), do: "grid grid-cols-1 sm:grid-cols-2 gap-4"
  defp group_col_class(3), do: "grid grid-cols-1 sm:grid-cols-3 gap-4"
  defp group_col_class(4), do: "grid grid-cols-1 sm:grid-cols-2 md:grid-cols-4 gap-4"
  defp group_col_class(_), do: "grid grid-cols-1 gap-4"

  defp global_col_class(1), do: "grid grid-cols-1 gap-4"
  defp global_col_class(2), do: "grid grid-cols-1 md:grid-cols-2 gap-4"
  defp global_col_class(3), do: "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4"
  defp global_col_class(4), do: "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4"
  defp global_col_class(_), do: "grid grid-cols-1 gap-4"

  # Draws one control per declared key through the UI adapter, reading each held value under
  # either a string or an atom key: one column on a narrow screen, two from `sm` up, so a select's
  # longest option is not cut short on a phone. A `:textarea` key, and one with `span: 2`, takes
  # the whole row.
  defp key_map_inputs(assigns) do
    assigns =
      assigns
      |> assign_new(:label_id, fn -> nil end)
      |> assign_new(:drawn, fn -> opened(assigns) end)
      |> assign_new(:key_errors, fn -> %{} end)
      |> assign_new(:error_class, fn -> nil end)
      |> assign_new(:aria_invalid, fn -> false end)
      |> assign_new(:aria_describedby, fn -> nil end)
      |> assign_new(:picker, fn -> nil end)

    ~H"""
    <div
      class="grid grid-cols-1 gap-2.5 sm:grid-cols-2"
      role={@label_id && "group"}
      aria-labelledby={@label_id}
      aria-invalid={@aria_invalid && "true"}
      aria-describedby={@aria_describedby}
    >
      <div :for={key <- @keys} class={key_span_class(key)}>
        <label
          class="mb-[5px] block text-[10px] font-bold text-[#8a877f]"
          for={"#{@input_id}_#{key.name}"}
        >
          {translate_text(key.label || MishkaGervaz.Helpers.humanize(key.name))}<span
            :if={key.required}
            class="ms-0.5 text-[#e5484d]"
          >*</span>
        </label>
        <div
          data-invalid={Map.get(@key_errors, to_string(key.name), []) != [] && "true"}
          class={
            Map.get(@key_errors, to_string(key.name), []) != [] &&
              "rounded-[11px] ring-1 ring-[#f0dcd8]"
          }
        >
          {key_map_input(
            @ui,
            key,
            "#{@input_name}[#{key.name}]",
            "#{@input_id}_#{key.name}",
            Map.get(@held, to_string(key.name), Map.get(@held, key.name)),
            @drawn,
            @picker,
            error_state(
              "#{@input_id}_#{key.name}",
              Map.get(@key_errors, to_string(key.name), [])
            )
          )}
        </div>
        <.dynamic_component
          :if={Map.get(@key_errors, to_string(key.name), []) != []}
          module={@ui}
          function={:field_error}
          id={"#{@input_id}_#{key.name}-error"}
          errors={Map.get(@key_errors, to_string(key.name))}
          {(@error_class && %{class: @error_class}) || %{}}
        />
      </div>
    </div>
    """
  end

  defp opened(%{state: %{opened: opened}}) when is_integer(opened), do: opened
  defp opened(_assigns), do: 0

  # Each row's controls are drawn with the row count in `drawn`, so a row added or removed draws
  # every password key of the list anew rather than leaving one typed into a row that moved.
  defp key_list_rows(assigns) do
    assigns =
      assigns
      |> assign_new(:label_id, fn -> nil end)
      |> assign_new(:row_label, fn -> nil end)
      |> assign_new(:drawn, fn -> opened(assigns) end)
      |> assign_new(:picker, fn -> nil end)

    ~H"""
    <div
      class="space-y-[9px]"
      role={@label_id && "group"}
      aria-labelledby={@label_id}
      aria-invalid={@aria_invalid && "true"}
      aria-describedby={@aria_describedby}
    >
      <div
        :for={{row, index} <- Enum.with_index(@rows)}
        class="rounded-[11px] border border-[#ecebe6] bg-[#fbfbf9] p-3"
        role="group"
        aria-labelledby={"#{@input_id}_#{index}_row_label"}
      >
        <div class="mb-2 flex items-center justify-between gap-3">
          <span
            id={"#{@input_id}_#{index}_row_label"}
            class="min-w-0 truncate text-[10px] font-bold text-[#a8a5a0]"
          >
            {MishkaGervaz.Form.Types.Field.KeyList.row_label(@row_label, row, index)}
          </span>
          <button
            :if={@editable?}
            type="button"
            phx-target={@target}
            class="inline-flex h-6 shrink-0 items-center rounded-[7px] px-2 text-[11px] font-semibold text-[#c0392b] transition-colors hover:bg-[#fdf4f3]"
            {row_event(@owner, :remove, index)}
          >
            {@remove_label || dgettext("mishka_gervaz", "Remove")}
          </button>
        </div>
        <.key_map_inputs
          ui={@ui}
          keys={@keys}
          held={row}
          input_name={"#{@input_name}[#{index}]"}
          input_id={"#{@input_id}_#{index}"}
          drawn={"#{@drawn}-#{length(@rows)}"}
          picker={@picker && %{@picker | path: "#{@picker.path}.#{index}"}}
        />
      </div>

      <input :if={@editable?} type="hidden" name={"#{@input_name}[_empty]"} value="1" />

      <button
        :if={@editable?}
        type="button"
        phx-target={@target}
        class="inline-flex h-9 w-full items-center justify-center rounded-[11px] border border-dashed border-[#dcdbf5] bg-[#f7f6fd] text-[11.5px] font-semibold text-[#4f4bcc] transition-colors hover:border-[#c3c1f0] hover:bg-[#f2f1fc]"
        {row_event(@owner, :add, nil)}
      >
        {@add_label || dgettext("mishka_gervaz", "+ Add")}
      </button>
    </div>
    """
  end

  # The phx-click attributes for a key list's add and remove buttons: `add_nested`/`remove_nested`
  # for a top-level list, `add_key_row`/`remove_key_row` for one nested inside a row.
  defp row_event(%{kind: :top, field: field}, :add, _index),
    do: %{"phx-click" => "add_nested", "phx-value-field" => field}

  defp row_event(%{kind: :top, field: field}, :remove, index),
    do: %{
      "phx-click" => "remove_nested",
      "phx-value-field" => field,
      "phx-value-index" => index
    }

  defp row_event(%{kind: :sub} = owner, :add, _index),
    do: %{
      "phx-click" => "add_key_row",
      "phx-value-field" => owner.field,
      "phx-value-index" => owner.index,
      "phx-value-sub" => owner.sub
    }

  defp row_event(%{kind: :sub} = owner, :remove, index),
    do: %{
      "phx-click" => "remove_key_row",
      "phx-value-field" => owner.field,
      "phx-value-index" => owner.index,
      "phx-value-sub" => owner.sub,
      "phx-value-row" => index
    }

  defp row_event(_no_owner, _which, _index), do: %{}

  # A `:select` key in `:search` mode of a top-level key map or key list row, drawn as the search
  # picker: `picker` names its place (`field`, or `field.index` for a row) for
  # `MishkaGervaz.Form.Web.Events.KeyPickerHandler`, and carries the open list the form state keeps
  # for that place in `relation_options`. Its hidden input posts the value under the row's own name.
  defp key_map_input(
         ui,
         %{type: :select, mode: :search} = key,
         name,
         id,
         value,
         _drawn,
         %{} = picker,
         error_state
       ) do
    path = "#{picker.path}.#{key.name}"
    data = Map.get(picker.lists, path, %{})
    options = MishkaGervaz.Form.Web.Events.KeyPickerHandler.options(key)
    current = if value in [nil, ""], do: "", else: to_string(value)

    picked =
      options
      |> MishkaGervaz.Form.Web.DataLoader.RelationLoader.flat_options()
      |> Enum.filter(fn {_label, option} -> to_string(option) == current end)

    %{
      __changed__: nil,
      module: ui,
      function: :search_select,
      name: name,
      filter_name: path,
      table_id: picker.form_id,
      id: id,
      value: current,
      options: Map.get(data, :options, []),
      selected_options: picked,
      placeholder: translate_text(key.placeholder) || dgettext("mishka_gervaz", "Search..."),
      has_more?: Map.get(data, :has_more?, false),
      loading?: false,
      dropdown_open?: Map.get(data, :dropdown_open?, false) and not picker.readonly?,
      disabled: picker.readonly?,
      search_term: Map.get(data, :search_term),
      drawn: Map.get(data, :drawn, 0),
      search_event: nil,
      min_chars: 1,
      clearable: not key.required and not picker.readonly?,
      myself: picker.target
    }
    |> Map.merge(Map.new(error_state))
    |> dynamic_component()
  end

  # Renders any other key's control through the adapter, from an assigns map built here.
  defp key_map_input(ui, key, name, id, value, drawn, _picker, error_state) do
    control =
      %{__changed__: nil, module: ui, name: name, id: id, value: value}
      |> Map.merge(key_map_control(key, value))
      |> Map.merge(Map.new(error_state))
      |> dynamic_component()

    case Map.get(key, :type) do
      type when type in [:checkbox, :toggle] -> boolean_box(control)
      :password -> password_box(control, "#{id}-box-#{drawn}")
      _type -> control
    end
  end

  # A password key is drawn without its value, so the client is told to leave the box alone and keep
  # what is typed into it. The box's id carries `drawn`, the form's `opened` count, so each start
  # over draws it anew and empty.
  defp password_box(control, id) do
    assigns = %{control: control, id: id}

    ~H"""
    <div id={@id} phx-update="ignore">{@control}</div>
    """
  end

  # A checkbox or toggle, centred in the 44px height of the inputs beside it. One with a note beside
  # it grows with the note's lines.
  defp boolean_box(control, note \\ nil)

  defp boolean_box(control, nil) do
    assigns = %{control: control}

    ~H"""
    <div data-role="gervaz-boolean-control" class="flex h-11 items-center">{@control}</div>
    """
  end

  defp boolean_box(control, _note) do
    assigns = %{control: control}

    ~H"""
    <div data-role="gervaz-boolean-control" class="flex min-h-11 items-center py-1">{@control}</div>
    """
  end

  # The adapter assigns a key's type asks for: which component draws it, and its options.
  defp key_map_control(%{type: :toggle}, value),
    do: %{function: :toggle_input, checked: ticked?(value)}

  defp key_map_control(%{type: :checkbox}, value),
    do: %{
      function: :checkbox,
      value: "true",
      checked: ticked?(value),
      hidden_input: true,
      label: nil
    }

  defp key_map_control(%{type: :select} = key, _value) do
    options = translate_options(key.options)
    %{function: :select, options: options, prompt: key_select_prompt(key.placeholder, options)}
  end

  defp key_map_control(%{type: :textarea} = key, _value),
    do: %{function: :textarea, rows: 2, placeholder: translate_text(key.placeholder)}

  defp key_map_control(%{type: :number} = key, _value),
    do: %{function: :number_input, type: "text", placeholder: translate_text(key.placeholder)}

  defp key_map_control(%{type: :password} = key, _value),
    do: %{
      function: :password_input,
      value: nil,
      autocomplete: "off",
      placeholder: translate_text(key.placeholder)
    }

  # A map or a list held under a `:json` key is shown as the `:json` field type shows one; a text
  # control cannot draw it.
  defp key_map_control(%{type: :json} = key, value),
    do: %{
      function: :text_input,
      value: encode_json_value(value),
      placeholder: translate_text(key.placeholder)
    }

  defp key_map_control(key, _value),
    do: %{function: :text_input, placeholder: translate_text(key.placeholder)}

  defp ticked?(value), do: value in [true, "true", "on"]

  # A select key's empty choice reads its placeholder, or "Choose" when it sets none or one that
  # names one of its own options, so a row that holds nothing never looks as if that option were
  # chosen.
  defp key_select_prompt(placeholder, options) do
    choose = dgettext("mishka_gervaz", "Choose")

    case placeholder |> option_label() |> String.trim() do
      "" -> choose
      text -> if option_text?(options, text), do: choose, else: text
    end
  end

  defp option_text?(options, text) do
    wanted = search_text(text)
    options |> option_texts() |> Enum.any?(&(search_text(&1) == wanted))
  end

  defp option_texts(options) when is_list(options), do: Enum.flat_map(options, &option_text/1)
  defp option_texts(_options), do: []

  defp option_text({_group, [_ | _] = grouped}), do: option_texts(grouped)
  defp option_text({label, value}), do: [option_label(label), option_label(value)]
  defp option_text([{_key, _value} | _] = option), do: option |> Map.new() |> option_text()
  defp option_text(%{} = option), do: Enum.map([option[:label], option[:value]], &option_label/1)
  defp option_text(value), do: [option_label(value)]

  defp option_label(text) when is_binary(text), do: translate_text(text)
  defp option_label(text) when is_function(text, 0), do: option_label(text.())
  defp option_label(nil), do: ""

  defp option_label(value) do
    if String.Chars.impl_for(value), do: to_string(value), else: ""
  end

  # A field that spans N columns takes the whole row while the grid has fewer columns than N (one
  # on a phone), and N columns from the breakpoint where every grid of this template has them: a
  # bare `col-span-N` on a one-column grid would make the browser add N-1 implicit columns and
  # squeeze every other field.
  defp nested_span_class(nil), do: nil
  defp nested_span_class(1), do: "col-span-1"
  defp nested_span_class(2), do: "col-span-full md:col-span-2"
  defp nested_span_class(3), do: "col-span-full lg:col-span-3"
  defp nested_span_class(4), do: "col-span-full lg:col-span-4"
  defp nested_span_class(_), do: nil

  # A field never spans more columns than its grid ever has: `span 2` on a one-column form is one
  # column wide, so the browser adds no implicit column that squeezes the fields beside it.
  defp field_span_class(nil, _grid_columns), do: nil
  defp field_span_class(span, grid_columns), do: nested_span_class(min(span, grid_columns))

  # A key of a key map takes the whole row of its two-column grid when it is a `:textarea` or says
  # `span: 2`.
  defp key_span_class(%{type: :textarea}), do: "sm:col-span-2"
  defp key_span_class(%{span: 2}), do: "sm:col-span-2"
  defp key_span_class(_key), do: ""

  # What the submit reads while it runs: its `loading_label`, "Uploading…" while a chosen file has
  # not reached the server yet, which the save sends or waits for, and "Saving…" otherwise.
  defp busy_label(%{loading_label: label}, _assigns) when not is_nil(label),
    do: resolve_label(label)

  defp busy_label(_button, assigns) do
    if files_to_send?(assigns),
      do: dgettext("mishka_gervaz", "Uploading…"),
      else: dgettext("mishka_gervaz", "Saving…")
  end

  defp files_to_send?(%{static: %{uploads: [_ | _] = uploads, id: id}} = assigns) do
    refs = assigns[:uploads] || %{}

    Enum.any?(uploads, fn upload ->
      case refs[namespaced_upload_name(upload.name, id)] do
        %{entries: entries} -> Enum.any?(entries, &(not &1.done?))
        _none -> false
      end
    end)
  end

  defp files_to_send?(_assigns), do: false

  defp working_label(%{loading_label: label}) when not is_nil(label), do: resolve_label(label)
  defp working_label(_button), do: dgettext("mishka_gervaz", "Working…")

  # What Next reads while it runs: its step's `ui` `loading_label`, "Saving…" on a step that saves
  # and "Working…" on any other.
  defp next_busy_label(%{steps: [_ | _] = steps}, %{current_step: current} = state) do
    step = Enum.find(steps, &(&1.name == current))

    cond do
      step && step[:ui][:loading_label] -> resolve_label(step.ui.loading_label)
      StepHandler.step_saves?(state) -> dgettext("mishka_gervaz", "Saving…")
      true -> dgettext("mishka_gervaz", "Working…")
    end
  end

  defp next_busy_label(_static, _state), do: dgettext("mishka_gervaz", "Working…")

  defp render_submit(%{static: %{submit_visible?: false}, state: %{mode: :create}} = assigns) do
    ~H""
  end

  defp render_submit(%{static: %{submit_external?: true}} = assigns) do
    ~H""
  end

  defp render_submit(assigns) do
    submit = assigns.static.submit
    mode = assigns.state.mode
    state = assigns.state

    submit_button = if mode == :create, do: submit[:create], else: submit[:update]
    cancel_button = submit[:cancel]
    discard_button = submit[:discard]

    show_submit =
      submit_button != nil and
        evaluate_button_active(submit_button, state) and
        evaluate_button_visible(submit_button, state) and
        not evaluate_button_restricted(submit_button, state)

    show_cancel =
      cancel_button != nil and
        evaluate_button_active(cancel_button, state) and
        evaluate_button_visible(cancel_button, state) and
        not evaluate_button_restricted(cancel_button, state)

    show_discard =
      discard_button != nil and state.dirty? == true and
        evaluate_button_active(discard_button, state) and
        evaluate_button_visible(discard_button, state) and
        not evaluate_button_restricted(discard_button, state)

    submit_label =
      if show_submit,
        do: resolve_dynamic(submit_button[:label], state) || dgettext("mishka_gervaz", "Submit"),
        else: ""

    cancel_label =
      if show_cancel,
        do: resolve_dynamic(cancel_button[:label], state) || dgettext("mishka_gervaz", "Cancel"),
        else: ""

    submit_disabled = show_submit and evaluate_button_disabled(submit_button, state)
    cancel_disabled = show_cancel and evaluate_button_disabled(cancel_button, state)

    cancel_js =
      assigns
      |> resolve_js_hook(:on_cancel)
      |> JS.push("cancel", target: assigns.myself)

    assigns =
      assigns
      |> assign(:submit_label, submit_label)
      |> assign(:submit_busy_label, busy_label(submit_button, assigns))
      |> assign(:discard_busy_label, working_label(discard_button))
      |> assign(:cancel_busy_label, working_label(cancel_button))
      |> assign(:next_busy_label, next_busy_label(assigns.static, state))
      |> assign(:cancel_label, cancel_label)
      |> assign(:show_discard, show_discard)
      |> assign(
        :discard_label,
        show_discard &&
          (resolve_dynamic(discard_button[:label], state) || dgettext("mishka_gervaz", "Discard"))
      )
      |> assign(
        :discard_disabled,
        show_discard and evaluate_button_disabled(discard_button, state)
      )
      |> assign(:submit_confirm, show_submit && browser_confirm(submit_button[:confirm]))
      |> assign(:cancel_confirm, show_cancel && dirty_confirm(cancel_button, state))
      |> assign(:discard_confirm, show_discard && dirty_confirm(discard_button, state))
      |> assign(:show_submit, show_submit)
      |> assign(:show_cancel, show_cancel)
      |> assign(:submit_disabled, submit_disabled)
      |> assign(:cancel_disabled, cancel_disabled)
      |> assign(:stepwise?, stepwise?(assigns.static))
      |> assign(:free_next?, free_next?(assigns.static))
      |> assign(:last_step?, last_step?(assigns))
      |> assign(:first_step?, first_step?(assigns))
      |> assign(:alternatives, alternatives_for(assigns.static, state, submit_disabled))
      |> assign(:alt_menu_id, assigns.static.id <> "-submit-alternatives")
      |> assign(:ui, assigns.static.ui_adapter)
      |> assign(:cancel_js, cancel_js)

    ~H"""
    <div
      data-role="gervaz-form-submit"
      class={[
        "mt-6 flex items-center justify-end",
        "in-data-[role=gervaz-panel-body]:sticky in-data-[role=gervaz-panel-body]:bottom-0 in-data-[role=gervaz-panel-body]:z-[1] in-data-[role=gervaz-panel-body]:-mx-5 in-data-[role=gervaz-panel-body]:border-t in-data-[role=gervaz-panel-body]:border-[#f0efea] in-data-[role=gervaz-panel-body]:bg-white in-data-[role=gervaz-panel-body]:px-5 in-data-[role=gervaz-panel-body]:py-4",
        "in-data-[role=gervaz-panel-body]:after:pointer-events-none in-data-[role=gervaz-panel-body]:after:absolute in-data-[role=gervaz-panel-body]:after:inset-x-0 in-data-[role=gervaz-panel-body]:after:-bottom-5 in-data-[role=gervaz-panel-body]:after:h-5 in-data-[role=gervaz-panel-body]:after:bg-white"
      ]}
    >
      <div class="flex flex-wrap items-center justify-end gap-[14px]">
        <.dynamic_component
          :if={@show_cancel}
          module={@ui}
          function={:button}
          label={@cancel_label}
          loading_label={@cancel_busy_label}
          type="button"
          class="px-1.5 py-2 text-[13px] font-semibold text-[#8a877f] transition-colors hover:text-[#1b1a18] max-[640px]:min-h-11"
          disabled={@cancel_disabled}
          data_confirm={@cancel_confirm || nil}
          phx_click={@cancel_js}
          phx_target={@myself}
        />

        <button
          :if={@show_discard}
          type="button"
          data-role="gervaz-discard"
          data-confirm={@discard_confirm || nil}
          disabled={@discard_disabled}
          phx-click="discard"
          phx-target={@myself}
          class={[
            "inline-flex h-[42px] items-center gap-[7px] rounded-[11px] border border-[#ecebe6] bg-white px-[15px] text-[12.5px] font-semibold text-[#5c5a54] transition-colors hover:bg-[#f7f6f3] disabled:cursor-not-allowed disabled:opacity-60 max-[640px]:h-11",
            Tailwind.working_class()
          ]}
        >
          <Tailwind.working label={@discard_busy_label}>{@discard_label}</Tailwind.working>
        </button>

        <.dynamic_component
          :if={@stepwise?}
          module={@ui}
          function={:step_navigation}
          can_go_back={not @first_step?}
          is_last_step={@last_step?}
          next_loading_label={@next_busy_label}
          phx_target={@myself}
        />

        <.dynamic_component
          :if={@free_next? and not @last_step?}
          module={@ui}
          function={:step_navigation}
          can_go_back={false}
          is_last_step={false}
          next_submits={false}
          phx_target={@myself}
        />

        <span :if={@show_submit and (not @stepwise? or @last_step?)} class="relative flex">
          <button
            type="submit"
            disabled={@submit_disabled}
            data-confirm={@submit_confirm || nil}
            class={[
              "inline-flex h-[42px] items-center gap-2 px-[18px] text-[12.5px] font-bold text-white transition-opacity max-[640px]:h-11",
              (@alternatives == [] && "rounded-[11px]") || "rounded-s-[11px]",
              "disabled:cursor-wait disabled:opacity-70 [&.phx-submit-loading]:opacity-100!",
              Tailwind.working_class(),
              if(@submit_disabled,
                do: "cursor-not-allowed bg-[#c3c0b8]",
                else:
                  "bg-[linear-gradient(140deg,#6d69e6,#4f4bcc)] shadow-[0_5px_14px_rgba(79,75,204,0.28)] hover:opacity-95"
              )
            ]}
          >
            <Tailwind.working label={@submit_busy_label}>
              <svg
                width="15"
                height="15"
                viewBox="0 0 24 24"
                fill="none"
                stroke="currentColor"
                stroke-width="2.2"
                stroke-linecap="round"
                stroke-linejoin="round"
              >
                <path d="M20 6 9 17l-5-5" />
              </svg>
              {@submit_label}
            </Tailwind.working>
          </button>

          <button
            :if={@alternatives != []}
            type="button"
            id={@alt_menu_id <> "-toggle"}
            phx-click={JS.toggle(to: "#" <> @alt_menu_id)}
            title={dgettext("mishka_gervaz", "Other ways to create this")}
            class="grid h-[42px] w-8 flex-none place-items-center rounded-e-[11px] border-s border-white/25 bg-[linear-gradient(140deg,#6d69e6,#4f4bcc)] text-white hover:opacity-95 max-[640px]:h-11 max-[640px]:w-11"
          >
            <svg
              width="12"
              height="12"
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              stroke-width="2.6"
              stroke-linecap="round"
              stroke-linejoin="round"
            >
              <path d="m6 9 6 6 6-6" />
            </svg>
          </button>

          <div
            :if={@alternatives != []}
            id={@alt_menu_id}
            phx-hook=".AltMenu"
            phx-click-away={JS.hide(to: "#" <> @alt_menu_id)}
            phx-window-keydown={JS.hide(to: "#" <> @alt_menu_id)}
            phx-key="escape"
            class="absolute bottom-[50px] end-0 z-50 hidden w-[268px] rounded-[13px] border border-[#ecebe6] bg-white p-1.5 shadow-[0_18px_46px_rgba(20,18,26,.22)]"
          >
            <.alternative :for={alt <- @alternatives} alt={alt} />
            <%!-- While the menu is shown, its Escape is taken in the capture phase on the window,
            before LiveView's own window bindings, so a drawer or window around the form does not
            close (or ask to) on the same key. Hidden, it lets every key through. --%>
            <script :type={Phoenix.LiveView.ColocatedHook} name=".AltMenu">
              export default {
                mounted() {
                  this.escape = (e) => {
                    if (e.key !== "Escape" || e.isComposing || this.el.getClientRects().length === 0) return;
                    e.preventDefault();
                    e.stopImmediatePropagation();
                    this.js().hide(this.el);
                    document.getElementById(this.el.id + "-toggle")?.focus();
                  };

                  window.addEventListener("keydown", this.escape, true);
                },
                destroyed() {
                  window.removeEventListener("keydown", this.escape, true);
                }
              }
            </script>
          </div>
        </span>
      </div>
    </div>
    """
  end

  # A cancel or discard button asks its `confirm` only while the form holds changes.
  defp dirty_confirm(button, %{dirty?: true}), do: browser_confirm(button[:confirm])
  defp dirty_confirm(_button, _state), do: nil

  # A `confirm` the browser asks through `data-confirm`; a question for the question window is
  # asked by the form's save instead.
  defp browser_confirm(confirm) do
    if MishkaGervaz.Question.question?(confirm), do: nil, else: resolve_label(confirm)
  end

  # A wizard, and a tabs form whose steps open in order, move with Back and Next and save on their
  # last step; a tabs form with `navigation :free` saves from any tab.
  defp stepwise?(%{layout_mode: :wizard}), do: true
  defp stepwise?(%{layout_mode: :tabs, layout_navigation: navigation}), do: navigation != :free
  defp stepwise?(_static), do: false

  defp free_next?(%{layout_mode: :tabs, layout_navigation: :free, layout_free_next?: true}),
    do: true

  defp free_next?(_static), do: false

  defp alternatives_for(%{submit_alternatives: alternatives}, %{mode: :create}, false)
       when is_list(alternatives),
       do: alternatives

  defp alternatives_for(%{submit_alternatives: alternatives}, %{mode: :create}, true)
       when is_list(alternatives),
       do: Enum.filter(alternatives, &Map.has_key?(&1, :navigate))

  defp alternatives_for(_static, _state, _submit_disabled), do: []

  attr :alt, :map, required: true

  defp alternative(%{alt: %{navigate: path}} = assigns) do
    assigns = assign(assigns, :path, path)

    ~H"""
    <.link
      id={@alt.id}
      navigate={@path}
      class="flex w-full items-start gap-2.5 rounded-[9px] p-[9px] text-start hover:bg-[#f6f5f2]"
    >
      <.alternative_text alt={@alt} />
    </.link>
    """
  end

  defp alternative(assigns) do
    ~H"""
    <button
      type="submit"
      id={@alt.id}
      name={@alt.name}
      value={@alt.value}
      class="flex w-full items-start gap-2.5 rounded-[9px] p-[9px] text-start hover:bg-[#f6f5f2]"
    >
      <.alternative_text alt={@alt} />
    </button>
    """
  end

  attr :alt, :map, required: true

  defp alternative_text(assigns) do
    ~H"""
    <span class="min-w-0 flex-1">
      <span class="block text-[12px] font-semibold text-[#1b1a18]">{@alt.label}</span>
      <span
        :if={@alt[:description]}
        class="mt-0.5 block text-[10.5px] font-medium leading-[1.45] text-[#6d6a63]"
      >
        {@alt.description}
      </span>
    </span>
    """
  end

  defp render_uploads_section(assigns) do
    uploads = assigns.static.uploads

    if is_list(uploads) and uploads != [] do
      inline_names =
        assigns.static.fields
        |> Enum.filter(fn f -> f.type == :upload end)
        |> MapSet.new(fn f -> f.name end)

      remaining = Enum.reject(uploads, fn u -> u.name in inline_names end)

      if remaining == [] do
        ~H""
      else
        ui = assigns.static.ui_adapter
        upload_items = build_upload_items(remaining, assigns)
        assigns = assigns |> assign(:upload_items, upload_items) |> assign(:ui, ui)

        ~H"""
        <div class="space-y-4 mt-4">
          <%= for item <- @upload_items do %>
            <% ua = build_upload_assigns(assigns, item) %>
            {render_upload_by_style(ua)}
          <% end %>
        </div>
        """
      end
    else
      ~H""
    end
  end

  defp build_upload_items(uploads, assigns) do
    Enum.reduce(uploads, [], fn upload_config, acc ->
      ns_name = namespaced_upload_name(upload_config.name, assigns.static.id)
      upload_ref = assigns.uploads[ns_name]

      if upload_ref do
        [%{config: upload_config, ref: upload_ref, ns_name: ns_name} | acc]
      else
        acc
      end
    end)
    |> Enum.reverse()
  end

  defp build_upload_assigns(assigns, item) do
    assigns
    |> assign(:upload_config, item.config)
    |> assign(:upload, item.ref)
    |> assign(:ns_name, item.ns_name)
    |> assign(:style, item.config[:style] || :dropzone)
    |> assign(:existing_files, Map.get(assigns.state.existing_files, item.config.name, []))
    |> assign(:ui, assigns.static.ui_adapter)
  end

  # Draws one field: the adapter's `field_wrapper` — label, errors and the field's `ui.description`
  # help text — around the control `render_input/4` builds for its type. A field waiting on a parent
  # (`depends_on`) gets a skeleton or a prompt in place of the control instead.
  defp render_field_by_type(assigns) do
    ui = assigns.ui
    field = assigns.field_config
    form_field = assigns.form_field
    label = assigns.label
    errors = assigns.errors

    assigns =
      assigns
      |> assign(:label_id, form_field.id <> "-label")
      |> assign(:error_id, form_field.id <> "-error")
      |> assign_error_state(form_field.id, errors)
      |> assign(:wrapper_classes, wrapper_classes(field, assigns.static))

    if field_disabled?(field, assigns.state) do
      is_loading = relation_loading?(field, assigns.state)
      disabled_prompt = get_disabled_prompt(field, assigns.static.fields, is_loading)

      assigns =
        assigns
        |> assign(:wrapper_label, label)
        |> assign(:wrapper_errors, errors)
        |> assign(:wrapper_required, Map.get(field, :required, false))
        |> assign(
          :wrapper_description,
          resolve_dynamic(get_in_map(field, [:ui, :description]), assigns.state)
        )
        |> assign(:disabled_prompt, disabled_prompt)
        |> assign(:is_loading, is_loading)

      ~H"""
      <.dynamic_component
        module={@ui}
        function={:field_wrapper}
        label={@wrapper_label}
        label_id={@label_id}
        description={@wrapper_description}
        errors={@wrapper_errors}
        error_id={@error_id}
        required={@wrapper_required}
        {@wrapper_classes}
      >
        <div
          :if={@is_loading}
          data-role="gervaz-field-skeleton"
          aria-busy="true"
          class="flex h-11 w-full items-center rounded-[11px] border border-[#f0efea] bg-[#faf9f6] px-[14px]"
        >
          <span class="h-[9px] w-2/5 animate-pulse rounded-full bg-[#f2f1ec]" aria-hidden="true" />
          <span class="sr-only">{@disabled_prompt}</span>
        </div>

        <div
          :if={!@is_loading}
          class="flex h-11 w-full cursor-not-allowed items-center gap-2 rounded-[11px] border border-[#ecebe6] bg-[#f6f5f2] px-[14px] text-[13px] font-medium text-[#8a877f]"
        >
          {@disabled_prompt}
        </div>
      </.dynamic_component>
      """
    else
      assigns =
        assigns
        |> assign(:wrapper_label, label)
        |> assign(:wrapper_errors, errors)
        |> assign(:wrapper_required, Map.get(field, :required, false))
        |> assign(
          :wrapper_description,
          resolve_dynamic(get_in_map(field, [:ui, :description]), assigns.state)
        )
        |> assign(:wrapper_for, labelled_control(field, form_field, assigns))
        |> assign(:wrapper_group, grouped_control?(field))
        |> assign(:rendered_input, render_input(ui, field, form_field, assigns))

      ~H"""
      <.dynamic_component
        module={@ui}
        function={:field_wrapper}
        label={@wrapper_label}
        field_name={@wrapper_for}
        label_id={@label_id}
        description={@wrapper_description}
        errors={@wrapper_errors}
        error_id={@error_id}
        group={@wrapper_group}
        required={@wrapper_required}
        {@wrapper_classes}
      >
        {@rendered_input}
      </.dynamic_component>
      """
    end
  end

  # What ties a control to its error: `aria_invalid`, and `aria_describedby`, the id of the box its
  # messages stand in, `<control's id>-error`, while it has any.
  defp assign_error_state(assigns, id, errors), do: assign(assigns, error_state(id, errors))

  defp error_state(_id, []), do: [aria_invalid: false, aria_describedby: nil]
  defp error_state(id, _errors), do: [aria_invalid: true, aria_describedby: id <> "-error"]

  # The classes a field's wrapper is given: its `ui` `wrapper_class` as the wrapper's, its `ui`
  # `label_class`, else the form's `theme` `label_class`, as its label's, and the `theme`
  # `error_class` as its error messages'. Each is left out when not set, so the adapter's own
  # default stands.
  defp wrapper_classes(field, static) do
    label_class =
      get_in_map(field, [:ui, :label_class]) || get_in_map(static, [:theme, :label_class])

    [
      class: get_in_map(field, [:ui, :wrapper_class]),
      label_class: label_class,
      error_class: get_in_map(static, [:theme, :error_class])
    ]
    |> Enum.reject(fn {_key, value} -> is_nil(value) end)
    |> Map.new()
  end

  # The classes of a field's control: its `ui` `class`, else the form's `theme` `field_class`;
  # `nil` leaves the adapter's own.
  defp control_class(field, static),
    do: get_in_map(field, [:ui, :class]) || get_in_map(static, [:theme, :field_class])

  @grouped_controls [:string_list, :key_map, :key_list, :nested, :choice_cards, :segmented]
  @typed_types ~w(text email url tel number textarea)a
  @one_value_types ~w(password text email url tel hidden number textarea select date datetime time range search_select combobox)a

  # A control drawn as a group of elements, whose wrapper rings no box round the whole group.
  defp grouped_control?(%{type: type}), do: type in @grouped_controls

  # The id of the one element a field's label names: none for a control that is a group of
  # elements, named by the label's id instead, nor for a checkbox, which carries its own label.
  defp labelled_control(%{type: type}, _form_field, _assigns) when type in @grouped_controls,
    do: nil

  defp labelled_control(%{type: :checkbox}, _form_field, _assigns), do: nil

  defp labelled_control(%{type: type} = field, form_field, assigns)
       when type in [:file, :upload] do
    case UploadHelpers.find_upload_for_field(assigns.static, field.name) do
      %{name: name} ->
        upload_ref(assigns[:uploads][namespaced_upload_name(name, assigns.static.id)])

      nil ->
        form_field.id
    end
  end

  defp labelled_control(_field, form_field, _assigns), do: form_field.id

  defp upload_ref(%{ref: ref}), do: ref
  defp upload_ref(_no_upload), do: nil

  defp show_on_mode?(%{show_on: nil}, _mode), do: true
  defp show_on_mode?(%{show_on: mode}, mode), do: true
  defp show_on_mode?(%{show_on: _}, _mode), do: false
  defp show_on_mode?(_, _), do: true

  defp field_disabled?(%{depends_on: nil}, _state), do: false

  defp field_disabled?(%{depends_on: depends_on} = field, state) do
    parent = find_by_name(state.static.fields, depends_on)

    cond do
      parent && !accessible?(parent, state) -> false
      !has_value?(Map.get(state.field_values, depends_on)) -> true
      relation_loading?(field, state) -> true
      true -> false
    end
  end

  defp field_disabled?(_, _), do: false

  defp relation_loading?(%{type: :relation, name: name}, state) do
    case Map.get(state.relation_options, name) do
      %{loading?: true} -> true
      _ -> false
    end
  end

  defp relation_loading?(_, _), do: false

  defp get_disabled_prompt(field, all_fields, is_loading)

  defp get_disabled_prompt(_field, _all_fields, true),
    do: dgettext("mishka_gervaz", "Loading options...")

  defp get_disabled_prompt(%{ui: %{disabled_prompt: prompt}}, _, _) when is_binary(prompt),
    do: translate_text(prompt)

  defp get_disabled_prompt(%{ui: %{disabled_prompt: prompt}}, _, _) when is_function(prompt, 0),
    do: prompt.()

  defp get_disabled_prompt(%{depends_on: depends_on}, all_fields, _)
       when not is_nil(depends_on) do
    parent_label =
      case find_by_name(all_fields, depends_on) do
        nil -> nil
        parent -> resolve_ui_label(parent)
      end

    field_name = parent_label || translate_text(Phoenix.Naming.humanize(depends_on))
    dgettext("mishka_gervaz", "Select %{field} first", field: field_name)
  end

  defp render_input(ui, field, form_field, assigns) do
    field = MishkaGervaz.Form.Web.Events.Helpers.read_bounds(field, assigns.state)
    type = Map.get(field, :type, :text)

    debounce = get_in_map(field, [:ui, :debounce]) || assigns.static.debounce
    is_readonly = evaluate_readonly(field, assigns.state)
    extra = field_extra(field, assigns.state)

    base =
      assigns
      |> assign(:field, form_field)
      |> assign(:name, form_field.name)
      |> assign(:id, form_field.id)
      |> assign(:table_id, assigns.static.id)
      |> assign(:value, shown_value(type, assigns.state, field.name))
      |> assign(:placeholder, resolve_label(get_in_map(field, [:ui, :placeholder])))
      |> assign(:autocomplete, get_in_map(field, [:ui, :autocomplete]))
      |> assign(:disabled, is_readonly)
      |> assign(:module, ui)
      |> assign(:phx_debounce, debounce)
      |> assign(:extra, extra)
      |> put_present(:rows, get_in_map(field, [:ui, :rows]))
      |> put_present(:dir, Map.get(extra, :dir))
      |> put_present(:maxlength, Map.get(field, :max_length))
      |> put_present(:class, control_class(field, assigns.static))

    case type do
      :password ->
        base
        |> assign(:disabled, false)
        |> assign(:readonly, is_readonly)
        |> assign(:function, :password_input)
        |> assign(:required, required?(field))
        |> assign(:autocomplete, get_in_map(field, [:ui, :autocomplete]) || "new-password")
        |> put_units(field)
        |> dynamic_component()

      t when t in [:text, :email, :url, :tel, :hidden] ->
        base
        |> assign(:disabled, false)
        |> assign(:readonly, is_readonly)
        |> assign(:function, :text_input)
        |> assign(:type, to_string(t))
        |> assign(:required, required?(field))
        |> put_units(field)
        |> dynamic_component()

      :number ->
        base
        |> assign(:disabled, false)
        |> assign(:readonly, is_readonly)
        |> assign(:function, :number_input)
        |> assign(:type, "text")
        |> assign(:required, required?(field))
        |> put_present(:min, number_bound(Map.get(field, :min)))
        |> put_present(:max, number_bound(Map.get(field, :max)))
        |> put_present(:step, get_in_map(field, [:ui, :step]))
        |> put_units(field)
        |> dynamic_component()

      :textarea ->
        base
        |> assign(:disabled, false)
        |> assign(:readonly, is_readonly)
        |> assign(:function, :textarea)
        |> assign(:required, required?(field))
        |> dynamic_component()

      :select when field.mode == :search ->
        picker_input(ui, field, form_field, assigns)

      :select ->
        options = resolve_field_options(field, assigns.state)

        base
        |> assign(:function, :select)
        |> assign(:required, required?(field))
        |> assign(:options, options)
        |> assign(:prompt, MishkaGervaz.Form.Types.Field.Select.prompt(field))
        |> dynamic_component()

      kind when kind in [:choice_cards, :segmented] ->
        base
        |> assign(:function, choice_component(kind))
        |> assign(:options, choice_options(field, assigns.state))
        |> assign(:value, chosen_value(assigns.state.form, field.name))
        |> dynamic_component()

      :multi_select ->
        base
        |> assign(:options, choice_options(field, assigns.state))
        |> assign(:picked, picked_values(assigns.state.form, field.name))
        |> assign(:shown, Map.get(field, :page_size))
        |> render_multi_select()

      :checkbox ->
        form_value = Phoenix.HTML.Form.input_value(assigns.state.form, field.name)
        note = resolve_label(get_in_map(field, [:ui, :note]))

        base
        |> assign(:value, "true")
        |> assign(:checked, form_value in [true, "true"])
        |> assign(:hidden_input, true)
        |> assign(:function, :checkbox)
        |> put_present(:label, note)
        |> dynamic_component()
        |> boolean_box(note)

      :toggle ->
        form_value = Phoenix.HTML.Form.input_value(assigns.state.form, field.name)
        note = resolve_label(get_in_map(field, [:ui, :note]))

        base
        |> assign(:value, "true")
        |> assign(:checked, form_value in [true, "true"])
        |> assign(:function, :toggle_input)
        |> put_present(:note, note)
        |> dynamic_component()
        |> boolean_box(note)

      kind when kind in [:date, :datetime] ->
        base
        |> assign(:disabled, false)
        |> assign(:readonly, is_readonly)
        |> assign(:function, if(kind == :date, do: :date_input, else: :datetime_input))
        |> assign(:picker, %{month: Map.get(assigns.state.pickers || %{}, field.name)})
        |> assign(:field_name, field.name)
        |> assign(:target, assigns[:myself])
        |> assign(:min, DateTimeField.bound(field, :min, kind))
        |> assign(:max, DateTimeField.bound(field, :max, kind))
        |> put_present(:step, get_in_map(field, [:ui, :step]))
        |> put_present(:today, DateTimeField.today(field))
        |> put_present(:first_day_of_week, get_in_map(field, [:ui, :first_day_of_week]))
        |> on_clock(kind)

      :time ->
        base
        |> assign(:readonly, is_readonly)
        |> assign(:value, TimeField.shown(base.value))
        |> assign(:function, :time_input)
        |> put_present(:step, get_in_map(field, [:ui, :step]))
        |> dynamic_component()

      :range ->
        base
        |> assign(:function, :range_input)
        |> put_present(:min, number_bound(Map.get(field, :min)))
        |> put_present(:max, number_bound(Map.get(field, :max)))
        |> put_present(:step, get_in_map(field, [:ui, :step]))
        |> dynamic_component()

      :json ->
        raw_value = Phoenix.HTML.Form.input_value(assigns.state.form, field.name)

        empty = Map.get(field, :empty)

        json_value =
          case raw_value do
            v when not is_nil(v) and v == empty -> ""
            v when is_map(v) or is_list(v) -> Jason.encode!(v, pretty: true)
            v when is_binary(v) -> v
            nil -> ""
            v -> inspect(v)
          end

        base
        |> assign(:value, json_value)
        |> assign(:function, :json_editor)
        |> dynamic_component()

      :relation ->
        picker_input(ui, field, form_field, assigns)

      :search_select ->
        options = Map.get(assigns.state.relation_options, field.name, %{})

        base
        |> assign(:function, :search_select)
        |> assign(:options, Map.get(options, :options, []))
        |> assign(:empty_text, resolve_label(get_in_map(field, [:ui, :empty_text])))
        |> assign(:no_match_text, resolve_label(get_in_map(field, [:ui, :no_match_text])))
        |> assign(:search_term, Map.get(options, :search_term))
        |> dynamic_component()

      :combobox ->
        options = combobox_options(field, assigns.state)

        base
        |> assign(:function, :combobox)
        |> assign(:options, options)
        |> assign(:field_name, field.name)
        |> assign(:target, assigns[:myself])
        |> dynamic_component()

      :file ->
        render_upload_field(ui, field, form_field, assigns)

      :upload ->
        render_upload_field(ui, field, form_field, assigns)

      :string_list ->
        render_string_list_input(ui, field, form_field, assigns)

      :key_map ->
        render_key_map_input(field, form_field, assigns)

      :key_list ->
        render_key_list_input(field, form_field, assigns)

      :nested ->
        render_nested_input(ui, field, form_field, assigns)

      _ ->
        render_own_type(base, field)
    end
  end

  # A `:relation`, or a `:select` in `:search` mode, drawn by `Field.Relation.render_input/4` from
  # what the form state keeps of its list in `relation_options`.
  defp picker_input(ui, field, form_field, assigns) do
    state_assigns = %{
      form_field: form_field,
      form_id: assigns.static.id,
      myself: assigns[:myself],
      field_values: assigns.state.field_values,
      current_value: Phoenix.HTML.Form.input_value(assigns.state.form, field.name),
      readonly: evaluate_readonly(field, assigns.state),
      aria_invalid: assigns.aria_invalid,
      aria_describedby: assigns.aria_describedby
    }

    rel_data = Map.get(assigns.state.relation_options, field.name, %{})
    MishkaGervaz.Form.Types.Field.Relation.render_input(field, rel_data, state_assigns, ui)
  end

  # A `:multi_select` draws one checkbox per option, each named `name[]`, so a save sends the ticked
  # values as a list. An option's second line stands under its label. The empty value before them stands for none: with nothing ticked the save
  # still sends the field, as an empty list. A read-only field leaves it out, so its values are kept.
  # With `page_size` it shows that many options and every picked one; the others wait in the page,
  # `hidden`, until the "+N more" press shows them (`Phoenix.LiveView.JS`, kept across redraws).
  defp render_multi_select(assigns) do
    options =
      assigns.options
      |> Enum.with_index()
      |> Enum.map(fn {option, index} ->
        {option, index, more_option?(index, option, assigns.picked, assigns.shown)}
      end)

    assigns =
      assigns
      |> assign(:indexed, options)
      |> assign(:more, Enum.count(options, &elem(&1, 2)))

    ~H"""
    <div
      id={@id}
      role="group"
      aria-labelledby={@label_id}
      aria-invalid={@aria_invalid && "true"}
      aria-describedby={@aria_describedby}
      data-role="gervaz-multi-select"
      class="flex flex-col gap-2 py-1"
    >
      <input :if={!@disabled} type="hidden" name={@name <> "[]"} value="" />
      <div
        :for={{option, index, more?} <- @indexed}
        class="contents"
        data-role={more? && "gervaz-more-option"}
        hidden={more?}
      >
        <.dynamic_component
          module={@module}
          function={:checkbox}
          id={"#{@id}-#{index}"}
          name={@name <> "[]"}
          value={option.value}
          label={option.label}
          description={option.description}
          icon={option.icon}
          checked={option.value in @picked}
          disabled={@disabled}
        />
      </div>
      <button
        :if={@more > 0}
        type="button"
        data-role="gervaz-more-options"
        class="self-start rounded-[9px] px-[11px] py-1.5 text-[12px] font-bold text-[#4f4bcc] hover:bg-[#f2f1fc] focus-visible:ring-2 focus-visible:ring-[#c3c1f0] focus-visible:outline-none"
        phx-click={
          JS.remove_attribute("hidden", to: "##{@id} [data-role=gervaz-more-option]")
          |> JS.hide()
        }
      >
        {dgettext("mishka_gervaz", "+%{count} more", count: @more)}
      </button>
    </div>
    """
  end

  defp more_option?(_index, _option, _picked, nil), do: false
  defp more_option?(index, _option, _picked, shown) when index < shown, do: false
  defp more_option?(_index, option, picked, _shown), do: option.value not in picked

  defp choice_component(:choice_cards), do: :choice_cards
  defp choice_component(:segmented), do: :segmented_control

  # The options of a `:choice_cards`, `:segmented` or `:multi_select` field, with the second line and
  # the icon each may carry: a list, or a function of no arguments or of the form state, read on every draw.
  defp choice_options(%{options: options}, state) when is_function(options, 1),
    do: MishkaGervaz.Helpers.choice_options(options.(state))

  defp choice_options(%{options: options}, _state) when is_function(options, 0),
    do: MishkaGervaz.Helpers.choice_options(options.())

  defp choice_options(field, _state),
    do: MishkaGervaz.Helpers.choice_options(Map.get(field, :options))

  defp chosen_value(form, name) do
    case Phoenix.HTML.Form.input_value(form, name) do
      value when is_binary(value) or is_number(value) -> to_string(value)
      value when is_atom(value) and not is_nil(value) -> Atom.to_string(value)
      _none -> nil
    end
  end

  defp picked_values(form, name) do
    case Phoenix.HTML.Form.input_value(form, name) do
      values when is_list(values) -> for value <- values, scalar?(value), do: to_string(value)
      _not_a_list -> []
    end
  end

  defp scalar?(value), do: is_binary(value) or is_atom(value) or is_number(value)

  # The value a field's input shows. A field the person types into shows what they typed while an
  # error refers to it, so "1e5" refused stays "1e5" rather than the "100000" it was cast to. A
  # field that holds one value shows none when its params carry a map or a list instead, such as a
  # page drawn by an older form that had keys under the field sends, so the input draws empty
  # rather than crashing the form. A `Decimal` is shown as its plain digits, since HTML has no way
  # to draw the struct.
  defp shown_value(type, %{form: form} = state, name) when type in @typed_types do
    with [_ | _] <- Map.get(state.errors || %{}, name, []),
         %{params: %{} = params} <- form,
         typed when is_binary(typed) <- Map.get(params, to_string(name)) do
      typed
    else
      _no_error_or_typed -> form_shown_value(type, form, name)
    end
  end

  defp shown_value(type, %{form: form}, name), do: form_shown_value(type, form, name)

  defp form_shown_value(type, form, name) do
    case Phoenix.HTML.Form.input_value(form, name) do
      %Decimal{} = value -> Decimal.to_string(value, :normal)
      value when type in @one_value_types and is_list(value) -> nil
      value when type in @one_value_types and is_map(value) and not is_struct(value) -> nil
      value -> value
    end
  end

  # A field whose type is a module of its own, rather than a built-in token, is drawn by that
  # module's `render/2`; any other type is drawn as a text input.
  defp render_own_type(base, %{type: module, type_module: module} = field)
       when is_atom(module) and not is_nil(module) do
    if MishkaGervaz.Helpers.exports?(module, :render, 2),
      do: module.render(base, field),
      else: render_text_input(base)
  end

  defp render_own_type(base, _field), do: render_text_input(base)

  defp render_text_input(base),
    do: base |> assign(:function, :text_input) |> assign(:type, "text") |> dynamic_component()

  defp render_upload_field(ui, field, form_field, assigns) do
    upload_config = UploadHelpers.find_upload_for_field(assigns.static, field.name)

    if upload_config do
      ns_name = namespaced_upload_name(upload_config.name, assigns.static.id)
      upload_ref = assigns.uploads[ns_name]
      style = upload_config[:style] || :dropzone
      existing = Map.get(assigns.state.existing_files, upload_config.name, [])

      upload_assigns =
        assigns
        |> assign(:upload_config, upload_config)
        |> assign(:upload, upload_ref)
        |> assign(:ns_name, ns_name)
        |> assign(:style, style)
        |> assign(:existing_files, existing)
        |> assign(:ui, ui)

      render_upload_by_style(upload_assigns)
    else
      assigns
      |> assign(:module, ui)
      |> assign(:function, :text_input)
      |> assign(:name, form_field.name)
      |> assign(:id, form_field.id)
      |> assign(:value, "")
      |> assign(:type, "file")
      |> dynamic_component()
    end
  end

  defp render_string_list_input(ui, field, _form_field, assigns) do
    items =
      case Map.get(assigns.state.field_values, field.name) do
        list when is_list(list) ->
          list

        _ ->
          case Phoenix.HTML.Form.input_value(assigns.state.form, field.name) do
            list when is_list(list) -> Enum.reject(list, &is_nil/1)
            nil -> []
            "" -> []
            value when is_binary(value) -> [value]
          end
      end

    assigns
    |> assign(:module, ui)
    |> assign(:function, :string_list_input)
    |> assign(:items, items)
    |> assign(:table_id, assigns.static.id)
    |> assign(:field_name, to_string(field.name))
    |> assign(:disabled, evaluate_readonly(field, assigns.state))
    |> assign(:add_label, resolve_label(field.add_label) || dgettext("mishka_gervaz", "+ Add"))
    |> assign(
      :remove_label,
      resolve_label(field.remove_label) || dgettext("mishka_gervaz", "Remove")
    )
    |> assign(:placeholder, resolve_label(get_in_map(field, [:ui, :placeholder])))
    |> assign(:max_items, Map.get(field, :max_length))
    |> assign(:extra, get_in_map(field, [:ui, :extra]))
    |> assign(:focus_mark, Map.get(assigns.state.list_focus, field.name))
    |> assign(:target, assigns[:myself])
    |> dynamic_component()
  end

  # Draws a top-level `:key_map` field: one row of controls, under the field's own input name.
  defp render_key_map_input(field, form_field, assigns) do
    held = Phoenix.HTML.Form.input_value(assigns.state.form, field.name)

    assigns
    |> assign(:ui, assigns.static.ui_adapter)
    |> assign(:keys, MishkaGervaz.Form.Types.Field.KeyMap.keys(field, assigns.state))
    |> assign(:held, ((is_map(held) and not is_struct(held)) && held) || %{})
    |> assign(:input_name, form_field.name)
    |> assign(:input_id, form_field.id)
    |> assign(:key_errors, assigns[:key_errors] || %{})
    |> assign(:error_class, get_in_map(assigns.static, [:theme, :error_class]))
    |> assign(:picker, key_picker(field, assigns))
    |> key_map_inputs()
  end

  # What a top-level key map or key list hands its `:search` keys (`key_map_input/8`).
  defp key_picker(field, assigns) do
    %{
      path: to_string(field.name),
      lists: assigns.state.relation_options || %{},
      form_id: assigns.static.id,
      target: assigns[:myself],
      readonly?: evaluate_readonly(field, assigns.state)
    }
  end

  # Draws a top-level `:key_list` field over an `{:array, :map}` column: one row of controls per
  # entry, with add and remove buttons wired by `row_event/3`.
  defp render_key_list_input(field, form_field, assigns) do
    readonly? = evaluate_readonly(field, assigns.state)

    assigns
    |> assign(:ui, assigns.static.ui_adapter)
    |> assign(:keys, MishkaGervaz.Form.Types.Field.KeyList.keys(field, assigns.state))
    |> assign(
      :rows,
      MishkaGervaz.Form.Types.Field.KeyList.rows(
        Phoenix.HTML.Form.input_value(assigns.state.form, field.name)
      )
    )
    |> assign(:editable?, not readonly?)
    |> assign(:add_label, resolve_nested_label(field, :add_label, nil))
    |> assign(:remove_label, resolve_nested_label(field, :remove_label, nil))
    |> assign(:row_label, Map.get(field, :row_label))
    |> assign(:owner, %{kind: :top, field: to_string(field.name)})
    |> assign(:input_name, form_field.name)
    |> assign(:input_id, form_field.id)
    |> assign(:target, assigns[:myself])
    |> assign(:picker, key_picker(field, assigns))
    |> key_list_rows()
  end

  defp render_nested_input(ui, field, form_field, assigns) do
    nested_source = get_in_map(field, [:ui, :extra, :nested_source]) || :embedded

    if nested_source == :constrained_map do
      render_constrained_map_nested(field, assigns)
    else
      render_embedded_nested(ui, field, form_field, assigns)
    end
  end

  attr(:title, :string, required: true)
  attr(:removable, :boolean, required: true)
  attr(:remove_label, :string, required: true)
  attr(:target, :any, default: nil)

  attr(:path, :string, default: nil)
  attr(:field, :string, default: nil)
  attr(:index, :string, default: nil)

  # The row's place, `%{id: the list's id, field: its name, at: the row's index from 0, last: the
  # last row's}`, when it can be moved.
  attr(:place, :map, default: nil)

  slot(:inner_block, required: true)

  defp nested_card(assigns) do
    ~H"""
    <div class="rounded-[14px] border border-[#ecebe6] bg-white p-4">
      <div class="mb-[14px] flex items-start justify-between gap-3">
        <span class="min-w-0 flex-1 text-[12px] font-bold text-[#3a382f]">{@title}</span>
        <span :if={@place && @place.last > 0} class="flex shrink-0 items-center gap-1">
          <button
            :for={{to, label, icon} <- moves(@title)}
            id={move_id(@place, @place.at, to)}
            type="button"
            title={label}
            aria-label={label}
            data-role={"gervaz-move-#{to}"}
            disabled={moved_to(@place, to) == nil}
            phx-click={move_row(@place, to, @target)}
            class="inline-flex size-7 items-center justify-center rounded-[8px] text-[#6b6860] transition-colors hover:bg-[#f2f1fc] hover:text-[#4f4bcc] focus-visible:ring-2 focus-visible:ring-[#c3c1f0] focus-visible:outline-none disabled:opacity-30 disabled:hover:bg-transparent disabled:hover:text-[#6b6860]"
          >
            <svg
              class="size-3.5"
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              stroke-width="2.2"
              stroke-linecap="round"
              stroke-linejoin="round"
              aria-hidden="true"
            >
              <path d={icon} />
            </svg>
          </button>
        </span>
        <button
          :if={@removable}
          type="button"
          phx-click="remove_nested"
          phx-value-path={@path}
          phx-value-field={@field}
          phx-value-index={@index}
          phx-target={@target}
          class="inline-flex h-7 shrink-0 items-center rounded-[8px] px-[9px] text-[11.5px] font-semibold text-[#c0392b] transition-colors hover:bg-[#fdf4f3]"
        >
          {@remove_label}
        </button>
      </div>
      <div class="grid gap-x-4 gap-y-[14px] md:grid-cols-2">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  defp moves(title) do
    [
      {"up", dgettext("mishka_gervaz", "Move %{row} up", row: title), "m18 15-6-6-6 6"},
      {"down", dgettext("mishka_gervaz", "Move %{row} down", row: title), "m6 9 6 6 6-6"}
    ]
  end

  # Moves the row and takes the focus to the button of the same direction where the row goes, or to
  # the other one at an end of the list, so the next press moves the same row again.
  defp move_row(place, to, target) do
    row = %{field: place.field, index: place.at, to: to}
    push = JS.push("move_nested", value: row, target: target)

    case moved_to(place, to) do
      nil ->
        push

      at ->
        button = if moved_to(%{place | at: at}, to), do: to, else: other_way(to)
        JS.focus(push, to: "##{move_id(place, at, button)}")
    end
  end

  defp moved_to(%{at: at}, "up") when at > 0, do: at - 1
  defp moved_to(%{at: at, last: last}, "down") when at < last, do: at + 1
  defp moved_to(_place, _to), do: nil

  defp other_way("up"), do: "down"
  defp other_way("down"), do: "up"

  defp move_id(%{id: id}, at, to), do: "#{id}-#{at}-move-#{to}"

  # The place of the row at `index` of a list that can be reordered, `nil` for one that cannot.
  defp row_place(%{movable?: true, nested_field: field} = assigns, index) do
    %{
      id: "#{assigns.static.id}_#{field.name}",
      field: field.name,
      at: index,
      last: assigns.rows - 1
    }
  end

  defp row_place(_assigns, _index), do: nil

  defp assign_moves(assigns, field, rows) do
    assigns
    |> assign(:movable?, assigns.removable? and Map.get(field, :movable, false))
    |> assign(:rows, rows)
  end

  attr(:show, :boolean, required: true)
  attr(:label, :string, required: true)
  attr(:path, :string, default: nil)
  attr(:field, :string, default: nil)
  attr(:target, :any, default: nil)

  defp nested_add(assigns) do
    ~H"""
    <button
      :if={@show}
      type="button"
      phx-click="add_nested"
      phx-value-path={@path}
      phx-value-field={@field}
      phx-target={@target}
      class="inline-flex h-10 w-full items-center justify-center gap-[7px] rounded-[11px] border border-dashed border-[#dcdbf5] bg-[#f7f6fd] text-[12px] font-semibold text-[#4f4bcc] transition-colors hover:border-[#c3c1f0] hover:bg-[#f2f1fc]"
    >
      {@label}
    </button>
    """
  end

  # A row's head: the field's `row_label`, given the row and its index, when it has one; else the
  # field's name and, for a list, the row's number.
  defp entry_title(%{row_label: row_label}, _mode, index, row) when not is_nil(row_label),
    do: MishkaGervaz.Form.Types.Field.KeyList.row_label(row_label, entry_row(row), index)

  defp entry_title(%{name: name}, :array, index, _row), do: "#{entry_name(name)} #{index + 1}"
  defp entry_title(%{name: name}, _mode, _index, _row), do: entry_name(name)

  defp entry_row(%Phoenix.HTML.Form{} = form), do: form.params || %{}
  defp entry_row(%{} = row), do: row
  defp entry_row(_row), do: %{}

  defp entry_name(name), do: translate_text(Phoenix.Naming.humanize(name))

  defp render_embedded_nested(_ui, field, _form_field, assigns) do
    nested_fields = Map.get(field, :nested_fields, [])
    parent_readonly = evaluate_readonly(field, assigns.state)
    nested_mode = get_in_map(field, [:ui, :extra, :nested_mode]) || :array

    assigns =
      assigns
      |> assign(:nested_field, field)
      |> assign(:sub_fields, sub_fields(nested_fields, parent_readonly, assigns.state))
      |> assign(:form_path, assigns.state.form.name <> "[#{field.name}]")
      |> assign(:nested_mode, nested_mode)
      |> assign(:removable?, nested_mode == :array and not parent_readonly)
      |> assign_moves(field, embedded_rows(assigns.state.form, field.name))
      |> assign(
        :add_label,
        resolve_nested_label(field, :add_label, dgettext("mishka_gervaz", "+ Add"))
      )
      |> assign(
        :remove_label,
        resolve_nested_label(field, :remove_label, dgettext("mishka_gervaz", "Remove"))
      )
      |> assign(:target, assigns[:myself])
      |> assign_new(:label_id, fn -> nil end)

    ~H"""
    <div
      class="space-y-[10px]"
      role={@label_id && "group"}
      aria-labelledby={@label_id}
      aria-invalid={@aria_invalid && "true"}
      aria-describedby={@aria_describedby}
    >
      <.inputs_for :let={nested_form} field={@state.form[@nested_field.name]}>
        <.nested_card
          title={entry_title(@nested_field, @nested_mode, nested_form.index, nested_form)}
          removable={@removable?}
          remove_label={@remove_label}
          path={nested_form.name}
          place={row_place(assigns, nested_form.index)}
          target={@target}
        >
          <%= for sf <- @sub_fields do %>
            {render_sub_field(assigns, sf,
              name: nested_form[sf.name].name,
              id: nested_form[sf.name].id,
              value: nested_form[sf.name].value,
              errors: [],
              row: embedded_row(nested_form, @sub_fields)
            )}
          <% end %>
        </.nested_card>
      </.inputs_for>

      <.nested_add show={@removable?} label={@add_label} path={@form_path} target={@target} />
    </div>
    """
  end

  defp render_constrained_map_nested(field, assigns) do
    nested_fields = Map.get(field, :nested_fields, [])
    nested_mode = get_in_map(field, [:ui, :extra, :nested_mode]) || :array
    parent_readonly = evaluate_readonly(field, assigns.state)

    assigns =
      assigns
      |> assign(:nested_field, field)
      |> assign(:sub_fields, sub_fields(nested_fields, parent_readonly, assigns.state))
      |> assign(:entries, judged_entries(field, nested_fields, assigns.state))
      |> assign(:form_name, assigns.state.form.name)
      |> assign(:removable?, nested_mode == :array and not parent_readonly)
      |> then(&assign_moves(&1, field, length(&1.entries)))
      |> assign(
        :add_label,
        resolve_nested_label(field, :add_label, dgettext("mishka_gervaz", "+ Add"))
      )
      |> assign(
        :remove_label,
        resolve_nested_label(field, :remove_label, dgettext("mishka_gervaz", "Remove"))
      )
      |> assign(:target, assigns[:myself])
      |> assign_new(:label_id, fn -> nil end)

    ~H"""
    <div
      class="space-y-[10px]"
      role={@label_id && "group"}
      aria-labelledby={@label_id}
      aria-invalid={@aria_invalid && "true"}
      aria-describedby={@aria_describedby}
    >
      <.nested_card
        :for={{idx, entry, errors} <- @entries}
        title={entry_title(@nested_field, :array, idx, entry)}
        removable={@removable?}
        remove_label={@remove_label}
        field={to_string(@nested_field.name)}
        index={to_string(idx)}
        place={row_place(assigns, idx)}
        target={@target}
      >
        <%= for sf <- @sub_fields do %>
          {render_sub_field(assigns, sf,
            name: "#{@form_name}[#{@nested_field.name}][#{idx}][#{sf.name}]",
            id: "#{@static.id}_#{@form_name}_#{@nested_field.name}_#{idx}_#{sf.name}",
            value: get_entry_value(entry, sf.name),
            errors: Map.get(errors, sf.name, []),
            field: to_string(@nested_field.name),
            index: to_string(idx),
            row: entry
          )}
        <% end %>
      </.nested_card>

      <.nested_add
        show={@removable?}
        label={@add_label}
        field={to_string(@nested_field.name)}
        target={@target}
      />
    </div>
    """
  end

  defp sub_fields(nested_fields, parent_readonly, state),
    do: Enum.map(nested_fields, &extract_sub_field_info(&1, parent_readonly, state))

  defp judged_entries(field, nested_fields, state) do
    error_mode = %{required: submitted_once?(state), type: true}

    field.name
    |> get_map_entries(state.form)
    |> Enum.map(fn {idx, entry} ->
      {idx, entry, compute_sub_field_errors(entry, nested_fields, error_mode)}
    end)
  end

  defp submitted_once?(%{form: %{source: %{submitted_once?: submitted}}}), do: submitted
  defp submitted_once?(_state), do: false

  defp embedded_rows(%{source: %AshPhoenix.Form{forms: forms}}, name) do
    case Map.get(forms, name) do
      rows when is_list(rows) -> length(rows)
      _one_or_none -> 0
    end
  end

  defp embedded_rows(_form, _name), do: 0

  # An embedded row's current values, keyed by sub-field name, for a sub-field's `visible fn row`.
  defp embedded_row(nested_form, sub_fields),
    do: Map.new(sub_fields, &{to_string(&1.name), nested_form[&1.name].value})

  # Draws one sub-field of a nested row. `opts[:field]` and `opts[:index]` name the owning row, and
  # are nil on the embedded path; `opts[:row]` is the row a `visible fn row` reads.
  defp render_sub_field(assigns, sf, opts) do
    assigns
    |> assign(:sf, %{sf | visible: Nested.visible?(sf, opts[:row])})
    |> assign(:ui, assigns.static.ui_adapter)
    |> assign(:input_name, opts[:name])
    |> assign(:input_id, opts[:id])
    |> assign(:input_value, opts[:value])
    |> assign(:sub_errors, opts[:errors] || [])
    |> assign_error_state(opts[:id], opts[:errors] || [])
    |> assign(:owner_field, opts[:field])
    |> assign(:owner_index, opts[:index])
    |> assign(:target, assigns[:myself])
    |> sub_field()
  end

  defp sub_field(%{sf: %{visible: false}} = assigns), do: ~H""

  defp sub_field(%{sf: %{type: :hidden}} = assigns) do
    ~H"""
    <input type="hidden" name={@input_name} id={@input_id} value={@input_value} />
    """
  end

  defp sub_field(assigns) do
    ~H"""
    <div class={nested_span_class(@sf.span)}>
      <label
        id={"#{@input_id}-label"}
        class="mb-[7px] block text-[10.5px] font-bold text-[#8a877f]"
        for={sub_label_for(@sf, @input_id)}
      >
        {@sf.label}<span :if={@sf.required} class="ms-0.5 text-[#e5484d]">*</span>
      </label>
      <div class={@sub_errors != [] && "rounded-[11px] ring-1 ring-[#f0dcd8]"}>
        {sub_field_input(assigns)}
      </div>
      <div :if={@sub_errors != []} id={@aria_describedby}>
        <p :for={err <- @sub_errors} class="mt-[6px] text-[11.5px] font-medium text-[#c0392b]">
          {MishkaGervaz.Errors.label_message(sub_error_text(err), @sf.label)}
        </p>
      </div>
    </div>
    """
  end

  defp sub_label_for(%{type: type}, _input_id) when type in [:key_map, :key_list], do: nil
  defp sub_label_for(_sf, input_id), do: input_id

  defp sub_error_text(error) when is_binary(error),
    do: MishkaGervaz.Errors.translate_error(error, [])

  defp sub_error_text(error), do: error

  defp sub_field_input(%{sf: %{type: :textarea}} = assigns) do
    assigns
    |> sub_field_base()
    |> assign(:function, :textarea)
    |> assign(:rows, assigns.sf.rows || 3)
    |> assign(:placeholder, assigns.sf.placeholder)
    |> dynamic_component()
  end

  defp sub_field_input(%{sf: %{type: :key_map}} = assigns) do
    assigns
    |> assign(:label_id, "#{assigns.input_id}-label")
    |> assign(:keys, MishkaGervaz.Form.Types.Field.KeyMap.keys(assigns.sf))
    |> assign(:held, (is_map(assigns.input_value) && assigns.input_value) || %{})
    |> key_map_inputs()
  end

  defp sub_field_input(%{sf: %{type: :key_list}} = assigns) do
    editable? = is_binary(assigns.owner_field) and not assigns.sf.readonly

    assigns
    |> assign(:label_id, "#{assigns.input_id}-label")
    |> assign(:keys, MishkaGervaz.Form.Types.Field.KeyList.keys(assigns.sf))
    |> assign(:rows, MishkaGervaz.Form.Types.Field.KeyList.rows(assigns.input_value))
    |> assign(:editable?, editable?)
    |> assign(:add_label, assigns.sf.add_label)
    |> assign(:remove_label, assigns.sf.remove_label)
    |> assign(
      :owner,
      (editable? &&
         %{
           kind: :sub,
           field: assigns.owner_field,
           index: assigns.owner_index,
           sub: assigns.sf.name
         }) || nil
    )
    |> key_list_rows()
  end

  defp sub_field_input(%{sf: %{type: :json}} = assigns) do
    assigns
    |> sub_field_base()
    |> assign(:function, :json_editor)
    |> assign(:rows, assigns.sf.rows || 3)
    |> assign(:value, encode_json_value(assigns.input_value))
    |> dynamic_component()
  end

  defp sub_field_input(%{sf: %{type: :select}} = assigns) do
    assigns
    |> sub_field_base()
    |> assign(:function, :select)
    |> assign(:options, translate_options(assigns.sf.options || []))
    |> assign(:prompt, assigns.sf.placeholder)
    |> dynamic_component()
  end

  defp sub_field_input(%{sf: %{type: :checkbox}} = assigns) do
    assigns
    |> sub_field_base()
    |> assign(:function, :checkbox)
    |> assign(:value, "true")
    |> assign(:checked, assigns.input_value in [true, "true"])
    |> assign(:hidden_input, true)
    |> assign(:label, nil)
    |> dynamic_component()
    |> boolean_box()
  end

  defp sub_field_input(%{sf: %{type: :toggle}} = assigns) do
    assigns
    |> sub_field_base()
    |> assign(:function, :toggle_input)
    |> assign(:checked, assigns.input_value in [true, "true"])
    |> dynamic_component()
    |> boolean_box()
  end

  defp sub_field_input(%{sf: %{type: :number}} = assigns) do
    assigns
    |> sub_field_base()
    |> assign(:function, :number_input)
    |> assign(:type, "text")
    |> assign(:placeholder, assigns.sf.placeholder)
    |> dynamic_component()
  end

  defp sub_field_input(%{sf: %{type: :range}} = assigns) do
    assigns |> sub_field_base() |> assign(:function, :range_input) |> dynamic_component()
  end

  defp sub_field_input(%{sf: %{type: :date}} = assigns) do
    assigns |> sub_field_base() |> assign(:function, :date_input) |> dynamic_component()
  end

  defp sub_field_input(%{sf: %{type: :datetime}} = assigns) do
    case MishkaGervaz.Clock.name() do
      nil ->
        assigns |> sub_field_base() |> assign(:function, :datetime_input) |> dynamic_component()

      zone_name ->
        assigns |> assign(:zone_name, zone_name) |> clock_sub_field()
    end
  end

  defp sub_field_input(assigns) do
    assigns
    |> sub_field_base()
    |> assign(:function, :text_input)
    |> assign(:placeholder, assigns.sf.placeholder)
    |> dynamic_component()
  end

  defp sub_field_class(_ui, _type, nil), do: nil
  defp sub_field_class(_ui, _type, ""), do: nil

  defp sub_field_class(ui, :textarea, extra),
    do: adapter_class(ui, :multiline_class, [extra <> " "], extra)

  defp sub_field_class(ui, :json, extra),
    do: adapter_class(ui, :multiline_class, [extra <> " "], extra)

  defp sub_field_class(ui, _type, extra) do
    case adapter_class(ui, :input_class, [false], nil) do
      nil -> extra
      base -> base <> " " <> extra
    end
  end

  defp adapter_class(ui, fun, args, fallback) do
    case MishkaGervaz.Helpers.exports?(ui, fun, length(args)) do
      true -> apply(ui, fun, args)
      false -> fallback
    end
  end

  defp on_clock(assigns, :date), do: dynamic_component(assigns)

  defp on_clock(assigns, :datetime) do
    case MishkaGervaz.Clock.name() do
      nil -> dynamic_component(assigns)
      zone_name -> assigns |> assign(:zone_name, zone_name) |> with_time_zone()
    end
  end

  defp with_time_zone(assigns) do
    assigns =
      assign(assigns, :control, assigns |> described_by_time_zone() |> dynamic_component())

    ~H"""
    {@control}
    <.time_zone_note id={@id} name={@zone_name} />
    """
  end

  defp described_by_time_zone(assigns) do
    ids = Enum.reject([assigns[:aria_describedby], "#{assigns.id}-time-zone"], &is_nil/1)
    assign(assigns, :aria_describedby, Enum.join(ids, " "))
  end

  defp clock_sub_field(assigns) do
    base = sub_field_base(assigns)

    assigns =
      assigns
      |> assign(:held, held_text(base.value))
      |> assign(:held_name, clock_name(assigns.input_name, assigns.sf.name))
      |> assign(
        :control,
        base
        |> Map.put(:value, DateTimeField.shown_value(base.value))
        |> described_by_time_zone()
        |> assign(:function, :datetime_input)
        |> dynamic_component()
      )

    ~H"""
    <input
      :if={!@sf.readonly}
      type="hidden"
      id={"#{@input_id}-held"}
      name={@held_name}
      value={@held}
    />
    {@control}
    <.time_zone_note id={@input_id} name={@zone_name} />
    """
  end

  defp held_text(%struct{} = at) when struct in [DateTime, NaiveDateTime],
    do: struct.to_iso8601(at)

  defp held_text(value), do: value

  defp clock_name(input_name, name) do
    String.replace_suffix(
      input_name,
      "[#{name}]",
      "[#{MishkaGervaz.Form.Web.Events.Helpers.clock_key(name)}]"
    )
  end

  defp time_zone_note(assigns) do
    ~H"""
    <p
      id={"#{@id}-time-zone"}
      data-role="gervaz-time-zone"
      dir="auto"
      class="mt-1.5 text-[11.5px] font-medium text-[#6d6a63]"
    >
      {@name}
    </p>
    """
  end

  defp sub_field_base(assigns) do
    base = %{
      __changed__: nil,
      module: assigns.ui,
      name: assigns.input_name,
      id: assigns.input_id,
      value: assigns.input_value,
      disabled: assigns.sf.readonly,
      readonly: assigns.sf.readonly,
      aria_invalid: assigns.aria_invalid,
      aria_describedby: assigns.aria_describedby
    }

    case sub_field_class(assigns.ui, assigns.sf.type, assigns.sf.class) do
      nil -> base
      class -> Map.put(base, :class, class)
    end
  end

  @doc false
  def compute_sub_field_errors(entry, nested_fields, error_mode)

  def compute_sub_field_errors(_entry, _nested_fields, false), do: %{}

  def compute_sub_field_errors(entry, nested_fields, true) do
    compute_sub_field_errors(entry, nested_fields, %{required: true, type: true})
  end

  def compute_sub_field_errors(entry, nested_fields, %{} = mode) do
    show_required = Map.get(mode, :required, false)
    show_type = Map.get(mode, :type, false)

    if not show_required and not show_type do
      %{}
    else
      nested_fields
      |> Enum.filter(&Nested.visible?(&1, entry))
      |> Map.new(fn sf ->
        info = extract_sub_field_info(sf)
        value = get_entry_value(entry, info.name)
        {info.name, validate_sub_field_value(value, info, show_required, show_type)}
      end)
      |> Enum.reject(fn {_k, v} -> v == [] end)
      |> Map.new()
    end
  end

  @doc false
  def validate_sub_field_value(value, sf, show_required \\ true, show_type \\ true),
    do: required_error(value, sf, show_required) ++ type_error(value, sf, show_type)

  defp required_error(value, %{required: true}, true) do
    case blank_sub_value?(value) do
      true -> [dgettext_noop("errors", "is required")]
      false -> []
    end
  end

  defp required_error(_value, _sf, _show_required), do: []

  defp type_error(nil, _sf, _show_type), do: []
  defp type_error(_value, _sf, false), do: []

  defp type_error(value, sf, true) do
    type_mod = MishkaGervaz.Form.Types.Field.get_or_passthrough(sf.type)

    with false <- blank_sub_value?(value),
         true <-
           Map.get(sf, :custom_validate?, MishkaGervaz.Helpers.exports?(type_mod, :validate, 2)),
         {:error, message} <- type_mod.validate(value, %{ash_type: Map.get(sf, :ash_type)}) do
      [sub_type_message(message)]
    else
      _nothing_to_say -> []
    end
  end

  defp sub_type_message({message, vars}), do: MishkaGervaz.Errors.translate_error(message, vars)
  defp sub_type_message(message), do: message

  @doc false
  def blank_sub_value?(nil), do: true
  def blank_sub_value?(""), do: true

  def blank_sub_value?(v) when is_binary(v) do
    String.trim(v) == ""
  end

  def blank_sub_value?(_), do: false

  defp get_map_entries(field_name, form) do
    params = AshPhoenix.Form.params(form.source)
    field_key = to_string(field_name)
    key_exists? = Map.has_key?(params, field_key)

    entries =
      case Map.get(params, field_key) do
        map when is_map(map) and not is_struct(map) ->
          map
          |> Enum.map(fn {k, v} -> {to_integer_safe(k), v} end)
          |> Enum.sort_by(&elem(&1, 0))

        list when is_list(list) ->
          list |> Enum.with_index() |> Enum.map(fn {v, i} -> {i, v} end)

        _ ->
          []
      end

    if entries == [] and not key_exists? do
      case Map.get(form.data || %{}, field_name) do
        list when is_list(list) and list != [] ->
          list |> Enum.with_index() |> Enum.map(fn {v, i} -> {i, v} end)

        _ ->
          []
      end
    else
      entries
    end
  end

  defp to_integer_safe(v) when is_integer(v), do: v

  defp to_integer_safe(v) when is_binary(v) do
    case Integer.parse(v) do
      {n, _} -> n
      :error -> 0
    end
  end

  defp to_integer_safe(_), do: 0

  defp get_entry_value(entry, name) when is_map(entry) do
    Map.get(entry, name) || Map.get(entry, to_string(name))
  end

  defp get_entry_value(_, _), do: nil

  defp encode_json_value(v) when is_map(v) or is_list(v), do: Jason.encode!(v, pretty: true)
  defp encode_json_value(v) when is_binary(v), do: v
  defp encode_json_value(nil), do: ""
  defp encode_json_value(v), do: inspect(v)

  defp extract_sub_field_info(sub_field),
    do: extract_sub_field_info(sub_field, false, nil)

  defp extract_sub_field_info(sub_field, parent_readonly, _state) when is_atom(sub_field) do
    label = translate_text(Phoenix.Naming.humanize(sub_field))

    %{
      name: sub_field,
      label: label,
      type: :text,
      ash_type: nil,
      required: false,
      placeholder: label,
      options: nil,
      rows: nil,
      class: nil,
      span: nil,
      add_label: nil,
      remove_label: nil,
      visible: true,
      readonly: parent_readonly
    }
  end

  defp extract_sub_field_info(sf, parent_readonly, state) when is_map(sf) do
    name = sub_field_name(sf)
    label = resolve_callable(Map.get(sf, :label)) || translate_text(Phoenix.Naming.humanize(name))
    type = Map.get(sf, :type, :text)

    %{
      name: name,
      label: label,
      type: type,
      ash_type: Map.get(sf, :ash_type),
      required: Map.get(sf, :required, false),
      placeholder: resolve_callable(Map.get(sf, :placeholder)) || label,
      options: Map.get(sf, :options),
      rows: Map.get(sf, :rows),
      class: Map.get(sf, :class),
      span: Map.get(sf, :span) || auto_span(type),
      add_label: resolve_callable(Map.get(sf, :add_label)),
      remove_label: resolve_callable(Map.get(sf, :remove_label)),
      visible: Map.get(sf, :visible, true),
      readonly: parent_readonly or resolve_sub_readonly(Map.get(sf, :readonly, false), state)
    }
  end

  # A sub-field's name: `:name` when the map carries one, `:field` otherwise.
  defp sub_field_name(%{name: name}), do: name
  defp sub_field_name(sf), do: Map.get(sf, :field)

  defp auto_span(:textarea), do: 2
  defp auto_span(:json), do: 2
  defp auto_span(:key_list), do: 2
  defp auto_span(_), do: nil

  defp resolve_callable(f) when is_function(f, 0), do: f.()
  defp resolve_callable(v), do: translate_text(v)

  defp combobox_options(%{options: options}, state) when is_function(options, 1),
    do: options.(state)

  defp combobox_options(field, state), do: Map.get(state.combobox_options, field.name, [])

  defp resolve_field_options(%{options: options}, state) when is_function(options, 1),
    do: options.(state)

  defp resolve_field_options(field, _state),
    do: resolve_translated_options(Map.get(field, :options))

  defp evaluate_readonly(field, state), do: State.Helpers.field_readonly?(field, state)

  defp resolve_sub_readonly(f, state) when is_function(f, 1) and not is_nil(state), do: f.(state)
  defp resolve_sub_readonly(val, _state) when is_boolean(val), do: val
  defp resolve_sub_readonly(_, _state), do: false

  defp evaluate_button_disabled(button, state) do
    case button[:disabled] do
      f when is_function(f, 1) -> f.(state)
      val when is_boolean(val) -> val
      _ -> false
    end
  end

  defp evaluate_button_visible(button, state) do
    case button[:visible] do
      f when is_function(f, 1) -> f.(state)
      val when is_boolean(val) -> val
      _ -> true
    end
  end

  defp evaluate_button_active(button, state) do
    case button[:active] do
      f when is_function(f, 1) -> f.(state)
      val when is_boolean(val) -> val
      _ -> true
    end
  end

  defp evaluate_button_restricted(button, state) do
    case button[:restricted] do
      f when is_function(f, 1) -> f.(state)
      true -> not state.master_user?
      _ -> false
    end
  end

  defp resolve_nested_label(field, key, default) do
    ui_val = get_in_map(field, [:ui, key])
    field_val = Map.get(field, key)
    resolve_label(ui_val) || resolve_label(field_val) || default
  end

  defp render_upload_by_style(assigns) do
    has_new_entries = assigns[:upload] && assigns.upload.entries != []
    show_existing = assigns.existing_files != [] && !has_new_entries

    assigns =
      assigns
      |> assign(:has_new_entries, has_new_entries)
      |> assign(:show_existing, show_existing)
      |> assign(:empty_files, Map.get(assigns.state.empty_files, assigns.upload_config.name, []))

    ~H"""
    <div
      id={"#{@ns_name}-upload"}
      class="space-y-3"
      phx-hook=".EmptyFiles"
      phx-target={@myself}
      data-upload={@upload_config.name}
    >
      <script :type={Phoenix.LiveView.ColocatedHook} name=".EmptyFiles">
        export default {
          mounted() {
            const report = (files) => {
              const names = Array.from(files || [])
                .filter((file) => file.size === 0)
                .map((file) => file.name);

              this.pushEventTo(this.el, "upload_empty", {upload: this.el.dataset.upload, names});
            };

            this.el.addEventListener("drop", (event) => report(event.dataTransfer?.files), true);

            this.el.addEventListener("input", (event) => {
              if (event.isTrusted && event.target.type === "file") report(event.target.files);
            }, true);
          }
        }
      </script>
      <%= if @show_existing do %>
        {render_existing_files(assigns)}
      <% end %>

      <%= case @style do %>
        <% :dropzone -> %>
          <.dynamic_component
            :if={@upload}
            module={@ui}
            function={:upload_dropzone}
            upload_ref={@upload.ref}
            accept={@upload_config[:accept]}
            max_entries={@upload_config[:max_entries] || 1}
            busy={uploading?(@upload)}
          >
            {render_live_file_input(assigns, "sr-only")}
          </.dynamic_component>
        <% :file_input -> %>
          <.dynamic_component
            :if={@upload}
            module={@ui}
            function={:upload_file_input}
            accept={@upload_config[:accept]}
            max_entries={@upload_config[:max_entries] || 1}
            busy={uploading?(@upload)}
          >
            {render_live_file_input(assigns, nil)}
          </.dynamic_component>
        <% :custom -> %>
          <%= if @upload do %>
            {render_live_file_input(assigns, nil)}
          <% end %>
      <% end %>

      <%= if @upload do %>
        {render_upload_entries(assigns)}
      <% end %>

      <%= if @upload do %>
        {render_upload_errors(assigns)}
      <% end %>

      <div
        :for={name <- @empty_files}
        class="flex items-center gap-1 text-[11.5px] font-medium text-[#c0392b]"
      >
        <span class="hero-exclamation-circle w-4 h-4 shrink-0"></span>
        {dgettext("mishka_gervaz", "This file is empty: %{name}", name: name)}
      </div>
    </div>
    """
  end

  # An upload's files are on their way while one of them has started and not finished: from its
  # first chunk with `auto_upload`, otherwise once the form's save sends them.
  defp uploading?(%{entries: entries}),
    do: Enum.any?(entries, &(&1.progress > 0 and not &1.done?))

  defp render_live_file_input(assigns, class) do
    assigns =
      assigns
      |> assign(:input_class, class)
      |> assign_new(:aria_invalid, fn -> false end)
      |> assign_new(:aria_describedby, fn -> nil end)

    ~H"""
    <.live_file_input
      upload={@upload}
      class={@input_class}
      aria-invalid={@aria_invalid && "true"}
      aria-describedby={@aria_describedby}
    />
    """
  end

  defp render_upload_entries(assigns) do
    ~H"""
    <div :if={@upload.entries != []} class="space-y-2">
      <%= for entry <- @upload.entries do %>
        <div class="flex items-center gap-3 rounded-[12px] border border-[#ecebe6] bg-white p-[10px] shadow-[0_1px_2px_rgba(30,28,24,0.04)]">
          <div class="size-11 flex-none overflow-hidden rounded-[9px] bg-[#f4f3ee]">
            <%= if String.starts_with?(entry.client_type, "image/") do %>
              <.live_img_preview entry={entry} class="size-full object-cover" />
            <% else %>
              <div class="grid size-full place-items-center text-[#8a877f]">
                <span class="hero-document size-5"></span>
              </div>
            <% end %>
          </div>

          <div class="min-w-0 flex-1">
            <p class="truncate text-[12.5px] font-semibold text-[#1b1a18]" dir="auto">
              {entry.client_name}
            </p>
            <%= if entry.progress < 100 do %>
              <div class="mt-[7px] h-[5px] w-full overflow-hidden rounded-full bg-[#efeee9]">
                <div
                  class="h-full rounded-full bg-[#5b57d6] transition-all duration-300"
                  style={"width: #{entry.progress}%"}
                />
              </div>
              <p class="mt-[5px] font-['Space_Grotesk'] text-[10.5px] font-semibold text-[#8a877f]">
                {entry.progress}%
              </p>
            <% else %>
              <p class="mt-[3px] font-['Space_Grotesk'] text-[11px] font-medium text-[#8a877f]">
                {format_filesize(entry.client_size)}
              </p>
            <% end %>
          </div>

          <button
            type="button"
            phx-click="cancel_upload"
            phx-value-key={@upload_config.name}
            phx-value-ref={entry.ref}
            phx-target={@myself}
            class="grid size-[30px] flex-none place-items-center rounded-[9px] border border-[#ecebe6] bg-white text-[#8a877f] transition-colors hover:border-[#f3ddd9] hover:bg-[#fdf4f3] hover:text-[#c0392b]"
            title={dgettext("mishka_gervaz", "Cancel upload")}
            aria-label={dgettext("mishka_gervaz", "Remove %{name}", name: entry.client_name)}
          >
            <span class="hero-x-mark size-[15px]"></span>
          </button>
        </div>

        <div
          :for={err <- upload_errors(@upload, entry)}
          class="text-[11.5px] font-medium text-[#c0392b]"
        >
          {UploadHelpers.upload_error_to_string(err, @upload_config)}
        </div>
      <% end %>
    </div>
    """
  end

  defp render_upload_errors(assigns) do
    ~H"""
    <div
      :for={err <- upload_errors(@upload)}
      class="flex items-center gap-1 text-[11.5px] font-medium text-[#c0392b]"
    >
      <span class="hero-exclamation-circle w-4 h-4 shrink-0"></span>
      {UploadHelpers.upload_error_to_string(err, @upload_config)}
    </div>
    """
  end

  defp render_existing_files(assigns) do
    ~H"""
    <div class="space-y-2">
      <.dynamic_component
        :for={file <- @existing_files}
        module={@ui}
        function={:upload_existing_file}
        file={file}
        filename={file[:filename] || file[:name] || dgettext("mishka_gervaz", "File")}
        file_id={file[:id] || file[:filename] || file[:name]}
        upload_name={@upload_config.name}
        phx_target={@myself}
      />
    </div>
    """
  end

  defp first_step?(%{static: %{steps: [%{name: first} | _]}, state: %{current_step: current}}),
    do: first == current

  defp first_step?(_assigns), do: true

  defp last_step?(assigns) do
    steps = assigns.static.steps
    current = assigns.state.current_step

    case steps do
      [] -> true
      steps -> List.last(steps).name == current
    end
  end

  defp number_bound(bound) when is_number(bound), do: bound
  defp number_bound(%Decimal{} = bound), do: Decimal.to_string(bound, :normal)
  defp number_bound(bound) when is_function(bound, 0), do: number_bound(bound.())
  defp number_bound(_bound), do: nil

  # The `ui` `prefix` and `suffix` a text, password or number input draws beside its value.
  defp put_units(assigns, field) do
    assigns
    |> put_present(:prefix, resolve_label(get_in_map(field, [:ui, :prefix])))
    |> put_present(:suffix, resolve_label(get_in_map(field, [:ui, :suffix])))
  end

  # Whether a field's input carries `required`: the field says `required true`. A checkbox or toggle
  # never does, as a required one would have to be ticked.
  defp required?(field), do: Map.get(field, :required) == true

  defp put_present(assigns, _key, nil), do: assigns
  defp put_present(assigns, key, value), do: assign(assigns, key, value)

  # A field's `ui.extra`: its map, or what `fn state -> map end` gives for the state it is drawn
  # with, so an option follows what the form holds.
  defp field_extra(field, state) do
    case get_in_map(field, [:ui, :extra]) do
      fun when is_function(fun, 1) -> extra_map(fun.(state))
      extra -> extra_map(extra)
    end
  end

  defp extra_map(%{} = extra), do: extra
  defp extra_map(_none), do: %{}

  defp get_in_map(map, keys) do
    Enum.reduce_while(keys, map, fn key, acc ->
      case acc do
        %{^key => value} -> {:cont, value}
        _ -> {:halt, nil}
      end
    end)
  end

  defp resolve_js_hook(assigns, hook_name) do
    case assigns.static.hooks do
      %{js: %{^hook_name => func}} when is_function(func, 0) ->
        func.()

      %{js: %{^hook_name => func}} when is_function(func, 1) ->
        func.(Map.get(assigns, :record_id))

      _ ->
        %JS{}
    end
  end
end
