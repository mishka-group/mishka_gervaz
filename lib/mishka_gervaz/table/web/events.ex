defmodule MishkaGervaz.Table.Web.Events do
  @moduledoc """
  Handles all table events for MishkaGervaz.

  This module centralizes event handling for:
  - Sorting
  - Filtering: `"filter"` takes the table's whole filter form, and `"set_filter"` sets one filter
    and keeps the rest (see "One filter from a button")
  - Row actions (delete, edit, custom events, the row drawer's `open_drawer` and `close_drawer`).
    A `"delete"` (or `"destroy"`), `"unarchive"` or `"permanent_destroy"` runs only for a table
    that shows a row action of that type (`:destroy`, `:unarchive`, `:permanent_destroy`), among
    its row actions or a dropdown's items; any other table answers it with nothing. A restore and a
    permanent delete follow the archive's `restricted true` too: they run for a master.
  - A row action, a dropdown's item or a bulk action runs, asks its question or opens its drawer only
    for a reader and in a view it is for: `restricted true` is a master's, `visible :active` and
    `:archived` are that view's (`MishkaGervaz.Table.Web.State.Helpers.action_runs?/2`). Otherwise its
    event is answered with nothing. A `visible` of `true`, `false` or a function decides what is
    drawn, and no event asks it; a policy on the resource's action is the guard.
  - The question window a row or bulk action's `confirm` asks (`ask`, `question_typed`,
    `question_confirm`, `question_cancel`; see `MishkaGervaz.Question`)
  - Picks: `"toggle_select"` for one row, `"toggle_select_page"` for every row the page shows (see
    "The rows of the page"), `"toggle_select_all"` for every row the filters find, and
    `"clear_selection"`
  - Bulk actions
  - Row expansion: `"expand_row"` unfolds a row, or folds the open one, and `"close_expanded"` folds
    it. With `ask_first` among their values they ask before they drop a form that holds changes, see
    "A form in an unfolded row"
  - Archive status changes
  - Pagination, Load more and Load earlier
  - A group's Load more (`"load_more_group"`), see "Rows in groups"
  - Template switching (`"switch_template"`), with the `on_template_switch` hook
  - Reloading, the error state's Retry (`"reload"`)

  ## Rows in groups

  A template that draws its rows in groups, such as the columns of a board, loads more rows of one
  group in place: its button pushes `"load_more_group"` with the group's name, and the table reads
  the next rows of that group and adds them to its stream
  (`MishkaGervaz.Table.Web.DataLoader.load_group/3`). The resource's `on_load_group` hook says which
  rows a group holds:

      hooks do
        on_load_group fn query, group, _state ->
          Ash.Query.filter(query, lane == ^group)
        end
      end

      <button phx-click="load_more_group" phx-value-group="todo" phx-target={@myself}>More</button>

  `state.groups` says, by group, how many rows its Load more added and whether it has more.

  ## One filter from a button

  `"filter"` reads every filter of the table from the form that pushed it, so a filter the form
  does not hold is cleared (unless it is a `:relation` filter or one with `visible false`). A
  custom template that draws a filter as buttons beside the search box, such as tabs or chips,
  pushes `"set_filter"` with the filter's `name` and its `value` instead: that filter takes the
  value, an empty one clears it, and every other filter keeps what it holds, the words typed in the
  search box included.

      <button phx-click={JS.push("set_filter", value: %{name: "status", value: "open"}, target: @myself)}>
        Open
      </button>

  A `name` the table has no filter of changes nothing. The table reads again only when the value
  changed, and runs its `on_filter` hook as `"filter"` does.

  ## The rows of the page

  `"toggle_select_page"` ticks the rows the page shows that are not ticked yet, or takes the tick off
  each when all of them are. It is one message and one render, with one read of the rows whose tick
  changed, and the picks of other pages stay. A template's header box pushes it:

      <button phx-click="toggle_select_page" phx-target={@myself}>Tick the page</button>

  A row that the table's selection handler refuses stays as it is
  (`c:MishkaGervaz.Table.Web.Events.SelectionHandler.toggle_select_page/1`).

  ## A form in an unfolded row

  A row's caret and its Close ask "Discard your changes?" in the question window while a
  `MishkaGervaz.Form.Web.Live` in the unfolded row holds changes: Discard folds the row, and a form
  mounted with `notify_dirty` tells its page that it holds none any more; Keep editing leaves the row
  and the text as they are. The button of a custom template asks the same with `ask_first`:

      <button phx-click="close_expanded" phx-value-ask_first phx-target={@myself}>Close</button>

  Without it the events fold at once, for a page that has asked already or folds after a save.

  ## Sub-builders

  Events functionality is split into specialized sub-builders:

  - `SanitizationHandler` - Input sanitization
  - `RecordHandler` - Record CRUD operations
  - `SelectionHandler` - Selection state management
  - `BulkActionHandler` - Bulk action execution
  - `HookRunner` - Hook execution
  - `RelationFilterHandler` - Relation filter search/select events

  ## Customization

  You can override individual sub-builders via DSL:

      mishka_gervaz do
        table do
          events do
            sanitization MyApp.CustomSanitizationHandler
            record MyApp.CustomRecordHandler
            selection MyApp.CustomSelectionHandler
            bulk_action MyApp.CustomBulkActionHandler
            hooks MyApp.CustomHookRunner
            relation_filter MyApp.CustomRelationFilterHandler
          end
        end
      end

  Or override the entire Events module:

      mishka_gervaz do
        table do
          events MyApp.CustomEvents
        end
      end

  See `MishkaGervaz.Table.Web.Events.SanitizationHandler`,
  `MishkaGervaz.Table.Web.Events.RecordHandler`,
  `MishkaGervaz.Table.Web.Events.SelectionHandler`,
  `MishkaGervaz.Table.Web.Events.BulkActionHandler`,
  `MishkaGervaz.Table.Web.Events.HookRunner`,
  `MishkaGervaz.Table.Web.Events.RelationFilterHandler`,
  `MishkaGervaz.Table.Web.State`,
  `MishkaGervaz.Table.Web.DataLoader`,
  `MishkaGervaz.Table.Web.Live`.
  """

  alias MishkaGervaz.Table.Web.{State, DataLoader}
  alias MishkaGervaz.Table.Web.State.Helpers, as: StateHelpers

  alias MishkaGervaz.Table.Web.Events.{
    SanitizationHandler,
    RecordHandler,
    SelectionHandler,
    BulkActionHandler,
    HookRunner,
    RelationFilterHandler
  }

  alias MishkaGervaz.Resource.Info.Table, as: Info
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo
  alias MishkaGervaz.Form.Web.Live, as: FormLive
  alias MishkaGervaz.Errors
  alias MishkaGervaz.LatePicks
  alias MishkaGervaz.Question
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Types.Filter.DateRange
  alias Phoenix.LiveView.{AsyncResult, Component, Comprehension, Rendered}

  @type socket :: Phoenix.LiveView.Socket.t()
  @type state :: State.t()

  @doc """
  Main event handler dispatcher.

  Called from LiveComponent's handle_event callback.
  """
  @callback handle(event :: String.t(), params :: map(), socket :: socket()) ::
              {:noreply, socket()}

  @doc false
  @spec sanitization_handler(State.t()) :: module()
  def sanitization_handler(state) do
    get_events_config(state, :sanitization) ||
      SanitizationHandler.Default
  end

  @doc false
  @spec record_handler(State.t()) :: module()
  def record_handler(state) do
    get_events_config(state, :record) || RecordHandler.Default
  end

  @doc false
  @spec selection_handler(State.t()) :: module()
  def selection_handler(state) do
    get_events_config(state, :selection) || SelectionHandler.Default
  end

  @doc false
  @spec bulk_action_handler(State.t()) :: module()
  def bulk_action_handler(state) do
    get_events_config(state, :bulk_action) || BulkActionHandler.Default
  end

  @doc false
  @spec hook_runner(State.t()) :: module()
  def hook_runner(state) do
    get_events_config(state, :hooks) || HookRunner.Default
  end

  @doc false
  @spec relation_filter_handler(State.t()) :: module()
  def relation_filter_handler(state) do
    get_events_config(state, :relation_filter) || RelationFilterHandler.Default
  end

  @doc false
  @spec get_events_config(State.t(), atom()) :: module() | nil
  def get_events_config(state, key) do
    case Info.events(state.static.resource) do
      config when is_map(config) -> Map.get(config, key)
      _ -> nil
    end
  end

  @doc false
  @spec sanitize(State.t(), any()) :: any()
  def sanitize(state, value), do: sanitization_handler(state).sanitize(value)

  @doc false
  @spec sanitize_column(State.t(), String.t()) :: atom()
  def sanitize_column(state, column), do: sanitization_handler(state).sanitize_column(column)

  @doc false
  @spec sanitize_page(State.t(), term()) :: pos_integer() | nil
  def sanitize_page(state, page), do: sanitization_handler(state).sanitize_page(page)

  @doc false
  @spec get_record(State.t(), String.t(), :active | :archived) :: map() | nil
  def get_record(state, id, archive_status) do
    record_handler(state).get_record(state, id, archive_status)
  end

  @doc false
  @spec delete_record(State.t(), map()) :: {:ok, map()} | {:error, any()}
  def delete_record(state, record) do
    record_handler(state).delete_record(state, record)
  end

  @doc false
  @spec destroy_record(State.t(), map(), atom()) :: {:ok, map()} | {:error, any()}
  def destroy_record(state, record, action) do
    record_handler(state).destroy_record(state, record, action)
  end

  @doc false
  @spec unarchive_record(State.t(), map()) :: {:ok, map()} | {:error, any()}
  def unarchive_record(state, record) do
    record_handler(state).unarchive_record(state, record)
  end

  @doc false
  @spec permanent_destroy_record(State.t(), map()) :: {:ok, map()} | {:error, any()}
  def permanent_destroy_record(state, record) do
    record_handler(state).permanent_destroy_record(state, record)
  end

  @doc false
  @spec update_record(State.t(), map(), atom()) :: {:ok, map()} | {:error, any()}
  def update_record(state, record, action) do
    record_handler(state).update_record(state, record, action)
  end

  @doc false
  @spec toggle_select(State.t(), String.t()) :: State.t()
  def toggle_select(state, id) do
    selection_handler(state).toggle_select(state, id)
  end

  @doc false
  @spec toggle_select_all(State.t()) :: State.t()
  def toggle_select_all(state) do
    selection_handler(state).toggle_select_all(state)
  end

  @doc false
  @spec toggle_select_page(State.t()) :: State.t()
  def toggle_select_page(state) do
    selection_handler(state).toggle_select_page(state)
  end

  @doc false
  @spec clear_selection(State.t()) :: State.t()
  def clear_selection(state) do
    selection_handler(state).clear_selection(state)
  end

  @doc false
  @spec get_selected_ids(State.t()) :: MapSet.t()
  def get_selected_ids(state) do
    selection_handler(state).get_selected_ids(state)
  end

  @doc false
  @spec execute_bulk_action(map() | nil, MapSet.t(), State.t(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def execute_bulk_action(bulk_action, selected_ids, state, socket) do
    bulk_action_handler(state).execute(bulk_action, selected_ids, state, socket)
  end

  @doc false
  @spec run_hook(State.t(), atom() | tuple(), list()) :: any()
  def run_hook(state, hook_name, args) do
    hook_runner(state).run_hook(state.static.hooks, hook_name, args)
  end

  @doc false
  @spec apply_hook_result(State.t(), atom() | tuple(), list(), Phoenix.LiveView.Socket.t()) ::
          Phoenix.LiveView.Socket.t() | {:halt, Phoenix.LiveView.Socket.t()}
  def apply_hook_result(state, hook_name, args, default_socket) do
    hook_runner(state).apply_hook_result(state.static.hooks, hook_name, args, default_socket)
  end

  @doc false
  @spec run_action_hook(State.t(), atom(), atom(), list()) :: any()
  def run_action_hook(state, phase, action_name, args) do
    run_hook(state, {phase, action_name}, args)
  end

  @doc false
  @spec apply_action_hook_socket(
          State.t(),
          atom(),
          atom(),
          list(),
          Phoenix.LiveView.Socket.t()
        ) :: Phoenix.LiveView.Socket.t()
  def apply_action_hook_socket(state, phase, action_name, args, default_socket) do
    full_args = adapt_hook_args(state, {phase, action_name}, args, default_socket)

    case apply_hook_result(state, {phase, action_name}, full_args, default_socket) do
      {:halt, socket} -> socket
      socket -> socket
    end
  end

  @doc false
  @spec adapt_hook_args(
          State.t(),
          {atom(), atom()},
          list(),
          Phoenix.LiveView.Socket.t()
        ) :: list()
  def adapt_hook_args(state, hook_key, args, socket) do
    hooks = state.static.hooks || %{}

    case Map.get(hooks, hook_key) do
      fun when is_function(fun, 3) -> args ++ [socket]
      _ -> args
    end
  end

  @doc false
  @spec halted_before_action?(State.t(), atom(), atom(), list()) :: boolean()
  def halted_before_action?(state, phase, action_name, args) do
    case run_action_hook(state, phase, action_name, args) do
      {:halt, _} -> true
      _ -> false
    end
  end

  @doc false
  @spec put_error_flash(Phoenix.LiveView.Socket.t(), any()) :: Phoenix.LiveView.Socket.t()
  def put_error_flash(socket, error) do
    message = Errors.format_flash_message(error)
    send(self(), {:put_flash, :error, message})
    socket
  end

  @doc """
  Runs a failed row action's `on_row_action_error` hook, then puts the error flash. A hook answering
  `{:halt, socket}` puts no flash.
  """
  @spec report_row_error(State.t(), atom(), any(), any(), Phoenix.LiveView.Socket.t()) ::
          Phoenix.LiveView.Socket.t()
  def report_row_error(state, action_name, reason, error, socket) do
    hook_key = {:on_row_action_error, action_name}
    args = adapt_hook_args(state, hook_key, [reason, state], socket)

    case apply_hook_result(state, hook_key, args, socket) do
      {:halt, socket} -> socket
      socket -> put_error_flash(socket, error)
    end
  end

  @doc false
  @spec do_handle(String.t(), map(), State.t(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def do_handle("sort", %{"column" => column}, state, socket) do
    field_atom = sanitize_column(state, column)

    case Map.has_key?(state.static.sort_field_map || %{}, field_atom) do
      true ->
        socket = DataLoader.apply_sort(socket, state, field_atom)

        updated_state = socket.assigns.table_state
        sort_info = List.first(updated_state.sort_fields)
        socket = apply_hook_result(state, :on_sort, [sort_info, socket], socket)

        {:noreply, socket}

      false ->
        {:noreply, socket}
    end
  end

  def do_handle("sort_by", %{"column" => column, "order" => order}, state, socket)
      when is_binary(column) and order in ["asc", "desc"] do
    column = Enum.find(Map.keys(state.static.sort_field_map || %{}), &(to_string(&1) == column))
    socket = DataLoader.set_sort(socket, state, column, String.to_existing_atom(order))

    updated_state = socket.assigns.table_state

    socket =
      apply_hook_result(state, :on_sort, [List.first(updated_state.sort_fields), socket], socket)

    {:noreply, socket}
  end

  def do_handle("sort_by", _params, _state, socket), do: {:noreply, socket}

  def do_handle("filter", %{"_target" => ["reset"]} = _params, state, socket),
    do: {:noreply, cleared(state, socket)}

  def do_handle("filter", params, state, socket) do
    params
    |> form_values(state)
    |> filtered(state, socket)
  end

  def do_handle("set_filter", %{"name" => name} = params, state, socket) when is_binary(name) do
    case set_filter(state, name, params["value"]) do
      {:ok, filter_values} -> filtered(filter_values, state, socket)
      :error -> {:noreply, socket}
    end
  end

  def do_handle("set_filter", _params, _state, socket), do: {:noreply, socket}

  def do_handle("remove_filter", %{"name" => name}, state, socket) do
    case Enum.find(state.static.filters, &(to_string(&1.name) == name)) do
      %{name: filter_name} -> removed(filter_name, fixed?(state, filter_name), state, socket)
      nil -> {:noreply, socket}
    end
  end

  def do_handle("clear_filters", _params, state, socket),
    do: {:noreply, cleared(state, socket)}

  def do_handle("archive_filter", params, state, socket) do
    status = params["status"] || params["value"]

    status_atom =
      case sanitize(state, status) do
        "archived" -> :archived
        _ -> :active
      end

    socket = DataLoader.apply_archive_status(socket, state, status_atom)
    {:noreply, socket}
  end

  def do_handle("load_more", _params, state, socket) do
    socket = DataLoader.load_more(socket, state)
    {:noreply, socket}
  end

  def do_handle("load_earlier", _params, state, socket),
    do: {:noreply, DataLoader.load_earlier(socket, state)}

  def do_handle("reload", _params, state, socket),
    do: {:noreply, DataLoader.reload(socket, state)}

  def do_handle("prev_page", _params, state, socket) do
    if state.page > 1 do
      socket =
        DataLoader.load_async(socket, state, page: state.page - 1, reset: true, history: :push)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def do_handle("next_page", _params, state, socket) do
    has_more = state.has_more? or (state.total_pages && state.page < state.total_pages)

    if has_more do
      socket =
        DataLoader.load_async(socket, state, page: state.page + 1, reset: true, history: :push)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def do_handle("go_to_page", %{"page" => page}, state, socket) do
    page_num = sanitize_page(state, page) || 1
    page_num = max(1, min(page_num, state.total_pages || page_num))

    state
    |> StateHelpers.readable_page(page_num)
    |> go_to_page(state, socket)
  end

  def do_handle("change_page_size", %{"size" => size}, state, socket) do
    state
    |> sanitize_page(size)
    |> change_page_size(state, socket)
  end

  def do_handle("delete", %{"id" => _id} = params, state, socket) do
    case shows_row_action?(state, :destroy) do
      true -> delete_row(params, state, socket)
      false -> {:noreply, socket}
    end
  end

  def do_handle("destroy", params, state, socket) do
    do_handle("delete", params, state, socket)
  end

  def do_handle("unarchive", %{"id" => _id} = params, state, socket) do
    case runs_on_archived?(state, :unarchive) do
      true -> unarchive_row(params, state, socket)
      false -> {:noreply, socket}
    end
  end

  def do_handle("permanent_destroy", %{"id" => _id} = params, state, socket) do
    case runs_on_archived?(state, :permanent_destroy) do
      true -> permanent_destroy_row(params, state, socket)
      false -> {:noreply, socket}
    end
  end

  def do_handle("show_modal", %{"id" => id}, state, socket) do
    id = sanitize(state, id)
    send(self(), {:show_modal, id})
    {:noreply, socket}
  end

  def do_handle("edit_modal", %{"id" => id}, state, socket) do
    id = sanitize(state, id)
    send(self(), {:edit_modal, id})
    {:noreply, socket}
  end

  def do_handle("show_versions", %{"id" => id}, state, socket) do
    id = sanitize(state, id)
    send(self(), {:show_versions, id})
    {:noreply, socket}
  end

  def do_handle("open_drawer", %{"action" => name, "id" => id}, state, socket) do
    with %{type: :drawer} = action <- find_row_action(state, name),
         true <- StateHelpers.action_runs?(action, state),
         %{} = record <- get_record(state, sanitize(state, id), state.archive_status) do
      {:noreply, Phoenix.Component.assign(socket, :row_drawer, %{action: action, record: record})}
    else
      _no_row -> {:noreply, Phoenix.Component.assign(socket, :row_drawer, nil)}
    end
  end

  def do_handle("close_drawer", _params, _state, socket),
    do: {:noreply, Phoenix.Component.assign(socket, :row_drawer, nil)}

  def do_handle("ask", %{"ask" => event, "question" => name} = params, state, socket)
      when is_binary(event) do
    values = Map.drop(params, ["ask", "question", "record", "scope"])

    question =
      case ask(params["scope"], name, params, state) do
        %{} = question -> Question.pending(question, event, values)
        nil -> nil
      end

    {:noreply, Phoenix.Component.assign(socket, :question, question)}
  end

  def do_handle("question_typed", %{"answer" => typed}, _state, socket) do
    case socket.assigns[:question] do
      %{} = question ->
        {:noreply,
         Phoenix.Component.assign(socket, :question, Question.put_typed(question, typed))}

      nil ->
        {:noreply, socket}
    end
  end

  def do_handle("question_confirm", params, state, socket) do
    with %{} = question <- socket.assigns[:question],
         question = Question.put_typed(question, params["answer"]),
         true <- Question.answered?(question) do
      socket = Phoenix.Component.assign(socket, :question, nil)
      do_handle(question.event, question.params, state, socket)
    else
      false ->
        refused =
          socket.assigns.question |> Question.put_typed(params["answer"]) |> Question.refuse()

        {:noreply, Phoenix.Component.assign(socket, :question, refused)}

      nil ->
        {:noreply, socket}
    end
  end

  def do_handle("question_cancel", _params, _state, socket),
    do: {:noreply, Phoenix.Component.assign(socket, :question, nil)}

  def do_handle("row_action", params, state, socket) do
    event_name = sanitize(state, params["event"])

    case refuses_event?(state, event_name) do
      true -> {:noreply, socket}
      false -> run_row_action(event_name, params, state, socket)
    end
  end

  def do_handle("custom_event", params, state, socket) do
    event_name = sanitize(state, params["event"])

    case refuses_event?(state, event_name) do
      true -> {:noreply, socket}
      false -> run_custom_event(event_name, params, state, socket)
    end
  end

  def do_handle(event, %{"ask_first" => asked} = params, state, socket)
      when event in ["expand_row", "close_expanded"] do
    fold = %{
      table: state.static.id,
      event: event,
      params: Map.delete(params, "ask_first"),
      discard?: asked == "answered"
    }

    case forms_in_row(state) do
      [] ->
        do_handle(event, fold.params, state, socket)

      forms ->
        FormLive.leave(forms, fold)
        {:noreply, socket}
    end
  end

  def do_handle("expand_row", %{"id" => id}, state, socket) do
    id = sanitize(state, id)

    cond do
      id == state.expanded_id -> collapse_row(id, state, socket)
      refuses_expand?(state) -> {:noreply, socket}
      true -> open_row(id, state, socket)
    end
  end

  def do_handle("close_expanded", _params, state, socket) do
    old_expanded_id = state.expanded_id
    state = State.update(state, expanded_id: nil, expanded_data: nil)

    socket =
      socket
      |> Phoenix.LiveView.push_event("remove_expanded", %{
        id: "#{state.static.id}-expanded-tbody"
      })
      |> Phoenix.Component.assign(:table_state, state)

    socket =
      if old_expanded_id do
        get_record(state, old_expanded_id, state.archive_status)
        |> then(&safe_stream_reinsert(socket, state, &1))
      else
        socket
      end

    {:noreply, socket}
  end

  def do_handle("toggle_select", %{"id" => id}, state, socket) do
    id = sanitize(state, id)
    state = toggle_select(state, id)
    record = get_record(state, id, state.archive_status)

    socket =
      socket
      |> Phoenix.Component.assign(:table_state, state)
      |> safe_stream_reinsert(state, record)

    socket = apply_hook_result(state, :on_select, [state.selected_ids, socket], socket)

    {:noreply, socket}
  end

  def do_handle("toggle_select_all", _params, state, socket) do
    state = state |> toggle_select_all() |> State.settle_select_all()
    socket = Phoenix.Component.assign(socket, :table_state, state)
    socket = apply_hook_result(state, :on_select, [state.selected_ids, socket], socket)

    {:noreply, socket}
  end

  def do_handle("toggle_select_page", _params, state, socket) do
    new_state = toggle_select_page(state)

    changed =
      Enum.filter(
        state.shown_ids || [],
        &(Shared.record_checked?(state, &1) != Shared.record_checked?(new_state, &1))
      )

    new_socket =
      socket
      |> Phoenix.Component.assign(:table_state, new_state)
      |> redraw_picks(new_state, changed)

    hooked =
      apply_hook_result(new_state, :on_select, [new_state.selected_ids, new_socket], new_socket)

    {:noreply, hooked}
  end

  def do_handle("clear_selection", _params, state, socket) do
    chosen = if state.select_all?, do: [], else: MapSet.to_list(state.selected_ids)
    state = clear_selection(state)

    socket =
      socket
      |> Phoenix.Component.assign(:table_state, state)
      |> redraw_picks(state, Enum.filter(chosen, &MapSet.member?(state.shown_ids, &1)))

    socket = apply_hook_result(state, :on_select, [state.selected_ids, socket], socket)

    {:noreply, socket}
  end

  def do_handle("switch_template", %{"template" => template_name}, state, socket) do
    template_atom =
      case sanitize(state, template_name) do
        "table" -> :table
        "media_gallery" -> :media_gallery
        name -> String.to_existing_atom(name)
      end

    with {:ok, new_state} <- State.switch_template(state, template_atom),
         new_socket when is_struct(new_socket) <-
           apply_hook_result(state, :on_template_switch, [template_atom, socket], socket) do
      {:noreply, DataLoader.load_async(new_socket, new_state, page: 1, reset: true)}
    else
      {:halt, halted_socket} -> {:noreply, halted_socket}
      {:error, :template_not_allowed} -> {:noreply, socket}
    end
  rescue
    ArgumentError ->
      {:noreply, socket}
  end

  def do_handle("load_more_group", %{"group" => group}, state, socket) when is_binary(group),
    do: {:noreply, DataLoader.load_group(socket, state, sanitize(state, group))}

  def do_handle("bulk_action", %{"action" => action_name}, state, socket) do
    action_name = sanitize(state, action_name)
    action_atom = String.to_existing_atom(action_name)
    bulk_action = Enum.find(state.static.bulk_actions, fn a -> a.name == action_atom end)
    selected_ids = get_selected_ids(state)

    if refuses_bulk_action?(state, bulk_action) or Shared.bulk_selection_count(state) == 0 or
         halted_before_action?(state, :before_bulk_action, action_atom, [selected_ids, state]) do
      {:noreply, socket}
    else
      case run_hook(state, {:on_bulk_action, action_name}, [selected_ids, state]) do
        {:ok, new_state} ->
          socket = Phoenix.Component.assign(socket, :table_state, new_state)
          {:noreply, socket}

        {:send, message} ->
          send(self(), message)
          {:noreply, socket}

        _ ->
          execute_bulk_action(bulk_action, selected_ids, state, socket)
      end
    end
  end

  def do_handle("relation_" <> action, params, state, socket) do
    relation_filter_handler(state).handle(action, params, state, socket)
  end

  def do_handle("dismiss_notice", %{"name" => name}, state, socket)
      when is_binary(name) and byte_size(name) > 0 do
    notice_atom =
      state.static.notices
      |> Enum.find(&(to_string(&1.name) == name))
      |> case do
        %{name: n} -> n
        _ -> nil
      end

    if notice_atom do
      dismissed = MapSet.put(state.dismissed_notices || MapSet.new(), notice_atom)
      new_state = State.update(state, dismissed_notices: dismissed)
      {:noreply, Phoenix.Component.assign(socket, :table_state, new_state)}
    else
      {:noreply, socket}
    end
  end

  def do_handle(event, params, state, socket) do
    forward_event(state, event, params, {:table_event, event, params}, socket)
  end

  @spec forward_event(State.t(), String.t(), map(), tuple(), socket()) :: {:noreply, socket()}
  defp forward_event(state, event_name, params, message, socket) do
    case apply_hook_result(state, :on_event, [event_name, params, socket], socket) do
      {:halt, socket} ->
        {:noreply, socket}

      socket ->
        send(self(), message)
        {:noreply, socket}
    end
  end

  @spec go_to_page(integer(), State.t(), socket()) :: {:noreply, socket()}
  @spec set_filter_value(State.t(), atom(), term()) :: map()
  @doc """
  The filter values the filter form `params` holds for `state`'s table, as `"filter"` reads them:
  each filter's value sanitized and parsed by its type, an empty one left out, and a `:relation`
  filter or one with `visible false` that the form does not hold keeping the value it had. So does a
  relation filter whose pick the page had not drawn yet (`MishkaGervaz.LatePicks`). A page
  that draws a table's filters without the table (`MishkaGervaz.Table.Web.FilterBar`) reads its form
  with it too.
  """
  @spec form_values(map(), State.t()) :: map()
  def form_values(params, state) do
    {late, params} = LatePicks.posted(params, state.picks)

    state.static.filters
    |> Enum.reduce(%{}, fn %{name: name} = filter, acc ->
      field_name = to_string(name)

      value =
        case filter.type do
          :date_range ->
            DateRange.parse_value(
              %{
                from: sanitize(state, Map.get(params, "#{field_name}_from", "")),
                to: sanitize(state, Map.get(params, "#{field_name}_to", ""))
              },
              filter
            )

          _ ->
            sanitize(state, Map.get(params, field_name, ""))
        end

      cond do
        is_map_key(late, name) ->
          Map.merge(acc, Map.take(state.filter_values, [name]))

        is_nil(value) or value == "" ->
          existing = Map.get(state.filter_values, filter.name)

          if (filter.type == :relation or filter.visible == false) and existing,
            do: Map.put(acc, filter.name, existing),
            else: acc

        RelationFilterHandler.skip_relation_search_term?(filter, value) ->
          existing = Map.get(state.filter_values, filter.name)
          if existing, do: Map.put(acc, filter.name, existing), else: acc

        true ->
          Map.put(acc, filter.name, value)
      end
    end)
  end

  @doc """
  The filter values a page hands `state`'s table, by filter name (atom or string keys), parsed as
  the filter form's values are, through the table's `filter_parser`. A name the table has no
  filter of, and a nil value, are left out.
  """
  @spec given_values(State.t(), map()) :: map()
  def given_values(state, filters) when is_map(filters) do
    known =
      for filter <- state.static.filters,
          value <- [Map.get(filters, filter.name, Map.get(filters, to_string(filter.name)))],
          not is_nil(value),
          into: %{},
          do: {filter.name, value}

    parser =
      state.static.resource
      |> Info.data_loader()
      |> Map.get(:filter_parser, DataLoader.Default.filter_parser())

    parser.parse_filter_values(known, state.static.filters)
  end

  @doc """
  The filter values of `state` once the filter `name` (its name as a string) takes `value`, as
  `"set_filter"` sets it: an empty value clears it, every other filter keeps what it holds. A name
  the table has no filter of, and a filter the mount fixed (`fixed_filters`), answer `:error`.
  """
  @spec set_filter(State.t(), String.t(), term()) :: {:ok, map()} | :error
  def set_filter(state, name, value) when is_binary(name) do
    case Enum.find(state.static.filters, &(to_string(&1.name) == name)) do
      nil ->
        :error

      %{name: filter_name} = filter ->
        set_unless_fixed(state, filter, fixed?(state, filter_name), value)
    end
  end

  defp set_unless_fixed(_state, _filter, true, _value), do: :error

  defp set_unless_fixed(state, filter, false, value),
    do: {:ok, set_filter_value(state, filter.name, sanitize(state, value || ""))}

  defp set_filter_value(state, name, blank) when blank in [nil, ""],
    do: Map.delete(state.filter_values, name)

  defp set_filter_value(state, name, value), do: Map.put(state.filter_values, name, value)

  defp removed(_filter_name, true, _state, socket), do: {:noreply, socket}

  defp removed(filter_name, false, state, socket) do
    new_filter_values = Map.delete(state.filter_values, filter_name)

    {new_filter_values, cleaned_relation_state} =
      MishkaGervaz.Helpers.invalidate_dependents(
        new_filter_values,
        state.filter_values,
        state
      )

    new_relation_state = Map.delete(cleaned_relation_state, filter_name)

    state =
      %{
        State.update(state, filter_values: new_filter_values)
        | relation_filter_state: new_relation_state
      }

    socket = DataLoader.load_async(socket, state, page: 1, reset: true)
    socket = apply_hook_result(state, :on_filter, [new_filter_values, socket], socket)
    {:noreply, socket}
  end

  defp cleared(state, socket) do
    filter_values = state.fixed_filters || %{}
    state = %{State.update(state, filter_values: filter_values) | relation_filter_state: %{}}
    socket = DataLoader.load_async(socket, state, page: 1, reset: true)
    apply_hook_result(state, :on_filter, [filter_values, socket], socket)
  end

  defp fixed?(state, filter_name), do: Map.has_key?(state.fixed_filters || %{}, filter_name)

  @spec filtered(map(), State.t(), socket()) :: {:noreply, socket()}
  defp filtered(filter_values, state, socket) do
    {filter_values, cleaned_relation_state} =
      MishkaGervaz.Helpers.invalidate_dependents(filter_values, state.filter_values, state)

    if filter_values == state.filter_values do
      {:noreply, socket}
    else
      state = %{state | relation_filter_state: cleaned_relation_state}
      socket = DataLoader.apply_filters(socket, state, filter_values)
      socket = apply_hook_result(state, :on_filter, [filter_values, socket], socket)
      {:noreply, socket}
    end
  end

  defp go_to_page(page, %State{page: page}, socket), do: {:noreply, socket}

  defp go_to_page(page, state, socket),
    do: {:noreply, DataLoader.load_async(socket, state, page: page, reset: true, history: :push)}

  @spec change_page_size(pos_integer() | nil, State.t(), socket()) :: {:noreply, socket()}
  defp change_page_size(nil, _state, socket), do: {:noreply, socket}

  defp change_page_size(page_size, state, socket) do
    max = state.static.max_page_size
    options = state.static.page_size_options

    clamped = if max, do: min(page_size, max), else: page_size

    effective =
      if options && clamped not in options do
        state.static.page_size
      else
        clamped
      end

    state = State.update(state, current_page_size: effective)
    socket = DataLoader.load_async(socket, state, page: 1, reset: true)
    {:noreply, socket}
  end

  @doc false
  def do_edit(state, %{"id" => id}, socket) do
    form_id = FormInfo.component_id(state.static.resource)

    if form_id do
      Phoenix.LiveView.send_update(MishkaGervaz.Form.Web.Live,
        id: form_id,
        record_id: id,
        reset: true
      )
    end

    {:noreply, socket}
  end

  # The question a press asks: a bulk action's about the rows it runs on, a row action's about
  # its row, read again under the table's read so a row that is gone asks nothing.
  @spec ask(String.t() | nil, String.t(), map(), State.t()) :: Question.t() | nil
  defp ask("bulk", name, _params, state) do
    count = Shared.bulk_selection_count(state)

    with %{confirm: confirm} = action <-
           Enum.find(state.static.bulk_actions, &(to_string(&1.name) == name)),
         true <- StateHelpers.action_runs?(action, state),
         %{} = question <- Question.build(confirm, count, count: count) do
      Map.update!(question, :title, &(name_one_row(state, action, count) || &1))
    else
      _no_question -> nil
    end
  end

  defp ask(_row, name, %{"record" => id}, state) do
    with %{confirm: confirm} = action <- find_row_action(state, name),
         true <- StateHelpers.action_runs?(action, state),
         %{} = record <- get_record(state, sanitize(state, id), state.archive_status) do
      Question.build(confirm, record)
    else
      _no_question -> nil
    end
  end

  defp ask(_scope, _name, _params, _state), do: nil

  # A bulk action on one row asks what the row's own button asks, so its question names the row.
  @spec name_one_row(State.t(), map(), non_neg_integer() | nil) :: String.t() | nil
  defp name_one_row(state, action, 1) do
    with [id] <- MapSet.to_list(reached_ids(state)),
         %{confirm: confirm} <- row_twin(state, action),
         true <- Question.about_subject?(confirm),
         %{} = record <- get_record(state, id, state.archive_status) do
      Question.title(confirm, record)
    else
      _no_name -> nil
    end
  end

  defp name_one_row(_state, _action, _count), do: nil

  @spec reached_ids(State.t()) :: MapSet.t()
  defp reached_ids(%State{select_all?: true} = state),
    do: MapSet.difference(state.shown_ids, state.excluded_ids)

  defp reached_ids(state), do: MapSet.difference(state.selected_ids, state.hidden_ids)

  @row_kinds [:destroy, :unarchive, :permanent_destroy]

  @spec row_twin(State.t(), map()) :: map() | nil
  defp row_twin(state, %{handler: {:type, kind}}) when kind in @row_kinds,
    do: Enum.find(all_row_actions(state), &match?(%{type: ^kind}, &1))

  defp row_twin(state, %{name: name}), do: find_row_action(state, name)

  @spec all_row_actions(State.t()) :: [map()]
  defp all_row_actions(%State{static: static}),
    do: static.row_actions ++ Enum.flat_map(static.row_action_dropdowns, & &1.items)

  @doc """
  The row action named `name` (a string from the page or an atom), dropdown items included, or
  `nil` when the table has none of that name.
  """
  @spec find_row_action(State.t(), String.t() | atom()) :: map() | nil
  def find_row_action(state, name) do
    name = to_string(name)
    matcher = &(is_map_key(&1, :name) and to_string(&1.name) == name)

    Enum.find(state.static.row_actions, matcher) ||
      Enum.find_value(state.static.row_action_dropdowns, &Enum.find(&1.items, matcher))
  end

  @doc false
  @spec find_row_action_by_event(State.t(), String.t()) :: map() | nil
  def find_row_action_by_event(state, event_name),
    do: state |> row_action_entities() |> Enum.find(&stands_for?(&1, event_name))

  defp stands_for?(%{event: nil, name: name}, event), do: to_string(name) == event
  defp stands_for?(%{event: own_event}, event), do: to_string(own_event) == event

  @doc """
  The label of the row action a failed row event ran, for its error flash, or `nil` when the action
  declares none.

  `params` are the event's params. The action is the row action of `type` named by `"action"`, else
  the one `"event"` names, else the first row action of `type`, dropdown items included.
  """
  @spec row_action_label(State.t(), map(), atom()) :: String.t() | nil
  def row_action_label(state, params, type) do
    entities = row_action_entities(state)
    event = params["event"]

    entity =
      clicked_row_action(entities, params["action"], type) ||
        (is_binary(event) && find_row_action_by_event(state, event)) ||
        Enum.find(entities, &(Map.get(&1, :type) == type))

    MishkaGervaz.Helpers.resolve_ui_label(entity)
  end

  defp clicked_row_action(entities, name, type) when is_binary(name) do
    Enum.find(entities, &(Map.get(&1, :type) == type and to_string(&1.name) == name))
  end

  defp clicked_row_action(_entities, _name, _type), do: nil

  # A table runs a delete, a restore or a permanent delete only when it has a row action of that type
  # that runs for this reader, among its row actions or a dropdown's items: the event sent to any
  # other table is answered with nothing.
  defp shows_row_action?(state, type) do
    state
    |> row_action_entities()
    |> Enum.any?(&(Map.get(&1, :type) == type and StateHelpers.action_runs?(&1, state)))
  end

  @event_types %{
    "delete" => :destroy,
    "destroy" => :destroy,
    "unarchive" => :unarchive,
    "permanent_destroy" => :permanent_destroy
  }

  defp refuses_bulk_action?(_state, nil), do: false
  defp refuses_bulk_action?(state, action), do: not StateHelpers.action_runs?(action, state)

  defp refuses_event?(state, event) do
    case Enum.filter(row_action_entities(state), &sends_event?(&1, event)) do
      [] -> false
      actions -> not Enum.any?(actions, &StateHelpers.action_runs?(&1, state))
    end
  end

  defp sends_event?(action, event) do
    event in [to_string(action.name), to_string(action[:event])] or
      (is_map_key(@event_types, event) and action[:type] == @event_types[event])
  end

  defp runnable_by_event(state, event) do
    state
    |> row_action_entities()
    |> Enum.find(&(stands_for?(&1, event) and StateHelpers.action_runs?(&1, state)))
  end

  # The ids of the forms drawn in the unfolded row, read from the content the page sent for it.
  defp forms_in_row(%{expanded_id: id, expanded_data: %AsyncResult{ok?: true, result: content}})
       when not is_nil(id),
       do: forms_in(content)

  defp forms_in_row(_folded), do: []

  defp forms_in(%Rendered{dynamic: dynamic}),
    do: false |> dynamic.() |> Enum.flat_map(&forms_in/1)

  defp forms_in(%Comprehension{entries: entries}) do
    Enum.flat_map(entries, fn {_key, _vars, render} ->
      %{} |> render.(false) |> Enum.flat_map(&forms_in/1)
    end)
  end

  defp forms_in(%Component{component: FormLive, id: id}), do: [id]
  defp forms_in(_content), do: []

  defp refuses_expand?(state) do
    case Enum.filter(row_action_entities(state), &(&1[:type] == :accordion)) do
      [] -> false
      accordions -> Enum.all?(accordions, &StateHelpers.action_restricted?(&1, state))
    end
  end

  defp collapse_row(id, state, socket) do
    record = get_record(state, id, state.archive_status)
    state = State.update(state, expanded_id: nil, expanded_data: nil)

    socket =
      socket
      |> Phoenix.LiveView.push_event("remove_expanded", %{
        id: "#{state.static.id}-expanded-tbody"
      })
      |> Phoenix.Component.assign(:table_state, state)

    socket = safe_stream_reinsert(socket, state, record)

    {:noreply, socket}
  end

  defp open_row(id, state, socket) do
    old_expanded_id = state.expanded_id

    state =
      State.update(state,
        expanded_id: id,
        expanded_data: Phoenix.LiveView.AsyncResult.loading()
      )

    socket = Phoenix.Component.assign(socket, :table_state, state)

    socket =
      if old_expanded_id do
        get_record(state, old_expanded_id, state.archive_status)
        |> then(&safe_stream_reinsert(socket, state, &1))
      else
        socket
      end

    socket =
      safe_stream_reinsert(socket, state, get_record(state, id, state.archive_status))

    case apply_hook_result(state, :on_expand, [id, socket], socket) do
      {:halt, socket} ->
        {:noreply, socket}

      socket ->
        send(self(), {:expand_row, id})
        {:noreply, socket}
    end
  end

  defp run_row_action(event_name, payload, state, socket) do
    case run_hook(state, {:on_event, event_name}, [payload, state]) do
      {:ok, new_state} ->
        socket = Phoenix.Component.assign(socket, :table_state, new_state)
        {:noreply, socket}

      {:ok, :stream_insert, record} ->
        {:noreply, show_row(socket, state, record)}

      {:ok, :stream_delete, record} ->
        {:noreply, remove_row(socket, state, record)}

      {:ok, :stream_update, record} ->
        socket = Phoenix.LiveView.stream_insert(socket, state.static.stream_name, record)
        {:noreply, socket}

      {:error, _reason} ->
        {:noreply, socket}

      {:send, message} ->
        send(self(), message)
        {:noreply, socket}

      _ ->
        case event_name do
          "permanent_destroy" ->
            do_handle("permanent_destroy", payload, state, socket)

          "unarchive" ->
            do_handle("unarchive", payload, state, socket)

          "delete" ->
            do_handle("delete", payload, state, socket)

          _ ->
            case runnable_by_event(state, event_name) do
              %{type: :update, action: action} when not is_nil(action) ->
                do_update(state, payload, action, socket)

              %{type: :destroy, action: action} when not is_nil(action) ->
                do_destroy(state, payload, action, socket)

              %{type: :edit} ->
                do_edit(state, payload, socket)

              _ ->
                forward_event(
                  state,
                  event_name,
                  payload,
                  {:row_action, event_name, payload},
                  socket
                )
            end
        end
    end
  end

  defp run_custom_event(event_name, params, state, socket) do
    payload =
      case Jason.decode(params["values"] || "{}") do
        {:ok, values} -> values
        _ -> %{}
      end

    case run_hook(state, {:on_event, event_name}, [payload, state]) do
      {:ok, new_state} ->
        socket = Phoenix.Component.assign(socket, :table_state, new_state)
        {:noreply, socket}

      {:ok, :stream_insert, record} ->
        {:noreply, show_row(socket, state, record)}

      {:ok, :stream_delete, record} ->
        {:noreply, remove_row(socket, state, record)}

      {:ok, :stream_update, record} ->
        socket = Phoenix.LiveView.stream_insert(socket, state.static.stream_name, record)
        {:noreply, socket}

      {:error, _reason} ->
        {:noreply, socket}

      {:send, message} ->
        send(self(), message)
        {:noreply, socket}

      _ ->
        forward_event(state, event_name, payload, {:row_action, event_name, payload}, socket)
    end
  end

  defp runs_on_archived?(%State{static: %{config: config}, master_user?: master?} = state, type),
    do: shows_row_action?(state, type) and not StateHelpers.archive_restricted?(config, master?)

  defp delete_row(%{"id" => id} = params, state, socket) do
    id = sanitize(state, id)
    record = get_record(state, id, state.archive_status)

    if is_nil(record) or
         halted_before_action?(state, :before_row_action, :delete, [record, state]) do
      {:noreply, socket}
    else
      case run_hook(state, :before_delete, [record, state]) do
        {:halt, {:error, _reason}} ->
          {:noreply, socket}

        {:halt, {:confirm, _message}} ->
          do_delete(state, record, socket, params)

        _ ->
          do_delete(state, record, socket, params)
      end
    end
  end

  defp unarchive_row(%{"id" => id} = params, state, socket) do
    id = sanitize(state, id)
    record = get_record(state, id, :archived)

    if halted_before_action?(state, :before_row_action, :unarchive, [record, state]) do
      {:noreply, socket}
    else
      result = unarchive_record(state, record)
      run_action_hook(state, :after_row_action, :unarchive, [result, state])

      case result do
        {:ok, updated} ->
          socket =
            apply_action_hook_socket(
              state,
              :on_row_action_success,
              :unarchive,
              [updated, state],
              socket
            )

          {:noreply,
           socket
           |> Phoenix.LiveView.stream_delete(state.static.stream_name, record)
           |> leave_list(record, :unarchive)}

        {:error, reason} ->
          error =
            Errors.Action.Failed.exception(
              resource: state.static.resource,
              action: :unarchive,
              label: row_action_label(state, params, :unarchive),
              reason: reason,
              record_id: id
            )

          socket = report_row_error(state, :unarchive, reason, error, socket)
          {:noreply, socket}
      end
    end
  end

  defp permanent_destroy_row(%{"id" => id} = params, state, socket) do
    id = sanitize(state, id)
    record = get_record(state, id, :archived)

    if halted_before_action?(state, :before_row_action, :permanent_destroy, [record, state]) do
      {:noreply, socket}
    else
      result = permanent_destroy_record(state, record)
      run_action_hook(state, :after_row_action, :permanent_destroy, [result, state])

      case result do
        {:ok, destroyed} ->
          socket =
            apply_action_hook_socket(
              state,
              :on_row_action_success,
              :permanent_destroy,
              [destroyed, state],
              socket
            )

          {:noreply,
           socket
           |> Phoenix.LiveView.stream_delete(state.static.stream_name, record)
           |> leave_list(record, :permanent_destroy)}

        {:error, reason} ->
          error =
            Errors.Action.Failed.exception(
              resource: state.static.resource,
              action: :permanent_destroy,
              label: row_action_label(state, params, :permanent_destroy),
              reason: reason,
              record_id: id
            )

          socket = report_row_error(state, :permanent_destroy, reason, error, socket)
          {:noreply, socket}
      end
    end
  end

  defp row_action_entities(%{static: static}) do
    items =
      Enum.flat_map(static.row_action_dropdowns || [], fn dropdown ->
        Enum.filter(dropdown.items, &is_map_key(&1, :name))
      end)

    (static.row_actions || []) ++ items
  end

  @doc false
  @spec do_update(State.t(), map(), atom(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def do_update(
        state,
        %{"id" => _id, "_action_name" => action_name} = params,
        action_spec,
        socket
      ) do
    do_update_with_name(state, params, action_spec, socket, action_name)
  end

  def do_update(state, %{"id" => _id} = params, action_spec, socket) do
    action_name = update_action_name(action_spec)
    do_update_with_name(state, params, action_spec, socket, action_name)
  end

  @doc false
  def do_update_with_name(state, %{"id" => id} = params, action_spec, socket, action_name) do
    id = sanitize(state, id)
    record = get_record(state, id, state.archive_status)

    if halted_before_action?(state, :before_row_action, action_name, [record, state]) do
      {:noreply, socket}
    else
      result = update_record(state, record, action_spec)
      run_action_hook(state, :after_row_action, action_name, [result, state])

      case result do
        {:ok, updated} ->
          socket =
            apply_action_hook_socket(
              state,
              :on_row_action_success,
              action_name,
              [updated, state],
              socket
            )

          socket = Phoenix.LiveView.stream_insert(socket, state.static.stream_name, updated)
          {:noreply, socket}

        {:error, reason} ->
          error =
            Errors.Action.Failed.exception(
              resource: state.static.resource,
              action: :update,
              label: row_action_label(state, params, :update),
              reason: reason,
              record_id: id
            )

          socket = report_row_error(state, action_name, reason, error, socket)
          {:noreply, socket}
      end
    end
  end

  @doc false
  @spec update_action_name(atom() | {atom(), atom()}) :: atom()
  def update_action_name({_master, tenant}), do: tenant
  def update_action_name(action) when is_atom(action), do: action

  @doc false
  @spec do_destroy(State.t(), map(), atom(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def do_destroy(state, %{"id" => id} = params, action_spec, socket) do
    id = sanitize(state, id)
    record = get_record(state, id, state.archive_status)
    action_name = update_action_name(action_spec)

    if halted_before_action?(state, :before_row_action, action_name, [record, state]) do
      {:noreply, socket}
    else
      result = destroy_record(state, record, action_spec)
      run_action_hook(state, :after_row_action, action_name, [result, state])

      case result do
        {:ok, deleted} ->
          run_hook(state, :after_delete, [deleted, state])

          socket =
            apply_action_hook_socket(
              state,
              :on_row_action_success,
              action_name,
              [deleted, state],
              socket
            )

          {:noreply,
           socket
           |> Phoenix.LiveView.stream_delete(state.static.stream_name, deleted)
           |> hide_row(state, record.id)
           |> leave_list(record, action_name)}

        {:error, reason} ->
          error =
            Errors.Action.Failed.exception(
              resource: state.static.resource,
              action: :destroy,
              label: row_action_label(state, params, :destroy),
              reason: reason,
              record_id: id
            )

          socket = report_row_error(state, action_name, reason, error, socket)
          {:noreply, socket}
      end
    end
  end

  @doc false
  @spec safe_stream_reinsert(Phoenix.LiveView.Socket.t(), State.t(), map() | nil) ::
          Phoenix.LiveView.Socket.t()
  def safe_stream_reinsert(socket, _state, nil), do: socket

  def safe_stream_reinsert(socket, state, record) do
    if Map.has_key?(socket.assigns, :streams) do
      Phoenix.LiveView.stream_insert(socket, state.static.stream_name, record)
    else
      socket
    end
  end

  @doc """
  Draws `record` at the top of the list with the arrival highlight, or again in its place when the
  view shows it already, and counts it among the rows the view shows (`shown_ids`).
  """
  @spec show_row(Phoenix.LiveView.Socket.t(), State.t(), map()) :: Phoenix.LiveView.Socket.t()
  def show_row(socket, state, record) do
    table_state = socket.assigns.table_state
    shown = MapSet.put(table_state.shown_ids || MapSet.new(), record.id)

    socket
    |> Phoenix.LiveView.stream_insert(state.static.stream_name, Shared.arrived(record), at: 0)
    |> Phoenix.Component.assign(:table_state, %{table_state | shown_ids: shown})
  end

  # Draws the rows `ids` the view shows again as they are picked now, read in one read as the table's
  # read returns them now. A row it no longer finds, such as one a bulk action moved out of the
  # table's filters, leaves the list instead of coming back from an older copy.
  @spec redraw_picks(Phoenix.LiveView.Socket.t(), State.t(), [term()]) ::
          Phoenix.LiveView.Socket.t()
  defp redraw_picks(socket, _state, []), do: socket

  defp redraw_picks(socket, state, ids) do
    case DataLoader.rows_in_view(state, ids) do
      {:ok, rows} ->
        found = MapSet.new(rows, & &1.id)
        gone = Enum.reject(ids, &MapSet.member?(found, &1))

        rows
        |> MishkaGervaz.Helpers.inject_preload_aliases(state.preload_aliases)
        |> Enum.reduce(socket, &safe_stream_reinsert(&2, state, &1))
        |> remove_gone(state, gone)

      :error ->
        Enum.reduce(ids, socket, fn id, acc ->
          safe_stream_reinsert(acc, state, get_record(state, id, state.archive_status))
        end)
    end
  end

  @spec remove_gone(Phoenix.LiveView.Socket.t(), State.t(), [term()]) ::
          Phoenix.LiveView.Socket.t()
  defp remove_gone(socket, _state, []), do: socket

  defp remove_gone(socket, state, ids) do
    ids
    |> Enum.reduce(socket, &remove_row(&2, state, struct(state.static.resource, id: &1)))
    |> DataLoader.refresh_total()
  end

  @spec remove_row(Phoenix.LiveView.Socket.t(), State.t(), map()) :: Phoenix.LiveView.Socket.t()
  defp remove_row(socket, state, record) do
    socket
    |> Phoenix.LiveView.stream_delete(state.static.stream_name, record)
    |> Phoenix.Component.assign(
      :table_state,
      drop_shown_row(socket.assigns.table_state, record.id, :self)
    )
  end

  @spec leave_list(Phoenix.LiveView.Socket.t(), map(), atom()) :: Phoenix.LiveView.Socket.t()
  defp leave_list(socket, record, action_name) do
    state =
      socket.assigns.table_state
      |> drop_from_total()
      |> drop_shown_row(record.id, :self)

    socket
    |> Phoenix.Component.assign(:table_state, state)
    |> MishkaGervaz.Table.Web.AutoState.after_row_action(state, action_name)
    |> DataLoader.fill_page()
  end

  @doc """
  Takes the row `id` out of what the view shows, so the next Load more reads after the rows still
  shown.

  A table with `keep_loaded_records true` drops it from `loaded_records`. Any other table moves
  `next_offset` back by one, the offset Load more reads from when its read action has no keyset
  pagination; a Load more by keyset reads after the last row's keyset and does not use it. A row
  the view removes itself (`:self`) is held by its id in `removed_ids` until its own realtime
  removal (`:realtime`) arrives, which then moves nothing, so the row is counted once whether
  realtime is on or off. Every table takes it out of `shown_ids`, the rows its footer counts, and
  counts its place in `freed`.
  """
  @spec drop_shown_row(State.t(), term(), :self | :realtime) :: State.t()
  def drop_shown_row(state, id, by), do: state |> unshow(id) |> drop_row(id, by)

  @spec drop_row(State.t(), term(), :self | :realtime) :: State.t()
  defp drop_row(%State{static: %{keep_loaded_records: true}} = state, id, _by),
    do: %{state | loaded_records: Enum.reject(state.loaded_records, &(&1.id == id))}

  defp drop_row(%State{} = state, id, :self),
    do: %{
      state
      | next_offset: max(state.next_offset - 1, 0),
        removed_ids: MapSet.put(state.removed_ids, id)
    }

  defp drop_row(%State{removed_ids: removed} = state, id, :realtime) do
    if MapSet.member?(removed, id),
      do: %{state | removed_ids: MapSet.delete(removed, id)},
      else: %{state | next_offset: max(state.next_offset - 1, 0)}
  end

  @doc false
  @spec unshow(State.t(), term()) :: State.t()
  def unshow(%State{shown_ids: %MapSet{} = shown} = state, id) do
    case MapSet.member?(shown, id) do
      true -> %{state | shown_ids: MapSet.delete(shown, id), freed: state.freed + 1}
      false -> state
    end
  end

  def unshow(state, _id), do: state

  @doc false
  @spec drop_from_total(State.t(), non_neg_integer()) :: State.t()
  def drop_from_total(state, count \\ 1)

  def drop_from_total(%{total_count: total} = state, count)
      when is_integer(total) and total > 0 do
    total = max(total - count, 0)
    page_size = state.current_page_size || state.static.page_size

    %{state | total_count: total}
    |> maybe_put_total_pages(total, page_size)
    |> State.settle_select_all()
  end

  def drop_from_total(state, _count), do: state

  defp maybe_put_total_pages(%{total_pages: _pages} = state, total, page_size)
       when is_integer(page_size) and page_size > 0,
       do: %{state | total_pages: max(1, ceil(total / page_size))}

  defp maybe_put_total_pages(state, _total, _page_size), do: state

  @doc """
  Deletes one record, runs the `:delete` action hooks and the `after_delete` hook, then drops
  the row from the stream and the header count.

  `params` are the `"delete"` event's params; their `"action"` names the row action a failed
  delete's flash is labelled with (see `row_action_label/3`).

  Public so a `RecordHandler` override can defer the destroy itself to the default behaviour
  rather than re-implementing the surrounding bookkeeping.
  """
  @spec do_delete(State.t(), map(), Phoenix.LiveView.Socket.t(), map()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def do_delete(state, record, socket, params \\ %{}) do
    result = delete_record(state, record)
    run_action_hook(state, :after_row_action, :delete, [result, state])

    case result do
      {:ok, deleted} ->
        run_hook(state, :after_delete, [deleted, state])

        socket =
          apply_action_hook_socket(
            state,
            :on_row_action_success,
            :delete,
            [deleted, state],
            socket
          )

        {:noreply,
         socket
         |> Phoenix.LiveView.stream_delete(state.static.stream_name, deleted)
         |> hide_row(state, record.id)
         |> leave_list(record, :delete)}

      {:error, reason} ->
        error =
          Errors.Action.Failed.exception(
            resource: state.static.resource,
            action: :destroy,
            label: row_action_label(state, params, :destroy),
            reason: reason,
            record_id: record.id
          )

        socket = report_row_error(state, :delete, reason, error, socket)
        {:noreply, socket}
    end
  end

  @doc false
  @spec hide_row(Phoenix.LiveView.Socket.t(), State.t(), String.t()) ::
          Phoenix.LiveView.Socket.t()
  def hide_row(socket, state, id) do
    dom_id = "#{state.static.stream_name}-#{id}"
    Phoenix.LiveView.push_event(socket, "hide_row", %{id: dom_id})
  end

  defmacro __using__(_opts) do
    quote do
      @behaviour MishkaGervaz.Table.Web.Events

      @impl true
      def handle(event, params, socket) do
        state = socket.assigns.table_state
        MishkaGervaz.Table.Web.Events.do_handle(event, params, state, socket)
      end

      defoverridable handle: 3
    end
  end

  @doc """
  Main event handler dispatcher.

  Called from LiveComponent's handle_event callback.
  """
  @spec handle(String.t(), map(), socket()) :: {:noreply, socket()}
  def handle(event, params, socket) do
    MishkaGervaz.Table.Web.Events.Default.handle(event, params, socket)
  end
end

defmodule MishkaGervaz.Table.Web.Events.Default do
  @moduledoc false
  @dialyzer :no_match
  use MishkaGervaz.Table.Web.Events
end
