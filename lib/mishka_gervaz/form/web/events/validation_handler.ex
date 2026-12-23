defmodule MishkaGervaz.Form.Web.Events.ValidationHandler do
  @moduledoc """
  Handles form validation (phx-change events).

  ## Overridable Functions

  - `validate/3` - Validate form params and update form state
  - `build_errors/1` - Extract errors from form

  ## User Override

      defmodule MyApp.Form.ValidationHandler do
        use MishkaGervaz.Form.Web.Events.ValidationHandler

        def validate(state, params, socket) do
          # Add custom validation
          super(state, params, socket)
        end
      end

  See `MishkaGervaz.Form.Web.Events`,
  `MishkaGervaz.Form.Web.Events.Helpers` (for `parse_typed_params/4`),
  and the sibling sub-handlers.
  """

  alias MishkaGervaz.Form.Web.State

  defmacro __using__(_opts) do
    quote do
      alias MishkaGervaz.Form.Web.State

      import MishkaGervaz.Helpers, only: [merge_picked_values: 2]

      @doc """
      Validate form params and update the form state.

      Called on phx-change events. Updates the AshPhoenix.Form with
      new params and extracts any validation errors.

      The form holds changes (`dirty?`) while what it holds differs from what it held as its first
      change arrived (`state.start_values`), or a file waits on one of its uploads, so a change
      put back holds none.

      A change takes away `state.form_errors`, the sentences of the last refused save that no
      field shows, so a refusal of a file or a value the person has since changed is not left on
      the form; a save refused again says it again.

      A form of a record that is there already shows the errors of its fields from the first change on,
      but an empty field the person was not in yet says nothing before the first save.

      The params are parsed with `keep_blank: true`, so a `:key_list` row Add just put in is still
      drawn while it is filled; a save drops it if it is still blank.
      """
      @spec validate(State.t(), map(), Phoenix.LiveView.Socket.t()) ::
              Phoenix.LiveView.Socket.t()
      def validate(state, params, socket), do: validate(state, params, socket, nil, nil)

      @spec validate(State.t(), map(), Phoenix.LiveView.Socket.t(), map() | nil) ::
              Phoenix.LiveView.Socket.t()
      def validate(state, params, socket, forced_errors),
        do: validate(state, params, socket, forced_errors, nil)

      @spec validate(State.t(), map(), Phoenix.LiveView.Socket.t(), map() | nil, list() | nil) ::
              Phoenix.LiveView.Socket.t()
      def validate(state, params, socket, forced_errors, target) do
        incoming = Map.get(params, "form", params)

        case state.form do
          nil ->
            socket

          form ->
            form_params =
              form.source
              |> AshPhoenix.Form.params()
              |> Map.merge(incoming)
              |> merge_picked_values(state)
              # The same defaults a save fills in, so a check that reads one (a hidden parent id)
              # judges the typed values as the save will; a field the author emptied stays empty.
              |> then(
                &MishkaGervaz.Form.Web.Events.SubmitHandler.merge_defaults(state, &1, incoming)
              )
              |> then(
                &MishkaGervaz.Form.Web.Events.Helpers.parse_typed_params(
                  state.static.fields,
                  &1,
                  state,
                  keep_blank: true
                )
              )

            field_type_errors =
              MishkaGervaz.Form.Web.Events.Helpers.validate_typed_params(
                state.static.fields,
                form_params,
                state
              )

            validated =
              form.source
              |> AshPhoenix.Form.validate(form_params, target: target || [])
              |> Phoenix.Component.to_form()
              |> merge_field_type_errors(field_type_errors)

            errors =
              cond do
                is_map(forced_errors) ->
                  forced_errors

                form.source.submitted_once? ->
                  build_errors(validated)

                form.source.type != :create ->
                  validated
                  |> build_errors()
                  |> Map.reject(
                    &MishkaGervaz.Form.Web.Events.ValidationHandler.untouched?(
                      &1,
                      state,
                      incoming
                    )
                  )

                true ->
                  MishkaGervaz.Form.Web.Events.ValidationHandler.unsaved_errors(
                    __MODULE__,
                    state,
                    validated,
                    form_params
                  )
              end

            start = state.start_values || State.Helpers.held_values(state)

            validated_state =
              State.update(state, form: validated, errors: errors, form_errors: [])

            dirty? =
              MishkaGervaz.Form.Web.UploadHelpers.pending?(state, socket.assigns) or
                State.Helpers.held_values(validated_state) != start

            new_state = State.update(validated_state, dirty?: dirty?, start_values: start)
            Phoenix.Component.assign(socket, :form_state, new_state)
        end
      end

      @doc """
      Extract errors from a validated form.

      Returns a map of field_name => [error_messages].
      """
      @spec build_errors(Phoenix.HTML.Form.t()) :: map()
      def build_errors(form) do
        MishkaGervaz.Form.Web.Events.SubmitHandler.format_form_errors(form)
      end

      defp merge_field_type_errors(form, []), do: form

      defp merge_field_type_errors(form, errors) when is_list(errors) do
        merged = MishkaGervaz.Form.Web.Events.Helpers.merge_type_errors(form.errors, errors)
        %{form | errors: merged}
      end

      defoverridable validate: 3, validate: 4, validate: 5, build_errors: 1
    end
  end

  @doc """
  The errors a new record's form shows before its first save, by field name, after a typed change
  or a pick: those of the fields that declare `live_errors` and hold a value in `params`, and those
  of the wizard step Next refused, as they are now, until it moves on. Every other field waits for
  the save. `handler` is the form's validation handler, whose `build_errors/1` reads them.
  """
  @spec unsaved_errors(module(), State.t(), Phoenix.HTML.Form.t(), map()) :: map()
  def unsaved_errors(handler, state, form, params) do
    state
    |> refused_step_errors(form)
    |> Map.merge(live_errors(handler, state, form, params))
  end

  @doc """
  Whether `error`, a `{field name, messages}` pair, is of an empty field the person was not in yet
  and that shows no error so far, so the form of a record that is there already says nothing of it
  before the first save. `incoming` is what the browser sent: it names such a field with
  `_unused_<name>`, or leaves it out.
  """
  @spec untouched?({atom(), list()}, State.t(), map()) :: boolean()
  def untouched?({name, _messages}, %{errors: shown}, %{} = incoming) do
    key = to_string(name)

    not is_map_key(shown || %{}, name) and not filled?(incoming, name) and
      (is_map_key(incoming, "_unused_" <> key) or not is_map_key(incoming, key))
  end

  def untouched?(_error, _state, _incoming), do: false

  defp refused_step_errors(%{current_step: step, step_states: %{} = states} = state, form) do
    case states do
      %{^step => :error} ->
        MishkaGervaz.Form.Web.Events.StepHandler.step_errors(%{state | form: form}, step)

      _not_refused ->
        %{}
    end
  end

  defp refused_step_errors(_state, _form), do: %{}

  defp live_errors(handler, %{static: %{fields: fields}}, form, params) when is_list(fields) do
    case for(%{live_errors: true, name: name} <- fields, filled?(params, name), do: name) do
      [] -> %{}
      names -> form |> handler.build_errors() |> Map.take(names)
    end
  end

  defp live_errors(_handler, _state, _form, _params), do: %{}

  defp filled?(params, name) when is_map(params),
    do: Map.get(params, to_string(name)) not in [nil, "", []]

  defp filled?(_params, _name), do: false
end

defmodule MishkaGervaz.Form.Web.Events.ValidationHandler.Default do
  @moduledoc false
  use MishkaGervaz.Form.Web.Events.ValidationHandler
end
