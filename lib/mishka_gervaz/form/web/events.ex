defmodule MishkaGervaz.Form.Web.Events do
  @moduledoc """
  Handles all form events for MishkaGervaz.

  This module centralizes event handling for:
  - Validation (phx-change)
  - Submission (phx-submit)
  - Wizard step navigation
  - Upload events
  - Relation field search/select
  - Cancel — runs the `on_cancel` hook and returns to an empty create form; without the hook an
    edit puts back the record's saved values on the step it is on, and a create starts over empty
  - Reset — starts the form over as an empty create form, see `MishkaGervaz.Form.Web.Live.reset/2`
  - Discard — puts the form back to its starting values, see `MishkaGervaz.Form.Web.Live.discard/1`
  - Nested/array field management

  ## Sub-builders

  Events functionality is split into specialized sub-builders:

  - `SanitizationHandler` - Input sanitization
  - `ValidationHandler` - Form validation
  - `SubmitHandler` - Form submission
  - `StepHandler` - Wizard step navigation
  - `UploadHandler` - File upload events
  - `RelationHandler` - Relation field search/select
  - `HookRunner` - Hook execution

  ## Customization

  You can override individual sub-builders via DSL:

      mishka_gervaz do
        form do
          events do
            sanitization MyApp.CustomSanitizationHandler
            validation MyApp.CustomValidationHandler
            submit MyApp.CustomSubmitHandler
            step MyApp.CustomStepHandler
            upload MyApp.CustomUploadHandler
            hooks MyApp.CustomHookRunner
          end
        end
      end

  Or override the entire Events module:

      mishka_gervaz do
        form do
          events MyApp.CustomFormEvents
        end
      end

  See `MishkaGervaz.Form.Web.Events.Helpers` (shared helpers exposed to
  sub-handlers and user overrides), `MishkaGervaz.Form.Web.State`,
  `MishkaGervaz.Form.Web.DataLoader`,
  `MishkaGervaz.Form.Web.Live`, and the sub-handlers
  `SanitizationHandler`, `ValidationHandler`, `SubmitHandler`,
  `StepHandler`, `UploadHandler`, `RelationHandler`, `HookRunner`.
  """

  use MishkaGervaz.Messages

  alias MishkaGervaz.Form.Web.{State, DataLoader}
  alias MishkaGervaz.Question

  alias MishkaGervaz.Form.Web.Events.{
    SanitizationHandler,
    ValidationHandler,
    SubmitHandler,
    StepHandler,
    UploadHandler,
    RelationHandler,
    KeyPickerHandler,
    HookRunner
  }

  alias MishkaGervaz.Clock
  alias MishkaGervaz.Form.Types.Field.Relation, as: RelationType
  alias MishkaGervaz.Form.Types.Field.Select
  alias MishkaGervaz.Form.Types.Field.DateTime, as: DateTimeField
  alias MishkaGervaz.Form.Web.UploadHelpers
  alias MishkaGervaz.Resource.Info.Form, as: Info

  @max_empty_files 20

  @type socket :: Phoenix.LiveView.Socket.t()
  @type state :: State.t()

  @callback handle(event :: String.t(), params :: map(), socket :: socket()) ::
              {:noreply, socket()}

  @doc false
  @spec sanitization_handler(State.t()) :: module()
  def sanitization_handler(state) do
    get_events_config(state, :sanitization) || SanitizationHandler.Default
  end

  @doc false
  @spec validation_handler(State.t()) :: module()
  def validation_handler(state) do
    get_events_config(state, :validation) || ValidationHandler.Default
  end

  @doc false
  @spec submit_handler(State.t()) :: module()
  def submit_handler(state) do
    get_events_config(state, :submit) || SubmitHandler.Default
  end

  @doc false
  @spec step_handler(State.t()) :: module()
  def step_handler(state) do
    get_events_config(state, :step) || StepHandler.Default
  end

  @doc false
  @spec upload_handler(State.t()) :: module()
  def upload_handler(state) do
    get_events_config(state, :upload) || UploadHandler.Default
  end

  @doc false
  @spec relation_handler(State.t()) :: module()
  def relation_handler(state) do
    get_events_config(state, :relation) || RelationHandler.Default
  end

  @doc false
  @spec hook_runner(State.t()) :: module()
  def hook_runner(state) do
    get_events_config(state, :hooks) || HookRunner.Default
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
  @spec sanitize_params(map(), list(), State.t()) :: map()
  def sanitize_params(params, fields, state) do
    case params do
      %{"form" => form_params} = p when is_map(form_params) ->
        sanitized =
          MishkaGervaz.Form.Web.Events.Helpers.sanitize_typed_params(
            fields,
            MishkaGervaz.Form.Web.Events.Helpers.read_clock(form_params)
          )

        Map.put(p, "form", sanitized)

      _ ->
        sanitization_handler(state).sanitize_params(params)
    end
  end

  @doc false
  @spec run_hook(State.t(), atom(), list()) :: any()
  def run_hook(state, hook_name, args) do
    hook_runner(state).run_hook(state.static.hooks, hook_name, args)
  end

  @doc false
  @spec do_handle(String.t(), map(), State.t(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def do_handle("validate", %{"_target" => ["_search_" <> name]} = params, state, socket)
      when is_binary(name) do
    case KeyPickerHandler.place(name, state) do
      nil -> validate(params, state, socket)
      place -> KeyPickerHandler.handle("search", params, place, state, socket)
    end
  end

  def do_handle("validate", params, state, socket), do: validate(params, state, socket)

  def do_handle("save", params, state, socket) do
    cond do
      before_last_step?(state) ->
        {:noreply, next_step(params, state, socket)}

      question = submit_question(state) ->
        question = Question.pending(question, "save", params)
        {:noreply, Phoenix.Component.assign(socket, :question, question)}

      true ->
        {:noreply, save(params, state, socket)}
    end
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
      {:noreply, save(question.params, state, socket)}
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

  def do_handle("cancel", _params, state, socket) do
    if submit_button_allowed?(state.static.submit[:cancel], state),
      do: {:noreply, cancel(state, socket)},
      else: {:noreply, socket}
  end

  def do_handle("reset", _params, _state, socket),
    do: {:noreply, MishkaGervaz.Form.Web.Live.start_over(socket, nil)}

  def do_handle("discard", _params, state, socket) do
    if submit_button_allowed?(state.static.submit[:discard], state),
      do: {:noreply, MishkaGervaz.Form.Web.Live.discard(socket)},
      else: {:noreply, socket}
  end

  def do_handle(
        "next_step",
        _params,
        %{static: %{layout_mode: :tabs, layout_navigation: :free}} = state,
        socket
      ) do
    case StepHandler.find_next_step(state.static.steps, state.current_step) do
      nil -> {:noreply, socket}
      next -> {:noreply, step_handler(state).goto_step(state, next, socket)}
    end
  end

  def do_handle("next_step", _params, state, socket),
    do: {:noreply, next_step(%{}, state, socket)}

  def do_handle("prev_step", _params, state, socket) do
    socket = step_handler(state).go_back(state, socket)
    {:noreply, socket}
  end

  def do_handle("goto_step", %{"step" => step_name}, state, socket) do
    if MishkaGervaz.Helpers.known_name?(step_name, state, :steps) do
      step_atom = String.to_existing_atom(step_name)
      socket = step_handler(state).goto_step(state, step_atom, socket)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def do_handle("combobox_select", %{"field" => field_name, "value" => value}, state, socket) do
    if settable_field?(field_name, state) do
      {:noreply, put_value(state, socket, String.to_existing_atom(field_name), value)}
    else
      {:noreply, socket}
    end
  end

  def do_handle("picker_open", %{"field" => name}, state, socket) do
    case picker_field(name, state) do
      %{name: field} = config ->
        pickers = state.pickers || %{}

        pickers =
          case pickers do
            %{^field => _month} -> Map.delete(pickers, field)
            _closed -> Map.put(pickers, field, first_of_month(shown_day(state, config)))
          end

        {:noreply,
         Phoenix.Component.assign(socket, :form_state, State.update(state, pickers: pickers))}

      nil ->
        {:noreply, socket}
    end
  end

  def do_handle("picker_close", %{"field" => name}, state, socket) do
    case picker_field(name, state) do
      %{name: field} ->
        pickers = Map.delete(state.pickers || %{}, field)

        {:noreply,
         Phoenix.Component.assign(socket, :form_state, State.update(state, pickers: pickers))}

      nil ->
        {:noreply, socket}
    end
  end

  def do_handle("picker_month", %{"field" => name, "step" => step}, state, socket)
      when step in ["-12", "-1", "1", "12"] do
    with %{name: field} <- picker_field(name, state),
         %Date{} = month <- Map.get(state.pickers || %{}, field) do
      month = Date.shift(month, month: String.to_integer(step))
      pickers = Map.put(state.pickers, field, month)

      {:noreply,
       Phoenix.Component.assign(socket, :form_state, State.update(state, pickers: pickers))}
    else
      _closed -> {:noreply, socket}
    end
  end

  def do_handle("picker_day", %{"field" => name, "date" => day}, state, socket) do
    with %{name: field, type: type} = config <- picker_field(name, state),
         {:ok, date} <- Date.from_iso8601(to_string(day)) do
      {_day, time} = DateTimeField.shown_parts(current_value(state, field), type)

      state =
        if type == :date,
          do: State.update(state, pickers: Map.delete(state.pickers || %{}, field)),
          else: state

      {:noreply, put_value(state, socket, field, DateTimeField.clamp(config, date, time))}
    else
      _not_a_day -> {:noreply, socket}
    end
  end

  def do_handle("picker_time", %{"_gvz_picker" => picked}, state, socket) when is_map(picked) do
    with [{name, %{} = parts}] <- Map.to_list(picked),
         %{name: field, type: :datetime} = config <- picker_field(name, state) do
      {day, {hour, minute}} = DateTimeField.shown_parts(current_value(state, field), :datetime)
      hour = clock(parts["hour"], 23, hour)
      minute = clock(parts["minute"], 59, minute)
      day = day || Map.get(state.pickers || %{}, field) || today(config)

      {:noreply,
       put_value(state, socket, field, DateTimeField.clamp(config, day, {hour, minute}))}
    else
      _not_a_time -> {:noreply, socket}
    end
  end

  def do_handle("picker_clear", %{"field" => name}, state, socket) do
    case picker_field(name, state) do
      %{name: field} ->
        state = State.update(state, pickers: Map.delete(state.pickers || %{}, field))
        {:noreply, put_value(state, socket, field, "")}

      nil ->
        {:noreply, socket}
    end
  end

  def do_handle("relation_" <> action, params, state, socket) do
    filter = params["filter"] || params["field"]

    cond do
      place = KeyPickerHandler.place(filter, state) ->
        KeyPickerHandler.handle(action, params, place, state, socket)

      action in ["select", "toggle", "clear"] and not settable_field?(filter, state) ->
        {:noreply, socket}

      true ->
        relation_handler(state).handle(action, params, state, socket)
    end
  end

  def do_handle("upload_complete", %{"key" => upload_key}, state, socket) do
    if MishkaGervaz.Helpers.known_name?(upload_key, state, :uploads) do
      key_atom = String.to_existing_atom(upload_key)
      socket = upload_handler(state).handle_upload(state, key_atom, socket)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def do_handle("cancel_upload", %{"key" => upload_key, "ref" => ref}, state, socket) do
    if MishkaGervaz.Helpers.known_name?(upload_key, state, :uploads) do
      key_atom = String.to_existing_atom(upload_key)
      socket = upload_handler(state).cancel_upload(state, key_atom, ref, socket)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def do_handle("upload_empty", %{"upload" => upload_name, "names" => names}, state, socket)
      when is_list(names) do
    if MishkaGervaz.Helpers.known_name?(upload_name, state, :uploads) do
      named =
        names
        |> Enum.filter(&is_binary/1)
        |> Enum.take(@max_empty_files)
        |> Enum.map(&UploadHelpers.safe_client_name/1)

      empty_files = Map.put(state.empty_files, String.to_existing_atom(upload_name), named)

      new_socket =
        Phoenix.Component.assign(
          socket,
          :form_state,
          State.update(state, empty_files: empty_files)
        )

      {:noreply, new_socket}
    else
      {:noreply, socket}
    end
  end

  def do_handle(
        "delete_existing_file",
        %{"upload" => upload_name, "file-id" => file_id},
        state,
        socket
      ) do
    if MishkaGervaz.Helpers.known_name?(upload_name, state, :uploads) do
      name_atom = String.to_existing_atom(upload_name)

      existing = Map.get(state.existing_files, name_atom, [])

      updated =
        Enum.reject(existing, fn f ->
          to_string(f[:id] || f[:filename] || f[:name]) == file_id
        end)

      existing_files = Map.put(state.existing_files, name_atom, updated)
      state = State.update(state, existing_files: existing_files, dirty?: true)
      socket = Phoenix.Component.assign(socket, :form_state, state)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def do_handle("add_nested", %{"field" => field_name}, state, socket) do
    if MishkaGervaz.Helpers.known_name?(field_name, state) do
      case state.form do
        nil ->
          {:noreply, socket}

        form ->
          field_def = Enum.find(state.static.fields, &(to_string(&1.name) == field_name))
          json_subs = if field_def, do: json_sub_field_names(field_def), else: MapSet.new()

          current_params = AshPhoenix.Form.params(form.source)
          current_entries = get_constrained_map_entries(current_params, field_name, form)
          next_idx = to_string(length(current_entries))
          new_entry = %{}

          updated_map =
            current_entries
            |> Enum.with_index()
            |> Map.new(fn {entry, i} ->
              {to_string(i), decode_constrained_entry(entry, json_subs)}
            end)
            |> Map.put(next_idx, new_entry)

          {new_params, hook_errors} =
            rows_changed(state, field_name, Map.put(current_params, field_name, updated_map))

          validated =
            form.source
            |> AshPhoenix.Form.validate(new_params)
            |> Phoenix.Component.to_form()

          errors = row_errors(hook_errors, form, validated, state)

          state = State.update(state, form: validated, errors: errors, dirty?: true)
          {:noreply, Phoenix.Component.assign(socket, :form_state, state)}
      end
    else
      {:noreply, socket}
    end
  end

  def do_handle("remove_nested", %{"field" => field_name, "index" => index}, state, socket) do
    if MishkaGervaz.Helpers.known_name?(field_name, state) do
      case state.form do
        nil ->
          {:noreply, socket}

        form ->
          field_def = Enum.find(state.static.fields, &(to_string(&1.name) == field_name))
          json_subs = if field_def, do: json_sub_field_names(field_def), else: MapSet.new()

          idx = String.to_integer(index)
          current_params = AshPhoenix.Form.params(form.source)
          current_entries = get_constrained_map_entries(current_params, field_name, form)
          new_entries = List.delete_at(current_entries, idx)

          reindexed =
            new_entries
            |> Enum.with_index()
            |> Map.new(fn {entry, i} ->
              {to_string(i), decode_constrained_entry(entry, json_subs)}
            end)

          {new_params, hook_errors} =
            rows_changed(state, field_name, Map.put(current_params, field_name, reindexed))

          validated =
            form.source
            |> AshPhoenix.Form.validate(new_params)
            |> Phoenix.Component.to_form()

          errors = row_errors(hook_errors, form, validated, state)

          state = State.update(state, form: validated, errors: errors, dirty?: true)
          {:noreply, Phoenix.Component.assign(socket, :form_state, state)}
      end
    else
      {:noreply, socket}
    end
  end

  # A row of a `movable` field one place up or down. A row that is not there, or one already at
  # that end, changes nothing.
  def do_handle("move_nested", %{"field" => name, "index" => index, "to" => to}, state, socket) do
    with %Phoenix.HTML.Form{} = form <- state.form,
         %{movable: true} = field <- Enum.find(state.static.fields, &(to_string(&1.name) == name)),
         {:ok, at} <- whole_number(index),
         {:ok, moved, errors} <- move_row(form, field, at, to, state) do
      state = State.update(state, form: moved, errors: errors, dirty?: true)
      {:noreply, Phoenix.Component.assign(socket, :form_state, state)}
    else
      _nothing_to_move -> {:noreply, socket}
    end
  end

  def do_handle("add_list_item", %{"field" => field_name}, state, socket) do
    with true <- MishkaGervaz.Helpers.known_name?(field_name, state),
         %Phoenix.HTML.Form{} = form <- state.form do
      field_atom = String.to_existing_atom(field_name)
      items = get_list_items(form, field_atom, state.field_values)
      new_state = add_list_row(state, field_atom, items)
      {:noreply, Phoenix.Component.assign(socket, :form_state, new_state)}
    else
      _no_list -> {:noreply, socket}
    end
  end

  # One row of a `:string_list` set to `value` (a picture picked from a library beside the row):
  # the row at `index`, or a new last row when `index` is the row count.
  def do_handle(
        "set_list_item",
        %{"field" => field_name, "index" => index, "value" => value},
        state,
        socket
      )
      when is_binary(value) do
    with true <- MishkaGervaz.Helpers.known_name?(field_name, state),
         %Phoenix.HTML.Form{} = form <- state.form,
         {index, ""} <- Integer.parse(to_string(index)) do
      field_atom = String.to_existing_atom(field_name)
      items = get_list_items(form, field_atom, state.field_values)

      new_items =
        if index >= length(items),
          do: items ++ [value],
          else: List.replace_at(items, index, value)

      {:noreply,
       Phoenix.Component.assign(socket, :form_state, list_rows(state, field_name, new_items))}
    else
      _no_list -> {:noreply, socket}
    end
  end

  def do_handle(
        "remove_list_item",
        %{"field" => field_name, "index" => index_str},
        state,
        socket
      ) do
    if MishkaGervaz.Helpers.known_name?(field_name, state) do
      index = String.to_integer(index_str)

      case state.form do
        nil ->
          {:noreply, socket}

        form ->
          field_atom = String.to_existing_atom(field_name)

          current_items = get_list_items(form, field_atom, state.field_values)
          new_items = List.delete_at(current_items, index)

          valid_items = Enum.reject(new_items, &(is_nil(&1) or &1 == ""))
          current_params = AshPhoenix.Form.params(form.source)
          new_params = Map.put(current_params, field_name, valid_items)

          validated =
            form.source
            |> AshPhoenix.Form.validate(new_params)
            |> Phoenix.Component.to_form()

          field_values = Map.put(state.field_values, field_atom, new_items)

          state =
            validation_handler(state).build_errors(validated)
            |> then(
              &State.update(state,
                form: validated,
                errors: &1,
                field_values: field_values,
                dirty?: true
              )
            )

          socket = Phoenix.Component.assign(socket, :form_state, state)
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  def do_handle("field_change", %{"field" => field_name, "value" => value}, state, socket) do
    if settable_field?(field_name, state) do
      field_atom = String.to_existing_atom(field_name)

      case run_hook(state, :on_change, [field_atom, value, state]) do
        {:halt, updated_state} ->
          {:noreply, Phoenix.Component.assign(socket, :form_state, updated_state)}

        _ ->
          state =
            Map.put(state.field_values, field_atom, value)
            |> then(&State.update(state, field_values: &1, dirty?: true))

          socket =
            socket
            |> Phoenix.Component.assign(:form_state, state)
            |> RelationHandler.reload_dependent_fields(state, field_atom)

          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  def do_handle("add_nested", %{"path" => path}, state, socket) do
    case state.form do
      nil ->
        {:noreply, socket}

      form ->
        updated =
          form.source
          |> AshPhoenix.Form.add_form(path)
          |> Phoenix.Component.to_form()

        show_errors? = form.source.submitted_once? or form.source.type != :create

        errors =
          if show_errors?,
            do: validation_handler(state).build_errors(updated),
            else: %{}

        state = State.update(state, form: updated, errors: errors, dirty?: true)
        {:noreply, Phoenix.Component.assign(socket, :form_state, state)}
    end
  end

  def do_handle("remove_nested", %{"path" => path}, state, socket) do
    case state.form do
      nil ->
        {:noreply, socket}

      form ->
        updated =
          form.source
          |> AshPhoenix.Form.remove_form(path)
          |> Phoenix.Component.to_form()

        show_errors? = form.source.submitted_once? or form.source.type != :create

        errors =
          if show_errors?,
            do: validation_handler(state).build_errors(updated),
            else: %{}

        state = State.update(state, form: updated, errors: errors, dirty?: true)
        {:noreply, Phoenix.Component.assign(socket, :form_state, state)}
    end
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
      {:noreply, Phoenix.Component.assign(socket, :form_state, new_state)}
    else
      {:noreply, socket}
    end
  end

  # `add_nested` and `remove_nested` above reach the rows of a constrained-map field. A `:key_list`
  # sub-field lives one level further in, at `params[field][index][sub]`, which these two address.
  def do_handle("add_key_row", %{"field" => field, "index" => index, "sub" => sub}, state, socket) do
    update_key_rows(state, socket, field, index, sub, &(&1 ++ [%{}]))
  end

  def do_handle(
        "remove_key_row",
        %{"field" => field, "index" => index, "sub" => sub, "row" => row},
        state,
        socket
      ) do
    case whole_number(row) do
      {:ok, at} -> update_key_rows(state, socket, field, index, sub, &List.delete_at(&1, at))
      :error -> {:noreply, socket}
    end
  end

  def do_handle(event, params, _state, socket) do
    send(self(), {:form_event, event, params})
    {:noreply, socket}
  end

  # Every part of the address arrives from the client, so every part is checked against the
  # declaration before anything is written: the field must be one this form declares, the sub-field
  # must be a `:key_list` on that field, and the row must exist. Without those checks a crafted
  # `phx-value` could put an arbitrary key into a constrained map.
  defp update_key_rows(state, socket, field_name, index, sub, change) do
    with %{} = form <- state.form,
         true <- MishkaGervaz.Helpers.known_name?(field_name, state),
         field_def when not is_nil(field_def) <-
           Enum.find(state.static.fields, &(to_string(&1.name) == field_name)),
         true <- key_list_sub?(field_def, sub),
         {:ok, row_index} <- whole_number(index),
         params <- AshPhoenix.Form.params(form.source),
         entries <- get_constrained_map_entries(params, field_name, form),
         entry when not is_nil(entry) <- Enum.at(entries, row_index) do
      rows =
        entry
        |> Map.get(sub)
        |> MishkaGervaz.Form.Types.Field.KeyList.rows()
        |> change.()
        |> Enum.with_index()
        |> Map.new(fn {row, position} -> {to_string(position), row} end)

      json_subs = json_sub_field_names(field_def)

      updated =
        entries
        |> List.replace_at(row_index, Map.put(entry, sub, rows))
        |> Enum.with_index()
        |> Map.new(fn {one, position} ->
          {to_string(position), decode_constrained_entry(one, json_subs)}
        end)

      validated =
        form.source
        |> AshPhoenix.Form.validate(Map.put(params, field_name, updated))
        |> Phoenix.Component.to_form()

      errors =
        if form.source.submitted_once? or form.source.type != :create do
          validation_handler(state).build_errors(validated)
        else
          %{}
        end

      state = State.update(state, form: validated, errors: errors, dirty?: true)
      {:noreply, Phoenix.Component.assign(socket, :form_state, state)}
    else
      _refused -> {:noreply, socket}
    end
  end

  defp put_value(state, socket, field_atom, value) do
    case run_hook(state, :on_change, [field_atom, value, state]) do
      {:halt, updated_state} ->
        Phoenix.Component.assign(socket, :form_state, updated_state)

      _ ->
        new_field_values = Map.put(state.field_values, field_atom, value)
        state = State.update(state, field_values: new_field_values, dirty?: true)
        state = RelationHandler.revalidate_form(state, field_atom, value)

        socket
        |> Phoenix.Component.assign(:form_state, state)
        |> RelationHandler.reload_dependent_fields(state, field_atom)
    end
  end

  defp picker_field(name, state) when is_binary(name) do
    with true <- settable_field?(name, state),
         %{type: type} = field when type in [:date, :datetime] <-
           Enum.find(state.static.fields, &(Atom.to_string(&1.name) == name)) do
      MishkaGervaz.Form.Web.Events.Helpers.read_bounds(field, state)
    else
      _ -> nil
    end
  end

  defp picker_field(_name, _state), do: nil

  defp current_value(%{form: nil} = state, field), do: Map.get(state.field_values, field)

  defp current_value(state, field), do: Phoenix.HTML.Form.input_value(state.form, field)

  defp shown_day(state, %{name: field, type: type} = config) do
    case DateTimeField.shown_parts(current_value(state, field), type) do
      {%Date{} = day, _time} ->
        day

      {nil, _time} ->
        {day, _time} =
          config |> DateTimeField.clamp(today(config), {0, 0}) |> DateTimeField.shown_parts(type)

        day
    end
  end

  defp today(config), do: DateTimeField.today(config) || Clock.today()

  defp first_of_month(%Date{} = day), do: Date.beginning_of_month(day)

  defp clock(text, top, fallback) do
    case Integer.parse(to_string(text)) do
      {number, ""} when number >= 0 and number <= top -> number
      _not_a_number -> fallback
    end
  end

  defp settable_field?(name, state) when is_binary(name) do
    case Enum.find(state.static.fields, &(Atom.to_string(&1.name) == name)) do
      nil -> false
      field -> not SubmitHandler.field_protected?(field, state)
    end
  end

  defp settable_field?(_name, _state), do: false

  # The question a save asks first: the `confirm` of the mode's submit button when it is a
  # question (a keyword list), about the record the form edits (`nil` on create).
  @spec submit_question(State.t()) :: Question.t() | nil
  defp submit_question(state) do
    button =
      if state.mode == :create,
        do: state.static.submit[:create],
        else: state.static.submit[:update]

    if button != nil and Question.question?(button[:confirm]) and
         submit_button_allowed?(button, state),
       do: Question.build(button[:confirm], edited_record(state))
  end

  defp edited_record(%{mode: :update, form: %{data: record}}), do: record
  defp edited_record(_state), do: nil

  defp save(params, state, socket) do
    submit_button =
      if state.mode == :create,
        do: state.static.submit[:create],
        else: state.static.submit[:update]

    if submit_button_allowed?(submit_button, state) do
      params =
        params
        |> sanitize_params(state.static.fields, state)
        |> strip_empty_list_values()
        |> decode_constrained_map_params(state.static.fields)
        |> strip_empty_constrained_entries(state.static.fields)

      case run_hook(state, :before_save, [params, state]) do
        {:halt, reason} ->
          halt_save(state, params, reason, socket)

        {:cont, modified_params} ->
          submit_with_picks(state, modified_params, socket)

        modified when is_map(modified) and not is_struct(modified) ->
          submit_with_picks(state, modified, socket)

        _ ->
          submit_with_picks(state, params, socket)
      end
    else
      socket
    end
  end

  # A save `before_save` halted: the form keeps what was typed and shows the reason above the
  # submit row, through `state.form_errors`, and counts it as a refused save.
  defp halt_save(state, params, reason, socket) do
    socket = validation_handler(state).validate(state, params, socket)
    validated = socket.assigns.form_state

    halted =
      State.update(validated,
        form_errors: halt_messages(reason),
        failed_saves: validated.failed_saves + 1
      )

    Phoenix.Component.assign(socket, :form_state, halted)
  end

  defp halt_messages(reason) when is_binary(reason) and reason != "", do: [reason]

  defp halt_messages([_ | _] = reasons) do
    case Enum.filter(reasons, &(is_binary(&1) and &1 != "")) do
      [] -> halt_messages(nil)
      messages -> messages
    end
  end

  defp halt_messages(_reason), do: [dgettext("mishka_gervaz", "The changes were not saved.")]

  # Next, pressed or the form's submit on a step before the last: what the form holds is validated,
  # then the step handler moves on or shows the step's errors. A step that says `save true` and
  # holds no error on its fields is saved instead; the save opens the next step.
  defp next_step(params, state, socket) do
    {:noreply, socket} = do_handle("validate", params, state, socket)
    validated = socket.assigns.form_state
    handler = step_handler(validated)

    if StepHandler.step_saves?(validated) and
         handler.can_advance?(validated, validated.current_step),
       do: save(params, validated, socket),
       else: handler.advance(validated, socket)
  end

  # A save on a step before the last moves a wizard on, and a tabs form whose steps open in order;
  # a tabs form with `navigation :free` saves from any tab.
  # A tab marked `:error` by a save that failed loses the mark once none of its fields shows an
  # error any more.
  defp clear_fixed_tabs(
         %{assigns: %{form_state: %{static: %{layout_mode: :tabs}} = state}} = socket
       ) do
    step_states =
      Map.new(state.step_states, fn
        {step, :error} -> {step, if(tab_errors?(state, step), do: :error, else: :pending)}
        other -> other
      end)

    Phoenix.Component.assign(socket, :form_state, State.update(state, step_states: step_states))
  end

  defp clear_fixed_tabs(socket), do: socket

  defp tab_errors?(state, step) do
    state
    |> StepHandler.step_fields(step)
    |> Enum.any?(&(Map.get(state.errors || %{}, &1, []) not in [[], nil]))
  end

  defp before_last_step?(%{static: %{layout_mode: :tabs, layout_navigation: :free}}), do: false

  defp before_last_step?(%{static: %{layout_mode: mode, steps: [_ | _] = steps}} = state)
       when mode in [:wizard, :tabs],
       do: List.last(steps).name != state.current_step

  defp before_last_step?(_state), do: false

  defp submit_with_picks(state, params, socket) do
    {state, _picked} = put_select_picks(state, params)
    socket = submit_handler(state).submit(state, params, socket)
    to_failed_step(socket, socket.assigns.form_state)
  end

  # A wizard or tabs save that failed moves to the step holding the error, see
  # `MishkaGervaz.Form.Web.Events.StepHandler.goto_errors/2`.
  defp to_failed_step(socket, %{static: %{layout_mode: mode}, errors: errors} = state)
       when mode in [:wizard, :tabs] and is_map(errors) and errors != %{},
       do: step_handler(state).goto_errors(state, socket)

  defp to_failed_step(socket, _state), do: socket

  # The form's own change: the params sanitized and validated, a select's pick put into
  # `field_values`, and the search box that sent it searched.
  defp validate(params, state, socket) do
    params =
      params
      |> sanitize_params(state.static.fields, state)
      |> strip_empty_list_values()
      |> decode_constrained_map_params(state.static.fields)

    target = Map.get(params, "_target")

    {params, forced_errors} =
      case run_hook(state, :on_validate, [params, state]) do
        {result, errors} when is_map(result) and is_map(errors) -> {result, errors}
        result when is_map(result) -> {result, nil}
        _ -> {params, nil}
      end

    state = clear_list_field_values(state)
    {state, picked} = put_select_picks(state, params)

    socket =
      validation_handler(state).validate(state, params, socket, forced_errors, target)

    new_socket =
      socket
      |> reload_dependents_of(picked)
      |> search_typed(target, params)
      |> clear_fixed_tabs()

    {:noreply, new_socket}
  end

  # A change sent from a relation picker's search box searches its list for the text in it, so
  # text that enters the box without a key press, pasted or filled in, narrows the list too.
  defp search_typed(socket, ["_search_" <> name], params) do
    state = socket.assigns.form_state

    case Enum.find(state.static.fields, &searched_relation?(&1, name)) do
      nil ->
        socket

      field ->
        search = %{
          "filter" => name,
          ("_search_" <> name) => params["_search_" <> name] || "",
          "min-chars" => to_string(Map.get(field, :min_chars) || 1)
        }

        {:noreply, socket} = relation_handler(state).handle("search", search, state, socket)
        socket
    end
  end

  defp search_typed(socket, _target, _params), do: socket

  defp searched_relation?(%{type: type, mode: mode, name: name}, typed)
       when (type == :relation and mode in [:search, :search_multi]) or
              (type == :select and mode == :search),
       do: to_string(name) == typed

  defp searched_relation?(_field, _typed), do: false

  defp reload_dependents_of(socket, names) do
    Enum.reduce(names, socket, fn name, acc ->
      RelationHandler.reload_dependent_fields(acc, acc.assigns.form_state, name)
    end)
  end

  defp key_list_sub?(field_def, sub) do
    (Map.get(field_def, :nested_fields) || [])
    |> Enum.any?(&(&1.type == :key_list and to_string(&1.name) == sub))
  end

  defp whole_number(value) do
    case value |> to_string() |> Integer.parse() do
      {number, ""} when number >= 0 -> {:ok, number}
      _not_a_number -> :error
    end
  end

  @doc false
  def get_constrained_map_entries(params, field_name, form) do
    key_exists? = Map.has_key?(params, field_name)

    from_params =
      case Map.get(params, field_name) do
        map when is_map(map) and not is_struct(map) ->
          map
          |> Enum.sort_by(fn {k, _} ->
            case Integer.parse(to_string(k)) do
              {n, _} -> n
              :error -> 0
            end
          end)
          |> Enum.map(&elem(&1, 1))

        list when is_list(list) ->
          list

        _ ->
          []
      end

    if from_params != [] do
      Enum.map(from_params, &decode_json_sub_fields/1)
    else
      if key_exists? do
        []
      else
        field_atom =
          try do
            String.to_existing_atom(field_name)
          rescue
            _ -> nil
          end

        case field_atom && Map.get(form.data || %{}, field_atom) do
          list when is_list(list) and list != [] ->
            Enum.map(list, &stringify_map_keys/1)

          _ ->
            []
        end
      end
    end
  end

  @doc false
  def stringify_map_keys(map) when is_map(map) and not is_struct(map) do
    Map.new(map, fn {k, v} -> {to_string(k), v} end)
  end

  def stringify_map_keys(other), do: other

  @doc false
  def decode_json_sub_fields(entry) when is_map(entry) do
    Map.new(entry, fn {k, v} ->
      {k, maybe_decode_json(v)}
    end)
  end

  def decode_json_sub_fields(other), do: other

  @doc false
  def maybe_decode_json(v) when is_binary(v) do
    trimmed = String.trim(v)

    if (String.starts_with?(trimmed, "{") and String.ends_with?(trimmed, "}")) or
         (String.starts_with?(trimmed, "[") and String.ends_with?(trimmed, "]")) do
      case Jason.decode(trimmed) do
        {:ok, decoded} -> decoded
        _ -> v
      end
    else
      v
    end
  end

  def maybe_decode_json(v), do: v

  # Cancel with an `on_cancel` hook runs it, tells the page and returns to an empty create form.
  # Without one, an edit throws its changes away and stays on the record and its step, and a create
  # starts over empty.
  defp cancel(state, socket) do
    cond do
      has_hook?(state, :on_cancel) ->
        state = run_hook(state, :on_cancel, [state]) || state
        send(self(), {:form_cancelled, state.static.resource})
        reset_to_create_mode(state, socket)

      state.mode == :update and not is_nil(socket.assigns[:record_id]) ->
        MishkaGervaz.Form.Web.Live.reopen(socket, socket.assigns.record_id, state.current_step)

      true ->
        reset_to_create_mode(state, socket)
    end
  end

  @doc false
  def reset_to_create_mode(state, socket) do
    socket = cancel_pending_uploads(state, socket)

    socket
    |> Phoenix.Component.assign(:record_id, nil)
    |> DataLoader.new_record(MishkaGervaz.Form.Web.Live.fresh_state(state))
  end

  @doc false
  def cancel_pending_uploads(state, socket) do
    uploads = state.static.uploads || []
    component_id = state.static.id

    Enum.reduce(uploads, socket, fn upload_config, acc ->
      ns_name = UploadHelpers.namespaced_upload_name(upload_config.name, component_id)

      case acc.assigns[:uploads][ns_name] do
        %{entries: entries} when entries != [] ->
          entries
          |> Enum.reject(& &1.cancelled?)
          |> Enum.reduce(acc, fn entry, inner_acc ->
            Phoenix.LiveView.cancel_upload(inner_acc, ns_name, entry.ref)
          end)

        _ ->
          acc
      end
    end)
  end

  @doc false
  def has_hook?(%{static: %{hooks: hooks}}, name) when is_map(hooks) do
    is_function(Map.get(hooks, name))
  end

  def has_hook?(_, _), do: false

  @doc false
  @spec submit_button_allowed?(map() | nil, State.t()) :: boolean()
  def submit_button_allowed?(nil, _state), do: false

  def submit_button_allowed?(button, state) do
    visible =
      case button[:visible] do
        f when is_function(f, 1) -> f.(state)
        val when is_boolean(val) -> val
        _ -> true
      end

    restricted =
      case button[:restricted] do
        f when is_function(f, 1) -> f.(state)
        true -> not state.master_user?
        _ -> false
      end

    disabled =
      case button[:disabled] do
        f when is_function(f, 1) -> f.(state)
        val when is_boolean(val) -> val
        _ -> false
      end

    visible and not restricted and not disabled
  end

  @doc false
  def get_list_items(form, field_atom, field_values) do
    case Map.get(field_values, field_atom) do
      list when is_list(list) ->
        list

      _ ->
        form
        |> Phoenix.HTML.Form.input_value(field_atom)
        |> List.wrap()
        |> Enum.reject(&is_nil/1)
    end
  end

  # Add decides from the rows the server holds, which a typed row's change reaches first (the press
  # blurs the input, which sends its change). It appends an empty row, or with the last row still
  # empty adds none. Either way the field's `list_focus` count goes up, and the template's mark puts
  # the cursor in the last row: the new one, or the empty one it kept.
  # The form validated with `items` (its empty rows left out of the params) and the rows drawn as
  # they are, as `remove_list_item` does it.
  defp list_rows(state, field_name, items) do
    field_atom = String.to_existing_atom(field_name)
    valid_items = Enum.reject(items, &(is_nil(&1) or &1 == ""))
    params = Map.put(AshPhoenix.Form.params(state.form.source), field_name, valid_items)

    validated =
      state.form.source
      |> AshPhoenix.Form.validate(params)
      |> Phoenix.Component.to_form()

    errors = validation_handler(state).build_errors(validated)

    State.update(state,
      form: validated,
      errors: errors,
      field_values: Map.put(state.field_values, field_atom, items),
      dirty?: true
    )
  end

  defp add_list_row(state, field_atom, items) do
    list_focus = Map.update(state.list_focus, field_atom, 1, &(&1 + 1))

    case List.last(items) do
      "" ->
        State.update(state, list_focus: list_focus)

      _filled_or_none ->
        filled = Enum.reject(items, &(is_nil(&1) or &1 == ""))
        field_values = Map.put(state.field_values, field_atom, filled ++ [""])
        State.update(state, field_values: field_values, list_focus: list_focus, dirty?: true)
    end
  end

  @doc false
  def strip_empty_list_values(%{"form" => form_params} = params) when is_map(form_params) do
    cleaned =
      Map.new(form_params, fn
        {k, v} when is_list(v) -> {k, Enum.reject(v, &(&1 == ""))}
        entry -> entry
      end)

    Map.put(params, "form", cleaned)
  end

  def strip_empty_list_values(params), do: params

  @doc """
  Run on every `validate`: drops the rows `add_list_item` and `remove_list_item` hold for each
  `:string_list` field, so the field draws the items the form posted.

  Every other value in `state.field_values` is kept, a relation's selection among them.
  """
  @spec clear_list_field_values(State.t()) :: State.t()
  def clear_list_field_values(%{static: %{fields: fields}, field_values: field_values} = state) do
    case for(%{type: :string_list, name: name} <- fields, is_list(field_values[name]), do: name) do
      [] -> state
      names -> State.update(state, field_values: Map.drop(field_values, names))
    end
  end

  @doc """
  Run on every `validate` and `save`: writes into `state.field_values` the pick each relation field
  drawn as a plain select (`MishkaGervaz.Form.Types.Field.Relation.select_mode?/1`) posted in
  `params["form"]`.

  A `:select` in `:search` mode (`MishkaGervaz.Form.Types.Field.Select.search?/1`) posts its pick
  the same way, so a value an `on_validate` or `before_save` hook writes into its params, an exact
  id typed in its search box say, becomes its pick and is shown. An empty value leaves its pick to
  the clear button.

  So does the value of a field another one `depends_on`, whatever control it is drawn as: cards, a
  plain select, a multi-select, a switch or a typed text. The field that waits for it opens on that value, and
  its `load` reads it there. A picker of relations and a calendar set theirs with events of their own.

  An empty pick takes the field's value out of `state.field_values`. A field the select did not
  post, or one the user may not change (`MishkaGervaz.Form.Web.Events.SubmitHandler.field_protected?/2`),
  keeps its value.

  Returns the state and the names of the fields whose value the picks changed. `validate` empties
  and reloads the fields that depend on them, as `relation_select` does.
  """
  @spec put_select_picks(State.t(), map()) :: {State.t(), [atom()]}
  def put_select_picks(%{static: %{fields: fields}} = state, %{"form" => form_params})
      when is_map(form_params) do
    parents = DataLoader.Helpers.parent_names(fields)

    picks =
      for field <- fields,
          posted_pick?(field) or posted_parent?(field, parents),
          {:ok, value} <- [posted_value(form_params, field)],
          value != "" or not Select.search?(field),
          not SubmitHandler.field_protected?(field, state),
          not same_value?(Map.get(state.field_values, field.name), value),
          do: {field.name, value}

    case picks do
      [] ->
        {state, []}

      picks ->
        field_values =
          Enum.reduce(picks, state.field_values, fn
            {name, empty}, acc when empty in ["", []] -> Map.delete(acc, name)
            {name, value}, acc -> Map.put(acc, name, value)
          end)

        picked_state = State.update(state, field_values: field_values, dirty?: true)
        {RelationHandler.name_picks(picked_state, Keyword.keys(picks)), Keyword.keys(picks)}
    end
  end

  def put_select_picks(state, _params), do: {state, []}

  defp posted_pick?(field), do: RelationType.select_mode?(field) or Select.search?(field)

  defp posted_parent?(%{type: type}, _parents) when type in [:relation, :date, :datetime],
    do: false

  defp posted_parent?(%{name: name}, parents), do: MapSet.member?(parents, name)

  defp posted_value(form_params, %{type: type, name: name}) do
    case {type, Map.fetch(form_params, to_string(name))} do
      {:multi_select, {:ok, nil}} ->
        {:ok, []}

      {:multi_select, {:ok, values}} when is_list(values) ->
        {:ok, Enum.reject(values, &(&1 == ""))}

      {_one, {:ok, value}} when is_binary(value) ->
        {:ok, value}

      _not_posted ->
        :error
    end
  end

  # Whether a browser posts `posted` for the value `held`, a record's for one. One that only looks different, a price
  # of `1.5` posted as "1.50", is no change, or the fields that wait for it would lose what they hold.
  defp same_value?(held, posted) when is_list(posted),
    do: held |> List.wrap() |> Enum.map(&to_string/1) |> Enum.sort() == Enum.sort(posted)

  defp same_value?(nil, "false"), do: true

  defp same_value?(%Time{} = held, posted),
    do: posted != "" and held |> Time.to_iso8601() |> String.starts_with?(posted)

  defp same_value?(held, posted) when is_number(held) or is_struct(held, Decimal) do
    case Decimal.parse(posted) do
      {number, ""} -> held |> to_string() |> Decimal.new() |> Decimal.equal?(number)
      _no_number -> false
    end
  end

  defp same_value?(held, posted) do
    held = to_string(held)
    held == posted or MishkaGervaz.Form.Web.Events.Helpers.sanitize_string(held) == posted
  end

  @doc false
  def decode_constrained_map_params(%{"form" => form_params} = params, fields)
      when is_map(form_params) do
    constrained_fields = get_constrained_fields(fields)

    decoded =
      Enum.reduce(constrained_fields, form_params, fn field, acc ->
        field_name = to_string(field.name)
        json_sub_fields = json_sub_field_names(field)

        case Map.get(acc, field_name) do
          entries when is_map(entries) and not is_struct(entries) ->
            decoded_entries =
              Map.new(entries, fn {idx, entry} ->
                {idx, decode_constrained_entry(entry, json_sub_fields)}
              end)

            Map.put(acc, field_name, decoded_entries)

          _ ->
            acc
        end
      end)

    Map.put(params, "form", decoded)
  end

  def decode_constrained_map_params(params, _fields), do: params

  @doc false
  def strip_empty_constrained_entries(%{"form" => form_params} = params, fields)
      when is_map(form_params) do
    constrained_fields = get_constrained_fields(fields)

    cleaned =
      Enum.reduce(constrained_fields, form_params, fn field, acc ->
        field_name = to_string(field.name)

        case Map.get(acc, field_name) do
          entries when is_map(entries) and not is_struct(entries) ->
            cleaned_entries =
              entries
              |> Enum.reject(fn {_idx, entry} -> empty_entry?(entry) end)
              |> Enum.with_index()
              |> Map.new(fn {{_old_idx, entry}, new_idx} ->
                {to_string(new_idx), entry}
              end)

            Map.put(acc, field_name, cleaned_entries)

          _ ->
            acc
        end
      end)

    Map.put(params, "form", cleaned)
  end

  def strip_empty_constrained_entries(params, _fields), do: params

  @doc false
  def get_constrained_fields(fields) do
    Enum.filter(fields, fn f ->
      f.type == :nested and
        get_in(f, [Access.key(:ui), Access.key(:extra, %{})])
        |> Map.get(:nested_source) == :constrained_map
    end)
  end

  @doc false
  def json_sub_field_names(field) do
    (Map.get(field, :nested_fields) || [])
    |> Enum.filter(fn nf -> nf.type == :json end)
    |> Enum.map(fn nf -> to_string(nf.name) end)
    |> MapSet.new()
  end

  @doc false
  def decode_constrained_entry(entry, json_sub_fields) when is_map(entry) do
    Map.new(entry, fn {k, v} ->
      if k in json_sub_fields do
        {k, decode_json_value(v)}
      else
        {k, empty_string_to_nil(v)}
      end
    end)
  end

  def decode_constrained_entry(entry, _), do: entry

  @doc false
  def empty_string_to_nil(""), do: nil

  def empty_string_to_nil(v) when is_binary(v) do
    if String.trim(v) == "", do: nil, else: v
  end

  def empty_string_to_nil(v), do: v

  @doc false
  def decode_json_value(""), do: nil

  def decode_json_value(v) when is_binary(v) do
    trimmed = String.trim(v)

    if (String.starts_with?(trimmed, "{") and String.ends_with?(trimmed, "}")) or
         (String.starts_with?(trimmed, "[") and String.ends_with?(trimmed, "]")) do
      case Jason.decode(trimmed) do
        {:ok, decoded} -> decoded
        _ -> v
      end
    else
      v
    end
  end

  def decode_json_value(v), do: v

  @doc false
  def empty_entry?(entry) when is_map(entry) do
    Enum.all?(entry, fn {_k, v} -> blank_value?(v) end)
  end

  def empty_entry?(_), do: true

  # A row added or removed is a change of the form as a typed one is: the `on_validate` hook gets
  # the form's params with the rows as they now are, so a form that keeps its values as they are
  # typed keeps a removed row removed. Errors the hook returns are the ones shown.
  defp rows_changed(state, field_name, form_params) do
    params = %{"_target" => ["form", field_name], "form" => form_params}

    case run_hook(state, :on_validate, [params, state]) do
      {%{"form" => %{} = result}, errors} when is_map(errors) -> {result, errors}
      %{"form" => %{} = result} -> {result, nil}
      _no_hook -> {form_params, nil}
    end
  end

  defp row_errors(%{} = hook_errors, _form, _validated, _state), do: hook_errors

  defp row_errors(nil, form, validated, state) do
    case form.source.submitted_once? or form.source.type != :create do
      true -> validation_handler(state).build_errors(validated)
      false -> %{}
    end
  end

  # `form` with the row at `at` of `field` one place `"up"` or `"down"`, and the errors it shows. The
  # rows of an embedded list are forms of their own; those of a list of maps are in the params, and
  # the form's `on_validate` hook hears them as it hears an added row.
  defp move_row(%{source: source} = form, %{name: name} = field, at, to, state) do
    case Map.get(source.forms || %{}, name) do
      rows when is_list(rows) ->
        with {:ok, _rows} <- moved(rows, at, to) do
          instruction = if to == "up", do: :decrement, else: :increment

          moved =
            source
            |> AshPhoenix.Form.sort_forms([name, at], instruction)
            |> Phoenix.Component.to_form()

          params = AshPhoenix.Form.params(moved.source)
          {:ok, moved, moved_errors(nil, form, moved, params, state)}
        end

      _not_embedded ->
        move_map_row(form, field, at, to, state)
    end
  end

  defp move_map_row(%{source: source} = form, field, at, to, state) do
    name = to_string(field.name)
    params = AshPhoenix.Form.params(source)

    with {:ok, rows} <- params |> get_constrained_map_entries(name, form) |> moved(at, to) do
      json_subs = json_sub_field_names(field)

      rows =
        rows
        |> Enum.with_index()
        |> Map.new(fn {row, i} -> {to_string(i), decode_constrained_entry(row, json_subs)} end)

      {new_params, hook_errors} = rows_changed(state, name, Map.put(params, name, rows))
      validated = source |> AshPhoenix.Form.validate(new_params) |> Phoenix.Component.to_form()

      {:ok, validated, moved_errors(hook_errors, form, validated, new_params, state)}
    end
  end

  # `rows` with the row at `at` one place `"up"` or `"down"`.
  defp moved(rows, at, to) do
    case {to, Enum.split(rows, at)} do
      {"up", {[_ | _], [_ | _]}} -> {:ok, Enum.slide(rows, at, at - 1)}
      {"down", {_before, [_, _ | _]}} -> {:ok, Enum.slide(rows, at, at + 1)}
      _at_that_end -> :error
    end
  end

  # What a move shows: a moved row's values are the ones that were there, so a new record's form
  # keeps the errors it shows while typing.
  defp moved_errors(
         nil,
         %{source: %{type: :create, submitted_once?: false}},
         form,
         params,
         state
       ),
       do: ValidationHandler.unsaved_errors(validation_handler(state), state, form, params)

  defp moved_errors(hook_errors, form, validated, _params, state),
    do: row_errors(hook_errors, form, validated, state)

  @doc false
  def blank_value?(nil), do: true
  def blank_value?(""), do: true

  def blank_value?(v) when is_binary(v) do
    String.trim(v) == ""
  end

  def blank_value?(_), do: false

  defmacro __using__(_opts) do
    quote do
      @behaviour MishkaGervaz.Form.Web.Events

      @impl true
      def handle(event, params, socket) do
        state = socket.assigns.form_state
        MishkaGervaz.Form.Web.Events.do_handle(event, params, state, socket)
      end

      defoverridable handle: 3
    end
  end

  @doc """
  Dispatches one `phx-` event to the default handler.

  The entry point `MishkaGervaz.Form.Web.Live` calls for every form event. A resource that
  wires `events do module MyApp.Form.Events end` replaces this; one that overrides a single
  sub-handler leaves it alone and the dispatcher routes through the override.
  """
  @spec handle(String.t(), map(), socket()) :: {:noreply, socket()}
  def handle(event, params, socket) do
    MishkaGervaz.Form.Web.Events.Default.handle(event, params, socket)
  end
end

defmodule MishkaGervaz.Form.Web.Events.Default do
  @moduledoc false
  use MishkaGervaz.Form.Web.Events
end
