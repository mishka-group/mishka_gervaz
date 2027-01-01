defmodule MishkaGervaz.Table.Templates.Table do
  @moduledoc """
  Default table template with rows and columns layout.

  This is the traditional data table layout with:
  - Column headers with sorting
  - Row-based data display
  - Row selection checkboxes
  - Inline row actions

  ## Features
  - `:sort` - Click column headers to sort
  - `:filter` - Filter controls above table
  - `:select` - Row selection with checkboxes
  - `:bulk_actions` - Actions on selected rows
  - `:paginate` - Pagination controls
  - `:expand` - Expandable row details

  ## Narrow screens
  From 980px up the rows are a grid of columns. Below it every row is a card with each value under
  its column's label: on a tablet (641px to 980px) the values sit in two columns, the checkbox and
  the actions on lines of their own, so a card is half as tall; on a phone they are one column.

  ## Performance
  Uses `@static.*` for columns, ui_adapter, etc. (no re-render on user interaction)
  Uses `@state.*` for page, filter_values, etc. (re-renders when changed)

  See `MishkaGervaz.Table.Behaviours.Template`,
  `MishkaGervaz.Table.Templates.Shared` (shared render helpers),
  `MishkaGervaz.Table.Templates.MediaGallery`, and
  `MishkaGervaz.Table.Web.Renderer`.
  """

  use MishkaGervaz.Table.Behaviours.Template
  use MishkaGervaz.Messages

  import MishkaGervaz.Helpers,
    only: [
      resolve_label: 1,
      resolve_dynamic: 2,
      translate_text: 1,
      dynamic_component: 1,
      get_visible_columns: 2,
      accessible?: 2
    ]

  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Types
  alias MishkaGervaz.Table.Web.State
  alias Phoenix.LiveView.JS

  @doc false
  def pagination_type(static) do
    get_in(static.config, [:pagination, :type]) || :numbered
  end

  @impl true
  def name, do: :table

  @impl true
  def label, do: dgettext("mishka_gervaz", "Table")

  @impl true
  def icon, do: "hero-table-cells"

  @impl true
  def description,
    do: dgettext("mishka_gervaz", "Traditional table layout with rows and columns")

  @impl true
  def features do
    [:sort, :filter, :select, :bulk_actions, :paginate, :expand, :inline_edit]
  end

  @impl true
  def default_options do
    [
      show_header: true,
      striped: false,
      hoverable: true,
      bordered: false,
      compact: false,
      highlight_arrivals: true,
      skeleton_rows: nil
    ]
  end

  @impl true
  def render(assigns) do
    static = assigns.static
    state = assigns.state
    features = static.features

    show_checkboxes =
      :select in features and
        static.bulk_actions != [] and
        Shared.has_visible_bulk_actions?(static.bulk_actions, state.archive_status)

    accessible_filters = Enum.filter(static.filters, &accessible?(&1, state))

    show_filters =
      (accessible_filters != [] or state.supports_archive) and :filter in features

    show_pagination = :paginate in features
    show_bulk_actions = :bulk_actions in features and show_checkboxes

    show_template_switcher = Shared.show_switcher?(static)

    show_expand = :expand in features and Shared.expandable_rows?(static.row_actions, state)

    show_actions =
      Shared.has_user_visible_actions?(static.row_actions, static.row_action_dropdowns, state)

    is_infinite_scroll? =
      pagination_type(static) == :infinite and state.has_more?

    viewport_event = if is_infinite_scroll?, do: "load_more", else: nil
    footer_load_more? = Shared.load_more_at_footer?(static)
    reading_with_no_rows? = Shared.reading_with_no_rows?(state)

    grid_template =
      grid_template_columns(
        show_expand,
        show_checkboxes,
        get_visible_columns(static.columns, state),
        show_actions && actions_track(static)
      )

    assigns =
      assigns
      |> assign(:grid_template, grid_template)
      |> assign(:show_checkboxes, show_checkboxes)
      |> assign(:show_filters, show_filters)
      |> assign(:show_pagination, show_pagination)
      |> assign(:show_bulk_actions, show_bulk_actions)
      |> assign(:show_template_switcher, show_template_switcher)
      |> assign(:show_expand, show_expand)
      |> assign(:show_actions, show_actions)
      |> assign(:features, features)
      |> assign(:infinite_scroll?, is_infinite_scroll?)
      |> assign(:viewport_event, viewport_event)
      |> assign(:footer_load_more?, footer_load_more? and show_pagination)
      |> assign(:reading_with_no_rows?, reading_with_no_rows?)
      |> assign_new(:before_table, fn -> nil end)
      |> assign_new(:rail, fn -> nil end)
      |> assign_new(:filter_actions, fn -> nil end)
      |> assign_new(:table_footer, fn -> nil end)

    ~H"""
    <div id={@static.id} class="mishka-gervaz-table">
      {render_notices_at(assigns, :table_top)}
      {render_notices_at(assigns, :before_header)}
      {render_chrome_header(assigns)}
      {render_notices_at(assigns, :after_header)}

      <div class={Shared.rail_class(@rail, :grid)}>
        <div class={Shared.rail_class(@rail, :top)}>
          {render_notices_at(assigns, :before_filters)}
          <.render_filters
            :if={@show_filters}
            static={@static}
            state={@state}
            myself={@myself}
            filter_actions={@filter_actions}
          />
          {render_notices_at(assigns, :after_filters)}
        </div>

        <div :if={@rail not in [nil, []]} class={Shared.rail_class(@rail, :rail)}>
          {render_slot(@rail)}
        </div>

        <div class={Shared.rail_class(@rail, :bottom)}>
          {render_notices_at(assigns, :before_bulk_actions)}
          <.render_bulk_actions
            :if={@show_bulk_actions}
            static={@static}
            state={@state}
            myself={@myself}
          />
          {render_notices_at(assigns, :after_bulk_actions)}

          <div :if={@show_template_switcher} class="mb-[14px] flex justify-end">
            <Shared.render_template_switcher
              switchable_templates={@static.switchable_templates}
              current_template={@state.template}
              ui_adapter={@static.ui_adapter}
              myself={@myself}
            />
          </div>

          {render_notices_at(assigns, :before_table)}
          <%= if @before_table do %>
            {render_slot(@before_table, %{state: @state, static: @static, myself: @myself})}
          <% end %>

          <Shared.render_load_earlier
            :if={@show_pagination and not @empty? and not @failed?}
            static={@static}
            state={@state}
            myself={@myself}
          />

          <div
            :if={not @empty? and not @failed?}
            data-role="gervaz-table-frame"
            class={[
              "relative isolate overflow-x-auto rounded-[16px] border border-[#ecebe6] bg-white shadow-[0_1px_2px_rgba(30,28,24,0.04)]",
              scrollbar_class(),
              "max-[980px]:overflow-visible! max-[980px]:rounded-none! max-[980px]:border-0! max-[980px]:bg-transparent! max-[980px]:shadow-none!"
            ]}
          >
            <.render_loading_overlay
              :if={
                @state.has_initial_data? and @state.loading == :loading and
                  @state.loading_type == :reset and not @reading_with_no_rows?
              }
              static={@static}
              state={@state}
            />
            <div
              id={"#{@static.stream_name}-grid"}
              class={container_classes(@static)}
              style={"grid-template-columns: #{@grid_template};"}
            >
              <.render_header
                static={@static}
                state={@state}
                show_checkboxes={@show_checkboxes}
                show_expand={@show_expand}
                show_actions={@show_actions}
                features={@features}
                myself={@myself}
              />
              <div
                id={"#{@static.stream_name}"}
                phx-update="stream"
                class={[subgrid_class() | row_group_classes(@static)]}
              >
                <.render_item
                  :for={{id, record} <- @stream}
                  id={id}
                  record={record}
                  static={@static}
                  state={@state}
                  show_checkboxes={@show_checkboxes}
                  show_expand={@show_expand}
                  show_actions={@show_actions}
                  myself={@myself}
                />
              </div>
              <div :if={@reading_with_no_rows?} class="min-[980px]:col-span-full">
                <.dynamic_component
                  module={@static.ui_adapter}
                  function={:skeleton}
                  rows={Shared.skeleton_rows(@static, @state)}
                  text={translate_text(@static.pagination_ui.loading_text)}
                />
              </div>
            </div>
          </div>

          <div
            :if={
              (@table_footer not in [nil, []] or @footer_load_more?) and not @empty? and
                not @failed?
            }
            data-role="gervaz-table-footer"
            class="mt-3 flex flex-wrap items-center justify-between gap-3 px-1 text-[12.5px] font-semibold text-[#8a877f]"
          >
            <%= if @table_footer not in [nil, []] do %>
              {render_slot(@table_footer, Shared.table_counts(@state))}
            <% end %>
            <Shared.render_load_more
              :if={@footer_load_more?}
              static={@static}
              state={@state}
              myself={@myself}
              class="ms-auto h-[38px] rounded-[11px] border border-[#dcdbf5] bg-[#f2f1fc] px-[18px] text-[12.5px] font-bold text-[#4f4bcc] transition-colors hover:bg-[#e9e7fb]"
            />
          </div>

          <div
            :if={@infinite_scroll?}
            id={@static.id <> "-infinite-trigger"}
            phx-viewport-bottom={@viewport_event}
            phx-target={@myself}
            class="flex items-center justify-center gap-2 py-6 text-[12.5px] font-medium text-[#a8a5a0]"
          >
            <span class="hero-arrow-down-circle w-4 h-4 animate-bounce"></span>
            <span>{dgettext("mishka_gervaz", "Scroll for more")}</span>
          </div>

          {render_notices_at(assigns, :after_table)}

          {render_notices_at(assigns, :empty_state)}
          <.render_empty :if={@empty?} static={@static} state={@state} myself={@myself} />
          <.render_error :if={@failed?} static={@static} state={@state} myself={@myself} />

          {render_notices_at(assigns, :before_pagination)}
          <.render_pagination
            :if={@show_pagination and not @failed?}
            static={@static}
            state={@state}
            myself={@myself}
            footer_load_more?={@footer_load_more?}
          />
          {render_notices_at(assigns, :after_pagination)}

          {render_notices_at(assigns, :table_bottom)}
        </div>
      </div>

      {render_chrome_footer(assigns)}
      {Shared.render_overlays(assigns)}
    </div>
    """
  end

  @doc false
  def render_chrome_header(assigns) do
    case assigns.static.header do
      nil ->
        ~H""

      header ->
        if chrome_visible?(header, assigns.state) do
          do_render_chrome_header(assigns, header)
        else
          ~H""
        end
    end
  end

  defp do_render_chrome_header(assigns, header) do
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
  def render_chrome_footer(assigns) do
    case assigns.static.footer do
      nil ->
        ~H""

      footer ->
        if chrome_visible?(footer, assigns.state) do
          do_render_chrome_footer(assigns, footer)
        else
          ~H""
        end
    end
  end

  defp do_render_chrome_footer(assigns, footer) do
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

  @doc false
  def render_notices_at(assigns, position) do
    notices =
      assigns.static.notices
      |> Enum.filter(&(&1.position == position))
      |> Enum.filter(&notice_visible?(&1, assigns.state, assigns))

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

  defp notice_visible?(notice, state, assigns) do
    cond do
      not chrome_visible?(notice, state) -> false
      MapSet.member?(state.dismissed_notices || MapSet.new(), notice.name) -> false
      not bind_to_active?(notice, state, assigns) -> false
      is_function(notice.show_when, 1) -> notice.show_when.(state)
      true -> true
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

  defp bind_to_active?(%{bind_to: nil}, _state, _assigns), do: true

  defp bind_to_active?(%{bind_to: :no_results}, state, _assigns) do
    state.has_initial_data? and state.loading != :loading and result_empty?(state.records_result)
  end

  defp bind_to_active?(%{bind_to: :has_filters}, %{filter_values: values}, _assigns)
       when is_map(values) do
    Enum.any?(values, fn
      {_k, nil} -> false
      {_k, ""} -> false
      {_k, []} -> false
      {_k, %{}} -> false
      _ -> true
    end)
  end

  defp bind_to_active?(%{bind_to: :has_filters}, _state, _assigns), do: false

  defp bind_to_active?(%{bind_to: :has_selection}, state, _assigns) do
    select_all = Map.get(state, :select_all?, false) == true
    selected = Map.get(state, :selected_ids, MapSet.new())

    select_all or
      (is_struct(selected, MapSet) and MapSet.size(selected) > 0)
  end

  defp bind_to_active?(%{bind_to: :loading}, %{loading: loading}, _assigns),
    do: loading in [:initial, :loading]

  defp bind_to_active?(%{bind_to: :error}, %{loading: :error}, _assigns), do: true

  defp bind_to_active?(%{bind_to: :error}, %{records_result: %{failed: true}}, _assigns),
    do: true

  defp bind_to_active?(%{bind_to: :error}, %{records_result: %{failed: reason}}, _assigns)
       when not is_nil(reason),
       do: true

  defp bind_to_active?(%{bind_to: :error}, _state, _assigns), do: false

  defp bind_to_active?(%{bind_to: :archived_view}, %{archive_status: :archived}, _assigns),
    do: true

  defp bind_to_active?(%{bind_to: :archived_view}, _state, _assigns), do: false

  defp bind_to_active?(_, _, _), do: true

  defp result_empty?(%{ok?: true, result: %{empty?: empty?}}), do: empty?
  defp result_empty?(_), do: false

  @impl true
  def render_header(assigns) do
    checkbox_assigns =
      %{__changed__: %{}}
      |> assign(:name, "select_all")
      |> assign(:value, "all")
      |> assign(:checked, assigns.state.select_all?)
      |> assign(:disabled, State.nothing_to_select?(assigns.state))
      |> assign(:class, "gervaz-select-all-checkbox")

    sortable_columns =
      if :sort in assigns.features, do: assigns.static.sortable_columns, else: []

    visible_columns = get_visible_columns(assigns.static.columns, assigns.state)

    sort_field_map = assigns.static.sort_field_map || %{}

    assigns =
      assigns
      |> assign(:checkbox_assigns, checkbox_assigns)
      |> assign(:sortable_columns, sortable_columns)
      |> assign(:visible_columns, visible_columns)
      |> assign(:sort_field_map, sort_field_map)

    ~H"""
    <div
      id={"#{@static.stream_name}-thead"}
      class={[
        (@static.theme && @static.theme[:header_class]) ||
          "grid py-[14px] border-b border-[#ecebe6] bg-[#faf9f6]",
        subgrid_class(),
        "max-[980px]:hidden!"
      ]}
    >
      <div :if={@show_checkboxes} class="ps-[16px]">
        <.dynamic_component
          module={@static.ui_adapter}
          function={:checkbox}
          id={@static.id <> "-select-all-checkbox"}
          phx-click={toggle_all_js(@state.select_all?, @static.id)}
          phx-target={@myself}
          {@checkbox_assigns}
        />
      </div>
      <div :if={@show_expand}></div>
      <div
        :for={column <- @visible_columns}
        class={header_cell_classes(column, @sortable_columns)}
        phx-click={if column.name in @sortable_columns, do: "sort", else: nil}
        phx-value-column={column.name}
        phx-target={@myself}
      >
        <div class="flex min-w-0 items-center gap-1">
          <span class="truncate">
            {column_label(column)}
          </span>
          <.sort_indicator
            :if={column.name in @sortable_columns}
            column={column.name}
            sort_fields={@state.sort_fields}
            sort_field_map={@sort_field_map}
          />
        </div>
      </div>
      <div
        :if={@show_actions}
        data-role="gervaz-actions-header"
        class={[
          "text-end",
          header_type(),
          sticky_actions_class(@static, is_nil(@static.theme && @static.theme[:header_class]))
        ]}
      >
        {dgettext("mishka_gervaz", "Actions")}
      </div>
    </div>
    """
  end

  @impl true
  def render_item(assigns) do
    static = assigns.static
    state = assigns.state
    record = assigns.record
    record_id = record.id

    is_checked =
      if state.select_all? do
        not MapSet.member?(state.excluded_ids, record_id)
      else
        MapSet.member?(state.selected_ids, record_id)
      end

    checkbox_assigns =
      %{__changed__: %{}}
      |> assign(:name, "select_row")
      |> assign(:value, record_id)
      |> assign(:checked, is_checked)
      |> assign(:class, "gervaz-row-checkbox")

    row_overrides = get_in(static.config, [:row, :overrides]) || []
    matching_override = find_matching_override(row_overrides, record)
    visible_columns = get_visible_columns(static.columns, state)

    assigns =
      assigns
      |> assign(:checkbox_assigns, checkbox_assigns)
      |> assign(:is_checked, is_checked)
      |> assign(:matching_override, matching_override)
      |> assign(:visible_columns, visible_columns)

    case matching_override do
      %{render: render_fn} when is_function(render_fn, 3) ->
        render_custom_row(assigns, render_fn)

      %{component: component} when not is_nil(component) ->
        render_component_row(assigns, component)

      _ ->
        render_default_row(assigns)
    end
  end

  # A row that arrived by a stream insert after the table loaded wears a highlight that fades in a
  # few seconds: an overlay that starts opaque (`starting:`, CSS `@starting-style`) and fades as it is
  # first drawn. `template_options highlight_arrivals: false` turns it off.
  defp highlight_arrival?(static, record) do
    (static.template_options || [])[:highlight_arrivals] != false and Shared.arrived?(record)
  end

  # What the row's link reads to a screen reader: the first shown column's value when it is plain
  # text or a number, "Open" otherwise.
  defp row_link_label(%{visible_columns: [column | _], record: record}) do
    case get_cell_value(record, column) do
      value when is_binary(value) and value != "" -> value
      value when is_number(value) -> to_string(value)
      _other -> dgettext("mishka_gervaz", "Open")
    end
  end

  defp row_link_label(_assigns), do: dgettext("mishka_gervaz", "Open")

  defp find_matching_override([], _record), do: nil

  defp find_matching_override(overrides, record) do
    Enum.find(overrides, fn override ->
      case override[:condition] do
        condition_fn when is_function(condition_fn, 1) -> condition_fn.(record)
        _ -> false
      end
    end)
  end

  defp render_custom_row(assigns, render_fn) do
    custom_content = render_fn.(assigns, assigns.record, assigns.static.columns)
    assigns = assign(assigns, :custom_content, custom_content)

    ~H"""
    <div id={@id} class="min-[980px]:col-span-full">
      <div class={[
        "gervaz-row gervaz-row-custom p-4 border-b border-border"
        | row_classes(@static, @state, @record, @is_checked)
      ]}>
        {@custom_content}
      </div>
    </div>
    """
  end

  defp render_component_row(assigns, component) do
    assigns = assign(assigns, :override_component, component)

    ~H"""
    <div id={@id} class="min-[980px]:col-span-full">
      <div class={[
        "gervaz-row gervaz-row-component p-4 border-b border-border"
        | row_classes(@static, @state, @record, @is_checked)
      ]}>
        <.live_component
          module={@override_component}
          id={"#{@static.id}-row-override-#{@record.id}"}
          record={@record}
          columns={@static.columns}
          row_actions={@static.row_actions}
          static={@static}
          state={@state}
          ui_adapter={@static.ui_adapter}
          myself={@myself}
        />
      </div>
    </div>
    """
  end

  defp render_default_row(assigns) do
    expandable? =
      assigns.show_expand and
        Shared.expandable?(assigns.static.row_actions, assigns.record, assigns.state)

    is_expanded = expandable? and assigns.state.expanded_id == to_string(assigns.record.id)
    filtered_row_actions = Shared.non_accordion_actions(assigns.static.row_actions)

    row_path = Shared.row_path(assigns.static, assigns.record, assigns.state)
    row_event = Shared.row_event(assigns.static, assigns.record)
    opens? = row_path != nil or row_event != nil

    assigns =
      assigns
      |> assign(:expandable?, expandable?)
      |> assign(:is_expanded, is_expanded)
      |> assign(:filtered_row_actions, filtered_row_actions)
      |> assign(:row_path, row_path)
      |> assign(:row_event, row_event)
      |> assign(:opens?, opens?)
      |> assign(:above_link, opens? && "relative z-[1]")
      |> assign(:row_link_label, opens? && row_link_label(assigns))
      |> assign(:arrived?, highlight_arrival?(assigns.static, assigns.record))

    ~H"""
    <div
      id={@id}
      class={[
        "gervaz-row-group",
        subgrid_class(),
        "max-[980px]:mb-3 max-[980px]:overflow-hidden max-[980px]:rounded-[14px] max-[980px]:border max-[980px]:border-[#ecebe6] max-[980px]:bg-white max-[980px]:shadow-[0_1px_3px_rgba(30,28,24,0.06)]"
      ]}
    >
      <div class={[
        "gervaz-row grid py-[14px] items-center transition-colors",
        subgrid_class(),
        @opens? && "relative cursor-pointer",
        @arrived? && "relative",
        "max-[980px]:relative! max-[640px]:flex! max-[640px]:flex-col! max-[980px]:items-stretch! max-[980px]:gap-[12px] max-[980px]:p-4",
        "min-[641px]:max-[980px]:grid! min-[641px]:max-[980px]:grid-cols-2 min-[641px]:max-[980px]:gap-x-6"
        | row_classes(@static, @state, @record, @is_checked)
      ]}>
        <.link
          :if={@row_path}
          navigate={@row_path}
          data-role="gervaz-row-link"
          class="absolute inset-0 z-0 rounded-[inherit] outline-none focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-[#5b57d6]"
        >
          <span class="sr-only">{@row_link_label}</span>
        </.link>
        <button
          :if={@row_event}
          type="button"
          phx-click={JS.push(elem(@row_event, 0), value: elem(@row_event, 1))}
          data-role="gervaz-row-button"
          class="absolute inset-0 z-0 cursor-pointer rounded-[inherit] border-0 bg-transparent p-0 outline-none focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-[#5b57d6]"
        >
          <span class="sr-only">{@row_link_label}</span>
        </button>
        <span
          :if={@arrived?}
          aria-hidden="true"
          data-role="gervaz-row-arrived"
          class="pointer-events-none absolute inset-0 z-0 bg-[#fff1c2] opacity-0 mix-blend-multiply transition-opacity duration-[2400ms] ease-out starting:opacity-100"
        />
        <div
          :if={@show_checkboxes}
          class={[
            "flex items-center ps-[16px] max-[980px]:ps-0! min-[641px]:max-[980px]:col-span-full",
            @above_link
          ]}
        >
          <.dynamic_component
            module={@static.ui_adapter}
            function={:checkbox}
            phx-click="toggle_select"
            phx-value-id={@record.id}
            phx-target={@myself}
            {@checkbox_assigns}
          />
        </div>
        <div
          :if={@show_expand}
          class={[
            "flex items-center max-[980px]:absolute max-[980px]:top-[12px] max-[980px]:end-[12px]",
            @opens? && "z-[1] min-[980px]:relative"
          ]}
        >
          <button
            :if={@expandable?}
            phx-click="expand_row"
            phx-value-id={@record.id}
            phx-value-ask_first
            phx-target={@myself}
            class={[
              "grid size-[26px] place-items-center text-[#a8a5a0] transition-transform duration-200 hover:text-[#5c5a54] max-[980px]:size-[30px] max-[980px]:rounded-[8px] max-[980px]:border max-[980px]:border-[#ecebe6] max-[980px]:bg-[#faf9f6]",
              @is_expanded && "[transform:rotate(90deg)]"
            ]}
          >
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
              <path d="m9 6 6 6-6 6" />
            </svg>
          </button>
        </div>
        <div
          :for={column <- @visible_columns}
          class={[
            cell_classes(column),
            "overflow-hidden max-[980px]:flex! max-[980px]:flex-col! max-[980px]:items-start! max-[980px]:gap-1 max-[980px]:overflow-visible! max-[980px]:px-0!"
          ]}
        >
          <span class="hidden text-[10.5px] font-bold uppercase tracking-wide text-muted-foreground max-[980px]:block">
            {column_label(column)}
          </span>
          <Shared.render_cell column={column} record={@record} static={@static} state={@state} />
        </div>
        <div
          :if={@show_actions}
          data-role="gervaz-row-actions"
          class={[
            "flex items-center justify-end px-[16px] max-[980px]:px-0! min-[641px]:max-[980px]:col-span-full",
            sticky_actions_class(@static, true),
            @above_link
          ]}
        >
          <Shared.render_row_actions
            row_actions={@filtered_row_actions}
            record={@record}
            static={@static}
            state={@state}
            myself={@myself}
          />
        </div>
      </div>
      <div
        :if={@is_expanded}
        class="border-b border-[#f0efea] bg-[#fbfbfa] px-6 py-[22px] min-[980px]:col-span-full max-[980px]:border-b-0 max-[980px]:border-t max-[980px]:px-4 max-[980px]:py-[18px]"
      >
        <div class="mb-[18px] flex items-center justify-between">
          <span class="text-[13.5px] font-bold text-[#1b1a18]">
            {dgettext("mishka_gervaz", "Record Details")}
          </span>
          <button
            phx-click="close_expanded"
            phx-value-ask_first
            phx-target={@myself}
            class="inline-flex items-center gap-[6px] text-[12px] font-semibold text-[#8a877f] transition-colors hover:text-[#1b1a18]"
          >
            <svg
              width="13"
              height="13"
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              stroke-width="2.2"
              stroke-linecap="round"
              stroke-linejoin="round"
            >
              <path d="M18 6 6 18M6 6l12 12" />
            </svg>
            {dgettext("mishka_gervaz", "Close")}
          </button>
        </div>
        <%= cond do %>
          <% @state.expanded_data && @state.expanded_data.loading -> %>
            <div class="flex items-center gap-2 text-[13px] font-medium text-[#8a877f]">
              <div class="size-4 animate-spin rounded-full border-2 border-[#e0ded7] border-t-[#5b57d6]">
              </div>
              {dgettext("mishka_gervaz", "Loading...")}
            </div>
          <% @state.expanded_data && @state.expanded_data.failed -> %>
            <div class="text-[13px] font-medium text-[#c0473d]">
              {dgettext("mishka_gervaz", "Failed to load data")}
            </div>
          <% @state.expanded_data && @state.expanded_data.ok? -> %>
            {expanded_content(@state.expanded_data.result)}
          <% true -> %>
            <div class="text-[13px] font-medium text-[#8a877f]">
              {dgettext("mishka_gervaz", "No data")}
            </div>
        <% end %>
      </div>
    </div>
    """
  end

  @spec expanded_content(term()) :: term()
  defp expanded_content(%Phoenix.LiveView.Rendered{} = rendered), do: rendered
  defp expanded_content({:safe, _} = safe), do: safe
  defp expanded_content(content), do: Phoenix.HTML.raw(content)

  @doc """
  The default loading state, before the table's first read returns: the table's own header, and its
  frame with placeholder rows (the UI adapter's `skeleton/1`, `Shared.skeleton_rows/2` of them)
  where the rows will be, so the table holds about the room its rows will take. A screen reader
  hears the pagination's `loading_text`.

  Without a state there is no header to draw, and the frame holds five placeholder rows.
  """
  @impl true
  def render_loading(assigns) do
    loading_text =
      translate_text(assigns[:static] && assigns.static.pagination_ui.loading_text) ||
        dgettext("mishka_gervaz", "Loading...")

    assigns = assign(assigns, :loading_text, loading_text)

    assigns =
      assigns
      |> assign(:skeleton_rows, Shared.skeleton_rows(assigns[:static], assigns[:state]))
      |> assign(
        :ui,
        (assigns[:static] && assigns.static.ui_adapter) || MishkaGervaz.UIAdapters.Tailwind
      )

    ~H"""
    <div class="mishka-gervaz-table">
      {@static && @state && render_chrome_header(assigns)}

      <div
        data-role="gervaz-table-frame"
        class="overflow-hidden rounded-[16px] border border-[#ecebe6] bg-white shadow-[0_1px_2px_rgba(30,28,24,0.04)]"
      >
        <div aria-hidden="true" class="h-[45px] border-b border-[#ecebe6] bg-[#faf9f6]"></div>
        <.dynamic_component
          module={@ui}
          function={:skeleton}
          rows={@skeleton_rows}
          text={@loading_text}
        />
      </div>
    </div>
    """
  end

  defp render_loading_overlay(assigns) do
    loading_text = translate_text(assigns.static.pagination_ui.loading_text)
    assigns = assign(assigns, :loading_text, loading_text)

    ~H"""
    <div class="absolute inset-0 bg-white/70 flex items-center justify-center z-20 min-h-[200px]">
      <div class="flex items-center gap-2 bg-white px-4 py-2 rounded-lg shadow-md">
        <div class="inline-block size-5 animate-spin rounded-full border-2 border-[#dcdbf5] border-t-[#5b57d6]">
        </div>
        <span class="text-[12.5px] font-medium text-[#5c5a54]">{@loading_text ||
          dgettext("mishka_gervaz", "Loading...")}</span>
      </div>
    </div>
    """
  end

  @impl true
  def render_filters(assigns) do
    Shared.render_filters(assigns)
  end

  defp sort_indicator(assigns) do
    {direction, position} =
      get_sort_info(assigns.column, assigns.sort_fields, assigns.sort_field_map)

    assigns = assigns |> assign(:direction, direction) |> assign(:position, position)

    ~H"""
    <span class="ms-1 inline-flex shrink-0 items-center">
      <%= cond do %>
        <% @direction == :asc -> %>
          <span class="text-[#5b57d6]">&#9650;</span>
        <% @direction == :desc -> %>
          <span class="text-[#5b57d6]">&#9660;</span>
        <% true -> %>
          <span class="text-[#c3c0b8]">&#9650;</span>
      <% end %>
      <span :if={@position} class="ms-0.5 text-[11px] text-[#5b57d6]">{@position}</span>
    </span>
    """
  end

  defp get_sort_info(column, sort_fields, sort_field_map) do
    primary =
      case Map.get(sort_field_map, column) do
        [first | _] -> first
        _ -> column
      end

    case Enum.find_index(sort_fields, fn {f, _} -> f == primary end) do
      nil ->
        {nil, nil}

      index ->
        {_field, order} = Enum.at(sort_fields, index)
        position = if length(sort_fields) > 1, do: index + 1, else: nil
        {order, position}
    end
  end

  # The table's grid from 980px up, which owns the column tracks the header and every row lay their
  # cells on, never narrower than those tracks need.
  defp container_classes(_static) do
    "min-[980px]:grid min-[980px]:min-w-min"
  end

  @subgrid_class "min-[980px]:col-span-full min-[980px]:grid min-[980px]:grid-cols-subgrid"

  # From 980px up: spans every column of the table's grid and lays its own children on those columns.
  defp subgrid_class, do: @subgrid_class

  # Divides the rows, and with `striped` tints every second row under any hover, selection or
  # `row class` colour of its own.
  defp row_group_classes(static) do
    options = static.template_options || default_options()

    [
      "divide-y divide-[#f4f3ee]",
      options[:striped] && "[:where(&>div:nth-child(even)>.gervaz-row)]:bg-muted/20"
    ]
    |> Enum.filter(& &1)
  end

  @sticky_actions_class "min-[980px]:sticky min-[980px]:end-0 min-[980px]:z-10 " <>
                          "min-[980px]:has-[[aria-expanded=true]]:z-[11] " <>
                          "min-[980px]:bg-inherit min-[980px]:bg-[linear-gradient(#fff,#fff)] " <>
                          "min-[980px]:bg-blend-multiply " <>
                          "min-[980px]:before:pointer-events-none min-[980px]:before:absolute " <>
                          "min-[980px]:before:inset-y-0 min-[980px]:before:end-full " <>
                          "min-[980px]:before:w-4 min-[980px]:before:bg-inherit " <>
                          "min-[980px]:before:bg-[linear-gradient(#fff,#fff)] " <>
                          "min-[980px]:before:bg-blend-multiply " <>
                          "min-[980px]:before:[mask-image:linear-gradient(to_left,#000,transparent)] " <>
                          "min-[980px]:rtl:before:[mask-image:linear-gradient(to_right,#000,transparent)]"

  @sticky_actions_bleed "min-[980px]:-my-[14px] min-[980px]:self-stretch min-[980px]:py-[14px]"

  # The Actions cell's classes on a screen 980px or wider while `actions_layout` keeps `sticky` on:
  # pinned to the frame's right edge above the cells that scroll under it, in its row's colour laid
  # over the frame's white, with a 16px fade of that colour on its left that the cells scroll out
  # under, one layer higher while a control inside it has `aria-expanded="true"`, and, with `bleed?`,
  # reaching over the row's 14px of vertical padding.
  defp sticky_actions_class(static, bleed?) do
    case {sticky_actions?(static), bleed?} do
      {false, _bleed?} -> nil
      {true, true} -> @sticky_actions_class <> " " <> @sticky_actions_bleed
      {true, false} -> @sticky_actions_class
    end
  end

  # Whether the Actions column is pinned: always, unless `actions_layout` sets `sticky false`.
  defp sticky_actions?(%{row_actions_layout: %{sticky: false}}), do: false
  defp sticky_actions?(_static), do: true

  # The table grid's column tracks: 44px for the checkboxes, 34px for the expand caret, each visible
  # column's track, and with row actions the Actions track (`actions_track/1`).
  defp grid_template_columns(show_expand, show_checkboxes, visible_columns, actions_track) do
    column_tracks =
      visible_columns
      |> Enum.with_index()
      |> Enum.map(fn {column, index} -> column_track(column, index) end)

    [show_checkboxes && "44px", show_expand && "34px"]
    |> Kernel.++(column_tracks)
    |> Kernel.++([actions_track])
    |> Enum.filter(& &1)
    |> Enum.join(" ")
  end

  # The Actions track: `actions_layout`'s `width`, or `max-content`, as wide as the widest Actions
  # cell in the header and the rows.
  defp actions_track(%{row_actions_layout: %{width: width}}) when is_binary(width), do: width
  defp actions_track(_static), do: "max-content"

  @scrollbar_class "[scrollbar-width:thin] [scrollbar-color:#d5d3cb_transparent] " <>
                     "[&::-webkit-scrollbar]:h-2 [&::-webkit-scrollbar-track]:bg-transparent " <>
                     "[&::-webkit-scrollbar-thumb]:rounded-full [&::-webkit-scrollbar-thumb]:bg-[#d5d3cb] " <>
                     "[&::-webkit-scrollbar-thumb:hover]:bg-[#bdbab1]"

  defp scrollbar_class, do: @scrollbar_class

  defp column_track(%{ui: %{width: width}}, _index) when is_binary(width), do: width
  defp column_track(column, index), do: type_track(Map.get(column, :type_module), index)

  defp type_track(Types.Column.Badge, _index), do: "minmax(95px,0.8fr)"
  defp type_track(Types.Column.Bars, _index), do: "minmax(105px,0.9fr)"
  defp type_track(Types.Column.Boolean, _index), do: "minmax(90px,0.7fr)"
  defp type_track(Types.Column.Number, _index), do: "minmax(90px,0.7fr)"
  defp type_track(Types.Column.Date, _index), do: "minmax(120px,1fr)"
  defp type_track(Types.Column.DateTime, _index), do: "minmax(150px,1.1fr)"
  defp type_track(Types.Column.Tags, _index), do: "minmax(140px,1.2fr)"
  defp type_track(Types.Column.Avatars, _index), do: "minmax(120px,1fr)"
  defp type_track(Types.Column.Link, _index), do: "minmax(140px,1.2fr)"
  defp type_track(_type_module, 0), do: "minmax(190px,1.7fr)"
  defp type_track(_type_module, _index), do: "minmax(0,1fr)"

  # Every header cell's type, the Actions cell's included.
  @header_type "px-[16px] text-[11px] font-bold tracking-[0.03em] text-[#8a877f]"

  defp header_type, do: @header_type

  defp header_cell_classes(column, sortable_columns) do
    base = "min-w-0 text-start " <> @header_type

    sortable_extra =
      if column.name in sortable_columns, do: " cursor-pointer", else: ""

    case column.ui do
      %{header_class: header_class} when not is_nil(header_class) -> header_class
      _ -> base <> sortable_extra
    end
  end

  defp column_label(column),
    do: resolve_label(column.label) || translate_text(Phoenix.Naming.humanize(column.name))

  defp row_classes(static, _state, record, selected?) do
    options = static.template_options || default_options()
    custom_class = get_custom_row_class(static, record)
    theme_row_class = static.theme && static.theme[:row_class]

    [
      theme_row_class || (options[:hoverable] != false && "hover:bg-accent/50"),
      selected? && "bg-accent",
      custom_class
    ]
    |> Enum.filter(& &1)
  end

  defp get_custom_row_class(static, record) do
    case get_in(static.config, [:row, :class, :apply]) do
      apply_fn when is_function(apply_fn, 1) -> apply_fn.(record)
      _ -> nil
    end
  end

  defp cell_classes(column) do
    case column.ui do
      %{class: class} when not is_nil(class) -> class
      _ -> "flex items-center min-w-0 px-[16px] text-sm text-foreground"
    end
  end

  defp toggle_all_js(current_select_all, scope) do
    js = JS.push("toggle_select_all")

    if current_select_all do
      Shared.uncheck_all(js, scope)
    else
      Shared.check_all_table(js, scope)
    end
  end
end
