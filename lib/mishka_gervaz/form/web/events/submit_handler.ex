defmodule MishkaGervaz.Form.Web.Events.SubmitHandler do
  @moduledoc """
  Handles form submission (phx-submit events).

  ## Overridable Functions

  - `submit/3` - Submit the form (create or update)
  - `transform_params/2` - Transform params before submission
  - `after_save/3` - Handle post-save logic

  ## User Override

      defmodule MyApp.Form.SubmitHandler do
        use MishkaGervaz.Form.Web.Events.SubmitHandler

        def transform_params(state, params) do
          state |> super(params) |> Map.put("custom_field", "value")
        end
      end

  Top-level helpers (`format_form_errors/1`, `extract_form_level_errors/2`,
  `save_errors/2`, `error_fields/1`, `add_field_type_errors/2`, `cleanup_temp_uploads/1`, `push_js_hook/4`, `reopening/3`,
  `merge_defaults/3`, `drop_protected_fields/2`, `field_protected?/2`, `field_restricted?/2`,
  `field_readonly?/2`)
  are public so user overrides can reuse them — they live outside the
  `__using__` macro to avoid per-consumer compile cost.

  See `MishkaGervaz.Form.Web.Events`,
  `MishkaGervaz.Form.Web.Events.Helpers` (for `parse_typed_params/4` and
  `merge_uploaded_files/4`),
  `MishkaGervaz.Form.Web.DataLoader`,
  `MishkaGervaz.Form.Web.UploadHelpers`, and the sibling sub-handlers.
  """

  use MishkaGervaz.Messages

  alias MishkaGervaz.Errors
  alias MishkaGervaz.Form.Web.Events.StepHandler
  alias MishkaGervaz.Form.Web.State
  alias MishkaGervaz.Form.Web.UploadHelpers
  alias MishkaGervaz.Form.Web.DataLoader.Helpers, as: DataLoaderHelpers

  @doc """
  The errors of `form` by field, each message translated with
  `MishkaGervaz.Errors.translate_error/2`.

  An error on one key of a map field, as Ash words an error inside a map or an embedded value
  (`field: :url, path: [:settings]`, or `field: "url"` for a map with string keys), is listed
  under the map field as `{key, message}`, so a `:key_map` field, or a field type of its own that
  draws its keys (`c:MishkaGervaz.Form.Behaviours.FieldType.key_errors?/0`), draws it under that
  key's own input.
  """
  @spec format_form_errors(Phoenix.HTML.Form.t()) :: map()
  def format_form_errors(form) do
    errors =
      Enum.group_by(form.errors, fn {field, _} -> field end, fn {_, {msg, opts}} ->
        Errors.translate_error(msg, opts)
      end)

    form
    |> key_errors()
    |> Enum.reduce(errors, fn {field, message}, acc ->
      Map.update(acc, field, [message], &(&1 ++ [message]))
    end)
  end

  defp key_errors(%Phoenix.HTML.Form{source: %AshPhoenix.Form{} = source}) do
    for %{path: [field], field: key} = error <- AshPhoenix.Form.raw_errors(source),
        key_error?(field, key, source.form_keys),
        {_key, msg, vars} <- List.wrap(AshPhoenix.FormData.Error.to_form_error(error)),
        do: {field, {key, Errors.translate_error(msg, vars)}}
  end

  defp key_errors(_form), do: []

  defp key_error?(field, key, form_keys),
    do: is_atom(field) and key?(key) and not Keyword.has_key?(form_keys, field)

  defp key?(key) when is_binary(key), do: key != ""
  defp key?(key), do: is_atom(key) and not is_nil(key)

  @doc """
  The errors of `form` on fields not in `field_names`, each as `MishkaGervaz.Errors.field_message/4`
  words it, its field named by the labels `resource` declares.
  """
  @spec extract_form_level_errors(Phoenix.HTML.Form.t(), MapSet.t(), module() | nil) ::
          list(String.t())
  def extract_form_level_errors(form, field_names, resource \\ nil) do
    form.errors
    |> Enum.reject(fn {field, _} -> MapSet.member?(field_names, field) end)
    |> Enum.map(fn {field, {msg, opts}} -> Errors.field_message(msg, opts, field, resource) end)
  end

  @doc """
  The names of the fields of `state` that draw their own errors, the `field_names` a failed save
  passes to `save_errors/2`. A `:hidden` field draws none, and neither does a field this form does
  not draw for this reader in its mode (`MishkaGervaz.Form.Web.State.Helpers.drawn?/2`: a
  `show_on :update` field on a create form, a `restricted` field for a site admin), nor one its
  `visible` hides as the form is saved, such as an amount typed before the person chose percent. They
  are left out and their errors are said on the form.
  """
  @spec error_fields(State.t()) :: MapSet.t()
  def error_fields(state) do
    for field <- state.static.fields,
        field.type != :hidden,
        State.Helpers.drawn?(field, state),
        MishkaGervaz.Helpers.accessible?(field, state),
        into: MapSet.new(),
        do: field.name
  end

  @doc """
  The errors a failed save shows, as `{field_errors, form_errors}`.

  `field_errors` maps a field name to its messages and `form_errors` lists the messages no field
  shows; the `save` event passes `error_fields/1`, so an error on a `:hidden` field, such as a
  refusal an action says on an id the page hands the form, is said on the form. An error under a field that has no nested form, such as one id of a relation field's
  `[:tag_ids, 0]`, is shown on that field. When the save failed and none of its errors can be shown,
  `form_errors` holds one message saying the changes were not saved.

  A message is translated with `MishkaGervaz.Errors.translate_error/2`. One in `form_errors` about
  a field is worded by `MishkaGervaz.Errors.field_message/4`, with the form's resource naming the
  field.
  """
  @spec save_errors(AshPhoenix.Form.t(), MapSet.t()) :: {map(), list(String.t())}
  def save_errors(ash_form, field_names) do
    form = Phoenix.Component.to_form(ash_form)

    resource = ash_form.resource

    {nested_field_errors, nested_form_errors} =
      ash_form
      |> AshPhoenix.Form.raw_errors()
      |> Enum.flat_map(&path_error(&1, ash_form.form_keys))
      |> Enum.split_with(fn {field, _msg, _vars} -> MapSet.member?(field_names, field) end)

    field_errors =
      Enum.reduce(nested_field_errors, format_form_errors(form), fn {field, msg, vars}, acc ->
        message = Errors.translate_error(msg, vars)
        Map.update(acc, field, [message], &(&1 ++ [message]))
      end)

    form_errors =
      extract_form_level_errors(form, field_names, resource) ++
        Enum.map(nested_form_errors, fn {field, msg, vars} ->
          Errors.field_message(msg, vars, field, resource)
        end)

    if field_errors == %{} and form_errors == [] do
      {field_errors, [dgettext("mishka_gervaz", "The changes were not saved.")]}
    else
      {field_errors, form_errors}
    end
  end

  # An error on one key of a map field is listed by `format_form_errors/1`, under its key.
  defp path_error(%{path: [field], field: key} = error, form_keys)
       when is_atom(field) and (is_binary(key) or (is_atom(key) and not is_nil(key))) do
    if key_error?(field, key, form_keys), do: [], else: nested_error(error, form_keys)
  end

  defp path_error(%{path: [key | _]} = error, form_keys) when is_atom(key),
    do: nested_error(error, form_keys)

  defp path_error(_error, _form_keys), do: []

  defp nested_error(%{path: [key | _]} = error, form_keys) do
    if Keyword.has_key?(form_keys, key) or is_nil(AshPhoenix.FormData.Error.impl_for(error)) do
      []
    else
      error
      |> AshPhoenix.FormData.Error.to_form_error()
      |> List.wrap()
      |> Enum.map(fn {_field, msg, vars} -> {key, msg, vars} end)
    end
  end

  @doc """
  `changeset` with an error on each field whose type's `FieldType.validate/2` refused its value, as
  `MishkaGervaz.Form.Web.Events.Helpers.validate_typed_params/3` lists them, so the save fails and
  shows them as it shows the action's own errors.

  A field keeps one answer, as `MishkaGervaz.Form.Web.Events.Helpers.merge_type_errors/2` says: the
  action's own sentence for it stays and the field type's message is left out; otherwise the field
  type's message takes the place of the action's phrases for it.
  """
  @spec add_field_type_errors(Ash.Changeset.t(), [{atom(), {String.t(), keyword()}}]) ::
          Ash.Changeset.t()
  def add_field_type_errors(changeset, errors) do
    Enum.reduce(errors, changeset, fn {field, {message, vars}}, acc ->
      {theirs, others} = Enum.split_with(acc.errors, &about_field?(&1, field))

      if Enum.any?(theirs, &own_sentence?/1) do
        acc
      else
        error =
          Ash.Error.Changes.InvalidAttribute.exception(field: field, message: message, vars: vars)

        Ash.Changeset.add_error(%{acc | errors: others}, error)
      end
    end)
  end

  defp about_field?(error, field),
    do: Map.get(error, :field) == field or field in List.wrap(Map.get(error, :fields))

  defp own_sentence?(error) do
    case AshPhoenix.FormData.Error.impl_for(error) do
      nil ->
        false

      impl ->
        error
        |> impl.to_form_error()
        |> List.wrap()
        |> Enum.any?(fn {_field, message, _vars} ->
          is_binary(message) and Errors.sentence?(message)
        end)
    end
  end

  @doc false
  @spec cleanup_temp_uploads(map()) :: :ok
  def cleanup_temp_uploads(form_params) do
    tmp_dir = System.tmp_dir!()

    form_params
    |> Enum.each(fn
      {_key, files} when is_list(files) ->
        Enum.each(files, fn
          %{path: path} when is_binary(path) ->
            if String.starts_with?(path, tmp_dir), do: File.rm(path)

          _ ->
            :ok
        end)

      _ ->
        :ok
    end)
  end

  @doc false
  @spec push_js_hook(Phoenix.LiveView.Socket.t(), map(), atom(), any()) ::
          Phoenix.LiveView.Socket.t()
  def push_js_hook(socket, state, hook_name, record_id) do
    case state.static do
      %{hooks: %{js: %{^hook_name => func}}} when is_function(func, 1) ->
        js = func.(record_id)

        Phoenix.LiveView.push_event(socket, "gervaz:exec-js", %{
          js: Jason.encode!(js.ops),
          target: state.static.id <> "-form-wrapper"
        })

      _ ->
        socket
    end
  end

  @doc """
  Where the form opens again after it saved the record with the id `record_id`, as
  `{record_id | nil, step | nil}`:

    * a save Next made on a step that says `save true` (`StepHandler.step_saves?/1`) keeps the
      saved record open, on the next step;
    * an update save on a form mounted with a `record_id` assign keeps the record open, on the step
      the form is on;
    * any other save returns to an empty create form, `{nil, nil}`, on its first step.
  """
  @spec reopening(map(), Phoenix.LiveView.Socket.t(), term()) :: {term() | nil, atom() | nil}
  def reopening(state, socket, record_id) do
    cond do
      StepHandler.step_saves?(state) ->
        {record_id, StepHandler.find_next_step(state.static.steps, state.current_step)}

      state.mode == :update and socket.assigns[:record_id_given?] == true ->
        {record_id, state.current_step}

      true ->
        {nil, nil}
    end
  end

  @doc """
  Fills each param a create form left `nil` or `""` from `state.defaults`.

  `posted` are the params the save itself sent, the form's drawn inputs, without the fields the
  user may not change (`field_protected?/2`). A key among them is the author's answer, kept even
  when empty: a text field emptied on screen is saved empty, not
  refilled from its default. So is a field that no longer holds, in `state.field_values`, the value
  the form was built with: a picker cleared on screen, or emptied because a picker it depends on
  changed. A default for a field the form does not draw, such as one in the mount's
  `hidden_fields`, is still filled in. Update forms are returned unchanged.
  """
  @spec merge_defaults(map(), map(), map()) :: map()
  def merge_defaults(state, params, posted \\ %{})

  def merge_defaults(%{mode: :create, defaults: defaults} = state, params, posted)
      when is_map(defaults) and defaults != %{} do
    moved = moved_fields(state)

    Enum.reduce(defaults, params, fn {key, value}, acc ->
      str_key = to_string(key)

      cond do
        MapSet.member?(moved, str_key) -> acc
        Map.has_key?(acc, str_key) and acc[str_key] not in [nil, ""] -> acc
        Map.has_key?(posted, str_key) -> acc
        true -> Map.put(acc, str_key, value)
      end
    end)
  end

  def merge_defaults(_state, params, _posted), do: params

  defp moved_fields(%{static: %{fields: fields}, field_values: field_values} = state) do
    built_with = DataLoaderHelpers.extract_defaults_to_field_values(state)

    fields
    |> Enum.reject(&(Map.get(field_values, &1.name) == Map.get(built_with, &1.name)))
    |> MapSet.new(&to_string(&1.name))
  end

  @doc false
  @spec drop_protected_fields(map(), map()) :: map()
  def drop_protected_fields(state, params) do
    state.static.fields
    |> Enum.filter(&field_protected?(&1, state))
    |> Enum.reduce(params, &Map.delete(&2, to_string(&1.name)))
  end

  @doc """
  Whether the current user may not change `field`: it is `restricted` to masters and the user is
  not one, or `field_readonly?/2` is true.

  A save leaves such a field out, and `MishkaGervaz.Form.Web.Events` ignores a `relation_select`,
  `relation_toggle`, `relation_clear`, `combobox_select`, `field_change` or calendar `picker_*`
  event sent for it.
  """
  @spec field_protected?(map(), map()) :: boolean()
  def field_protected?(field, state),
    do: field_restricted?(field, state) or field_readonly?(field, state)

  @doc """
  Whether `field` is `restricted` for the current user: `restricted true` for a user who is not a
  master, or `restricted fn state -> boolean end` answering `true`.
  """
  @spec field_restricted?(map(), map()) :: boolean()
  def field_restricted?(%{restricted: true}, %{master_user?: true}), do: false
  def field_restricted?(%{restricted: true}, _state), do: true

  def field_restricted?(%{restricted: f}, state) when is_function(f, 1),
    do: f.(state) == true

  def field_restricted?(_, _), do: false

  @doc false
  @spec field_readonly?(map(), map()) :: boolean()
  defdelegate field_readonly?(field, state), to: State.Helpers

  defmacro __using__(_opts) do
    quote do
      alias MishkaGervaz.Form.Web.{State, DataLoader}
      alias MishkaGervaz.Form.Web.UploadHelpers
      alias MishkaGervaz.Form.Web.Events.Helpers, as: EventsHelpers

      import MishkaGervaz.Helpers, only: [merge_picked_values: 2]

      import MishkaGervaz.Form.Web.Events.SubmitHandler,
        only: [
          format_form_errors: 1,
          extract_form_level_errors: 2,
          save_errors: 2,
          error_fields: 1,
          cleanup_temp_uploads: 1,
          push_js_hook: 4,
          reopening: 3,
          merge_defaults: 2,
          merge_defaults: 3,
          drop_protected_fields: 2
        ]

      @doc """
      Submit the form for create or update.

      Submits the AshPhoenix.Form and handles success/error.
      Consumes uploaded files and merges them into params before submission. A save with a file
      still on its way, or one its upload refused, is not sent: the upload's field says why
      (`MishkaGervaz.Form.Web.UploadHelpers.unfinished_uploads/2`), and the files stay as they are.
      """
      @spec submit(State.t(), map(), Phoenix.LiveView.Socket.t()) ::
              Phoenix.LiveView.Socket.t()
      def submit(state, params, socket) do
        incoming = Map.get(params, "form", params)

        form_params =
          case state.form do
            nil ->
              incoming

            form ->
              form.source
              |> AshPhoenix.Form.params()
              |> Map.merge(incoming)
              |> merge_picked_values(state)
          end

        form_params = transform_params(state, form_params)
        form_params = drop_protected_fields(state, form_params)
        form_params = merge_defaults(state, form_params, drop_protected_fields(state, incoming))

        case UploadHelpers.unfinished_uploads(socket, state) do
          refused when map_size(refused) == 0 -> save_with_uploads(state, form_params, socket)
          refused -> refuse_unfinished_uploads(state, refused, socket)
        end
      end

      defp save_with_uploads(state, form_params, socket) do
        {socket, form_params} = consume_and_merge_uploads(state, form_params, socket)

        case state.form do
          nil ->
            socket

          form ->
            type_errors =
              EventsHelpers.validate_typed_params(state.static.fields, form_params, state)

            result =
              AshPhoenix.Form.submit(form.source,
                params: form_params,
                force?: true,
                before_submit:
                  &MishkaGervaz.Form.Web.Events.SubmitHandler.add_field_type_errors(
                    &1,
                    type_errors
                  )
              )

            cleanup_temp_uploads(form_params)

            case result do
              {:ok, record} ->
                saved_socket = MishkaGervaz.Form.Web.Events.cancel_pending_uploads(state, socket)
                after_save(state, record, saved_socket)

              {:error, updated_form} ->
                {errors, form_errors} = save_errors(updated_form, error_fields(state))
                failed_form = Phoenix.Component.to_form(updated_form)

                state =
                  State.update(state,
                    form: failed_form,
                    errors: errors,
                    form_errors: form_errors,
                    failed_saves: state.failed_saves + 1
                  )

                state =
                  case MishkaGervaz.Form.Web.Events.run_hook(state, :on_error, [
                         failed_form,
                         state
                       ]) do
                    %State{} = hooked -> hooked
                    _not_a_state -> state
                  end

                record_id = socket.assigns[:record_id]

                socket
                |> Phoenix.Component.assign(:form_state, state)
                |> push_js_hook(state, :on_error, record_id)
            end
        end
      end

      defp refuse_unfinished_uploads(state, refused, socket) do
        refused_state =
          State.update(state,
            errors: Map.merge(state.errors || %{}, refused),
            failed_saves: state.failed_saves + 1
          )

        socket
        |> Phoenix.Component.assign(:form_state, refused_state)
        |> push_js_hook(refused_state, :on_error, socket.assigns[:record_id])
      end

      @doc """
      Transform params before submission.

      Override this to add computed fields, strip unwanted params, etc.
      """
      @spec transform_params(State.t(), map()) :: map()
      def transform_params(state, params) do
        EventsHelpers.parse_typed_params(state.static.fields, params, state)
      end

      @doc """
      Handle post-save logic.

      Runs the `after_save` hook with the saved record, for its side effects, sends
      `{:form_saved, mode, record}` to the parent LiveView and runs the `after_save` JS hook.

      The save's own render keeps what was saved, with no error left on it, and the form starts
      over in a later render (`send_update/3` with `reset: true`, which the process runs after the
      `{:form_saved, ...}` it sent first). A page that closes a window when it hears the save starts
      the window's fade before the form starts over, and LiveView holds every later render until
      the fade ends, so the window fades out over the saved values instead of an empty form.
      `reopening/3` says where it starts over: a save Next made on a step that says `save true`
      reads the saved record for editing on the next step, an update save on a form mounted with a
      `record_id` assign reads it again on the step it is on, and every other save returns the form
      to an empty create form. A record kept open is the form's `record_id` at once, so a render of
      the page that passes the saved record's id leaves the form as it is.
      """
      @spec after_save(State.t(), struct(), Phoenix.LiveView.Socket.t()) ::
              Phoenix.LiveView.Socket.t()
      def after_save(state, result, socket) do
        record_id = Map.get(result, :id)
        MishkaGervaz.Form.Web.Events.run_hook(state, :after_save, [result, state])
        send(self(), {:form_saved, state.mode, result})

        {again, step} = reopening(state, socket, record_id)

        Phoenix.LiveView.send_update(MishkaGervaz.Form.Web.Live,
          id: state.static.id,
          record_id: again,
          reset: true,
          open_step: step
        )

        saved_state = State.update(state, errors: %{}, form_errors: [], dirty?: false)

        kept_socket =
          if again,
            do: Phoenix.Component.assign(socket, :record_id, again),
            else: socket

        kept_socket
        |> Phoenix.Component.assign(:form_state, saved_state)
        |> push_js_hook(state, :after_save, record_id)
      end

      @doc """
      Consume the form's uploads and put them in the params under each upload's field.

      Each file reaches the action as `%{path:, client_name:, client_type:, client_size:}`. The
      `path` is a copy at a random name in the temp folder (removed once the save returns) and
      never carries the client's name; `client_name` is the client's name made safe as data by
      `MishkaGervaz.Form.Web.UploadHelpers.safe_client_name/1`.

      The entries stay on the upload until the save goes through, when they are let go, so a save
      that fails keeps the dropped files for the next one. An upload with no file left takes its
      field out of the params, so a file removed after a failed save is not handed over again.
      """
      @spec consume_and_merge_uploads(State.t(), map(), Phoenix.LiveView.Socket.t()) ::
              {Phoenix.LiveView.Socket.t(), map()}
      def consume_and_merge_uploads(%{static: %{uploads: uploads}} = state, form_params, socket)
          when is_list(uploads) and uploads != [] do
        Enum.reduce(uploads, {socket, form_params}, fn upload_config, {sock, params} ->
          ns_name = UploadHelpers.namespaced_upload_name(upload_config.name, state.static.id)
          consume_upload_entries(sock, params, ns_name, upload_config)
        end)
      end

      def consume_and_merge_uploads(_state, form_params, socket), do: {socket, form_params}

      defp consume_upload_entries(socket, params, ns_name, upload_config) do
        registered_uploads = socket.assigns[:uploads] || %{}

        case Map.fetch(registered_uploads, ns_name) do
          {:ok, _} ->
            uploaded_files =
              Phoenix.LiveView.consume_uploaded_entries(socket, ns_name, fn %{path: path},
                                                                            entry ->
                dest = UploadHelpers.temp_upload_path()
                File.cp!(path, dest)

                {:postpone,
                 %{
                   path: dest,
                   client_name: UploadHelpers.safe_client_name(entry.client_name),
                   client_type: entry.client_type,
                   client_size: entry.client_size
                 }}
              end)

            EventsHelpers.merge_uploaded_files(socket, params, upload_config, uploaded_files)

          :error ->
            {socket, params}
        end
      end

      defoverridable submit: 3, transform_params: 2, after_save: 3, consume_and_merge_uploads: 3
    end
  end
end

defmodule MishkaGervaz.Form.Web.Events.SubmitHandler.Default do
  @moduledoc false
  use MishkaGervaz.Form.Web.Events.SubmitHandler
end
