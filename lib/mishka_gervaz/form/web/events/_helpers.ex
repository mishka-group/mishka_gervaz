defmodule MishkaGervaz.Form.Web.Events.Helpers do
  @moduledoc """
  Shared helpers for `MishkaGervaz.Form.Web.Events` and its sub-handlers.

  Two reasons these live here rather than inside each sub-handler's
  `__using__` macro:

  1. **Reuse across sub-handlers and user overrides.** A user module that
     overrides `submit/3` (via `use Events.SubmitHandler`) can call any
     helper here without redefining it.
  2. **Smaller compiled bytecode per consumer.** Pure helpers compile
     once in this module rather than into every consumer's beam.

  Three groups:

  - **Typed-param helpers** (`parse_typed_params/4`,
    `sanitize_typed_params/2`) — dispatch through `field.type_module`
    when set; pass through otherwise.
  - **Sanitization helpers** (`sanitize_string/1`,
    `sanitize_list_item/2`) — extracted from `SanitizationHandler`'s
    `__using__` macro.
  - **Upload helpers** (`merge_uploaded_files/4`) — extracted from
    `SubmitHandler`'s `__using__` macro.

  See `MishkaGervaz.Form.Web.Events`,
  `MishkaGervaz.Form.Web.Events.SanitizationHandler`,
  `MishkaGervaz.Form.Web.Events.SubmitHandler`,
  `MishkaGervaz.Form.Web.Events.ValidationHandler`, and the sibling
  sub-handlers.
  """

  alias MishkaGervaz.Form.Types.Field.DateTime, as: DateTimeField

  @clock_key "_gvz_utc_"

  @doc """
  Runs each field's `FieldType.parse_params/2` over its value in `params`.

  The type module reads the field's `options` as a list: a field whose `options` is
  `fn state -> options end` has it read with the form `state` first, so a `:key_map` parses against
  the keys the form draws.

  ## Options

  - `:keep_blank` - when `true`, a `:key_list` field, or a `:key_list` sub-field of a `:nested`
    field, keeps its blank rows. A validate passes it so a row Add just put in stays drawn while it
    is filled; a save leaves it out, so a row still blank then is dropped. Defaults to `false`.
  """
  @spec parse_typed_params(list(map()), map(), map(), keyword()) :: map()
  def parse_typed_params(fields, params, state, opts \\ [])

  def parse_typed_params(fields, params, state, opts) when is_list(fields) and is_map(params) do
    keep_blank? = Keyword.get(opts, :keep_blank, false)

    Enum.reduce(fields, params, fn field, acc ->
      apply_type_fn(acc, keep_blank(field, keep_blank?), :parse_params, state)
    end)
  end

  def parse_typed_params(_fields, params, _state, _opts), do: params

  defp keep_blank(field, true), do: Map.put(field, :keep_blank, true)
  defp keep_blank(field, _keep_blank?), do: field

  @doc false
  @spec sanitize_typed_params(list(map()), map()) :: map()
  def sanitize_typed_params(fields, params) when is_list(fields) and is_map(params) do
    Enum.reduce(fields, params, fn field, acc ->
      apply_type_fn(acc, field, :sanitize, nil)
    end)
  end

  def sanitize_typed_params(_fields, params), do: params

  @doc """
  `params` as the browser sent them, with each time a native date and time input took on the clock of the
  application (`MishkaGervaz.Clock`) in UTC. The form draws the value such an input held beside it, under
  the name `clock_key/1` gives: a time left as it was keeps that value to the second, and the key is
  taken out. A form on UTC draws none, so its params are returned as they are.
  """
  @spec read_clock(term()) :: term()
  def read_clock(%{} = params) when not is_struct(params) do
    {held, typed} = Map.split_with(params, fn {key, _value} -> clock_key?(key) end)

    typed
    |> Map.new(fn {key, value} -> {key, read_clock(value)} end)
    |> read_held(held)
  end

  def read_clock(rows) when is_list(rows), do: Enum.map(rows, &read_clock/1)
  def read_clock(value), do: value

  defp read_held(typed, held) do
    Enum.reduce(held, typed, fn {@clock_key <> name, was}, acc ->
      case acc do
        %{^name => at} -> Map.put(acc, name, DateTimeField.typed(at, was))
        _not_posted -> acc
      end
    end)
  end

  defp clock_key?(key), do: is_binary(key) and String.starts_with?(key, @clock_key)

  @doc "The name a form posts the value a date and time input `name` held under, see `read_clock/1`."
  @spec clock_key(atom() | String.t()) :: String.t()
  def clock_key(name), do: @clock_key <> to_string(name)

  @doc """
  Runs each field's `FieldType.validate/2` over `params` and returns a list
  of `{field_atom, {message, vars}}` pairs, the shape of an AshPhoenix.Form's
  `errors` keyword list. Fields whose type module doesn't implement
  `validate/2` (detected via the cached `:custom_validate?` flag) are
  skipped.
  """
  @spec validate_typed_params(list(map()), map(), map()) :: [{atom(), {String.t(), keyword()}}]
  def validate_typed_params(fields, params, state) when is_list(fields) and is_map(params) do
    Enum.reduce(fields, [], fn field, acc ->
      case run_field_validate(read_bounds(field, state), params) do
        {:error, {msg, vars}} -> [{field.name, {msg, vars}} | acc]
        {:error, msg} -> [{field.name, {msg, []}} | acc]
        _ -> acc
      end
    end)
    |> Enum.reverse()
  end

  def validate_typed_params(_fields, _params, _state), do: []

  @doc """
  `errors`, an AshPhoenix.Form's `{field, {message, vars}}` list, with each of `type_errors`, as
  `validate_typed_params/3` lists them, put in.

  A field shows one answer to one problem. When the action already refused the field in a sentence
  of its own, such as `"Use 100 or less: that is the budget."`, that sentence stays and the field
  type's message is left out. Otherwise the field type's message takes the place of the action's
  phrases for the field, such as Ash's `"length must be less than or equal to %{max}"`, so a value
  over a bound is not told twice.
  """
  @spec merge_type_errors(list(), [{atom(), {String.t(), keyword()}}]) :: list()
  def merge_type_errors(errors, type_errors) do
    Enum.reduce(type_errors, errors, fn {field, _message} = type_error, acc ->
      {theirs, others} = Enum.split_with(acc, &match?({^field, _}, &1))

      if Enum.any?(theirs, fn {_field, {message, _vars}} -> own_sentence?(message) end),
        do: acc,
        else: [type_error | others]
    end)
  end

  defp own_sentence?(message) when is_binary(message), do: MishkaGervaz.Errors.sentence?(message)
  defp own_sentence?(_message), do: false

  @doc """
  `field` with its `min`, `max` and `today` read for the form `state` when they are `fn state -> value end`,
  as a field's `visible`, `readonly` and `options` are, so a bound can hold on create and not on
  edit (`fn %{mode: :create} -> DateTime.utc_now(); _state -> nil end`). A value, `nil` (no bound)
  or a function of no arguments is left as it is, for the field type to read.
  """
  @spec read_bounds(map(), map()) :: map()
  def read_bounds(field, state) do
    Enum.reduce([:min, :max, :today], field, fn key, acc ->
      case Map.get(acc, key) do
        bound when is_function(bound, 1) -> Map.put(acc, key, bound.(state))
        _value -> acc
      end
    end)
  end

  defp run_field_validate(field, params) do
    field_name = to_string(field.name)
    type_mod = Map.get(field, :type_module)

    with true <- Map.get(field, :custom_validate?, false),
         {:ok, value} <- Map.fetch(params, field_name),
         false <- is_nil(type_mod) do
      type_mod.validate(value, field)
    else
      _ -> :ok
    end
  end

  defp apply_type_fn(params, field, fun_name, state) do
    field_name = to_string(field.name)
    type_mod = Map.get(field, :type_module)

    with {:ok, value} <- Map.fetch(params, field_name),
         true <- not is_nil(type_mod),
         true <- Map.get(field, callback_flag(fun_name), false) do
      Map.put(params, field_name, apply(type_mod, fun_name, [value, read_options(field, state)]))
    else
      _ -> params
    end
  end

  defp read_options(%{options: options} = field, %{} = state) when is_function(options, 1),
    do: %{field | options: options.(state)}

  defp read_options(field, _state), do: field

  defp callback_flag(:sanitize), do: :custom_sanitize?
  defp callback_flag(:parse_params), do: :custom_parse_params?
  defp callback_flag(:validate), do: :custom_validate?

  @doc false
  @spec sanitize_string(any()) :: any()
  def sanitize_string(value) when is_binary(value) do
    value
    |> MishkaGervaz.Helpers.strip_tags()
    |> String.trim()
  end

  def sanitize_string(value), do: value

  @doc false
  @spec sanitize_list_item(any(), (map() -> map())) :: any()
  def sanitize_list_item(item, _sanitize_params_fn) when is_binary(item),
    do: sanitize_string(item)

  def sanitize_list_item(item, sanitize_params_fn) when is_map(item),
    do: sanitize_params_fn.(item)

  def sanitize_list_item(item, _sanitize_params_fn), do: item

  @doc false
  @spec merge_uploaded_files(
          Phoenix.LiveView.Socket.t(),
          map(),
          map(),
          list(map())
        ) :: {Phoenix.LiveView.Socket.t(), map()}
  def merge_uploaded_files(socket, params, upload_config, []),
    do: {socket, Map.delete(params, upload_param_key(upload_config))}

  def merge_uploaded_files(socket, params, upload_config, uploaded_files),
    do: {socket, Map.put(params, upload_param_key(upload_config), uploaded_files)}

  defp upload_param_key(upload_config), do: to_string(upload_config[:field] || upload_config.name)
end
