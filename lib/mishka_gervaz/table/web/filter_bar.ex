defmodule MishkaGervaz.Table.Web.FilterBar do
  @moduledoc """
  A resource's table filters, drawn without the table, for a page that keeps its own list: a log
  streamed as it is written, keyed by a field other than `id`, paged by its own keyset, held while
  the reader pauses it. The page reads its rows itself; the filter bar only draws the filters and
  tells the page what the reader chose.

      <.live_component
        module={MishkaGervaz.Table.Web.FilterBar}
        id="events-filters"
        resource={MyApp.Event}
        current_user={@current_user}
        values={@filters}
      />

  The filters, their order, labels, options, defaults, `restricted` and `visible` rules, and the
  look are the resource's `table` (`filters`, `filter_groups`, `presentation`): the table's
  template draws them with its `c:MishkaGervaz.Table.Behaviours.Template.render_filters/1`, as it
  does above its rows, so a custom template lays them out the page's way. Their pushes
  (`"filter"`, `"set_filter"`, `"remove_filter"`, `"clear_filters"`) reach the filter bar, which reads
  them as the table does (`MishkaGervaz.Table.Web.Events.form_values/2`,
  `MishkaGervaz.Table.Web.Events.set_filter/3`).

  ## Assigns

  - `id` - Unique component ID
  - `resource` - Ash resource with a `mishka_gervaz` `table` that declares `filters`
  - `current_user` - Current user, for `restricted` filters
  - `values` - The values the filters show, by filter name (atom or string keys), parsed as the
    form's values are (`MishkaGervaz.Table.Web.Events.given_values/2`). The page holds them (in its
    URL, say) and hands them on every render; the filter bar shows them as they are. Without
    `values` the filters open with their `default`.

  ## Slots

  - `filter_actions` - drawn at the end of the filter bar, as on the table

  ## What the page hears

  Each change the reader makes sends the page's process `{:gervaz_filter, id, values}`, the
  filters' new values by filter name (a value cleared is left out); a push that changes nothing
  sends nothing. The page reads its list again and hands the values back as `values`:

      def handle_info({:gervaz_filter, "events-filters", values}, socket),
        do: {:noreply, push_patch(socket, to: ~p"/events?\#{query(values)}")}

  The filter bar holds only the filters the reader may use (`restricted` and `visible`, as the
  table draws them), so a custom template's `render_filters/1` lays out `@static.filters` as they
  are, and a value the reader may not set is never read from the form. A filter whose input needs
  the table's read (a `:relation` filter in `:static` mode, whose options come with the table's
  rows, or a `:tabs` filter's counts) is left out: the filter bar has no read of the table to run
  them on.

  ## A searchable relation filter

  A `:relation` filter in `:search` or `:search_multi` mode reads its own options, a page at a
  time, so the filter bar keeps it: a combobox that searches as it is typed and shows "Load more"
  past `page_size`, for a list that may grow long, such as a master's sites:

      filter :site, :relation do
        restricted true
        resource MyApp.Site
        mode :search
        display_field :name
        search_field :name
        page_size 15
      end

  Its pushes (`"relation_focus"`, `"relation_search"`, `"relation_load_more"`,
  `"relation_close_dropdown"`) read its options as the table's do
  (`MishkaGervaz.Table.Web.Events.RelationFilterHandler`); a pick (`"relation_select"`,
  `"relation_clear"`, `"relation_toggle"`) is taken by
  `MishkaGervaz.Table.Web.Events.RelationFilterHandler.picked/3` and told to the page as any other
  change. A value the page hands it, from its URL say, is labelled once with one read of the
  related resource; a value the reader picked already has its label.
  """

  use Phoenix.LiveComponent

  import MishkaGervaz.Helpers, only: [dynamic_component: 1]

  alias MishkaGervaz.Table.Web.{Events, State}
  alias MishkaGervaz.Table.Web.Events.RelationFilterHandler
  alias MishkaGervaz.Table.Web.State.Helpers, as: StateHelpers

  @reads ~w(focus search load_more close_dropdown)
  @picks ~w(select clear toggle)

  @impl true
  def mount(socket), do: {:ok, assign(socket, table_state: nil, filter_actions: nil)}

  @impl true
  def update(assigns, socket) do
    state = socket.assigns.table_state || opened(assigns)

    state =
      case Map.fetch(assigns, :values) do
        {:ok, values} when is_map(values) ->
          labelled(%{state | filter_values: Events.given_values(state, values)})

        _not_given ->
          state
      end

    new_socket =
      assign(socket,
        id: assigns.id,
        table_state: state,
        filter_actions: Map.get(assigns, :filter_actions, socket.assigns.filter_actions)
      )

    {:ok, new_socket}
  end

  defp opened(assigns) do
    state = State.init(assigns.id, assigns.resource, Map.get(assigns, :current_user))

    filters =
      Enum.filter(
        state.static.filters,
        &(MishkaGervaz.Helpers.accessible?(&1, state) and not reads_rows?(&1))
      )

    %{state | static: %{state.static | filters: filters}, supports_archive: false}
  end

  defp reads_rows?(%{type: :relation, mode: mode}) when mode in [:search, :search_multi],
    do: false

  defp reads_rows?(%{type: :relation}), do: true
  defp reads_rows?(%{type: :tabs, counts: counts}) when counts not in [false, nil], do: true
  defp reads_rows?(_filter), do: false

  @impl true
  def render(assigns) do
    state = assigns.table_state
    template = state.template || MishkaGervaz.Table.Templates.Table

    assigns =
      assign(assigns,
        static: state.static,
        state: state,
        template: template
      )

    ~H"""
    <div id={@id} data-gervaz-filter-bar>
      <.dynamic_component
        module={@template}
        function={:render_filters}
        static={@static}
        state={@state}
        myself={@myself}
        filter_actions={@filter_actions}
      />
    </div>
    """
  end

  @impl true
  def handle_event("filter", %{"_target" => ["reset"]}, socket), do: chosen(%{}, socket)

  def handle_event("filter", params, socket),
    do: params |> Events.form_values(socket.assigns.table_state) |> chosen(socket)

  def handle_event("set_filter", %{"name" => name} = params, socket) when is_binary(name) do
    case Events.set_filter(socket.assigns.table_state, name, params["value"]) do
      {:ok, values} -> chosen(values, socket)
      :error -> {:noreply, socket}
    end
  end

  def handle_event("remove_filter", %{"name" => name}, socket) when is_binary(name) do
    state = socket.assigns.table_state

    values =
      Map.reject(state.filter_values, fn {filter, _value} -> to_string(filter) == name end)

    chosen(values, socket)
  end

  def handle_event("clear_filters", _params, socket), do: chosen(%{}, socket)

  def handle_event("relation_" <> action, params, socket) when action in @reads do
    state = socket.assigns.table_state
    Events.relation_filter_handler(state).handle(action, params, state, socket)
  end

  def handle_event("relation_" <> action, params, socket) when action in @picks do
    state = socket.assigns.table_state

    case RelationFilterHandler.picked(action, params, state) do
      {:ok, new_state} ->
        {:noreply, new_socket} = told(new_state, socket)
        {:noreply, RelationFilterHandler.every_option(new_socket, params, state)}

      :error ->
        {:noreply, socket}
    end
  end

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  defp told(new_state, socket) do
    new_socket = assign(socket, :table_state, new_state)

    if new_state.filter_values != socket.assigns.table_state.filter_values,
      do: send(self(), {:gervaz_filter, socket.assigns.id, new_state.filter_values})

    {:noreply, new_socket}
  end

  defp labelled(state) do
    relation_state =
      state.static.filters
      |> Enum.filter(&(&1.type == :relation))
      |> Enum.reject(&labelled?(&1, state))
      |> Enum.reduce(
        state.relation_filter_state || %{},
        &StateHelpers.hydrate_filter(&1, &2, state)
      )

    %{state | relation_filter_state: relation_state}
  end

  defp labelled?(filter, state) do
    known =
      state.relation_filter_state
      |> Map.get(filter.name, %{})
      |> Map.get(:selected_options, [])
      |> MapSet.new(fn {_label, value} -> to_string(value) end)

    state.filter_values
    |> StateHelpers.extract_selected_ids(filter.name)
    |> Enum.all?(&MapSet.member?(known, &1))
  end

  defp chosen(values, socket) do
    state = socket.assigns.table_state

    {values, _relation_state} =
      MishkaGervaz.Helpers.invalidate_dependents(values, state.filter_values, state)

    case values == state.filter_values do
      true ->
        {:noreply, socket}

      false ->
        send(self(), {:gervaz_filter, socket.assigns.id, values})
        {:noreply, assign(socket, :table_state, %{state | filter_values: values})}
    end
  end
end
