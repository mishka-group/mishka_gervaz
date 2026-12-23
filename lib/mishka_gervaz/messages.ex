defmodule MishkaGervaz.Messages do
  @moduledoc """
  Provides Gettext macros with configurable backend support.

  This module allows using Gettext macros while supporting a configurable
  backend through the `:gettext_backend` option or application config.

  ## Configuration

  ### Option 1: Pass backend directly (recommended for gettext extraction)

      defmodule MyModule do
        use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

        def my_function do
          dgettext("mishka_gervaz", "Load More")
        end
      end

  ### Option 2: Use application config (for runtime switching)

      config :mishka_gervaz, :gettext_backend, MyAppWeb.Gettext

  ### Inside Mishka CMS: nothing to configure

  With no `:gettext_backend` of its own, MishkaGervaz follows Mishka CMS: when the site names its
  catalog with `config :mishka_cms_core, :gettext_backend, MyAppWeb.Gettext`, every MishkaGervaz
  word goes through `MishkaCmsCore.Gettext`, which reads that catalog. The backend is the first of:

    1. `config :mishka_gervaz, :gettext_backend`;
    2. `MishkaCmsCore.Gettext`, when `config :mishka_cms_core, :gettext_backend` is set;
    3. `MishkaGervaz.Gettext`.

  Then:

      defmodule MyModule do
        use MishkaGervaz.Messages

        def my_function do
          dgettext("mishka_gervaz", "Load More")
        end
      end

  ## Translation Domain

  All MishkaGervaz translations use the `mishka_gervaz` domain, except the messages a form field
  type refuses a value with, which use the `errors` domain. Translation files should be placed at:

      priv/gettext/LOCALE/LC_MESSAGES/mishka_gervaz.po
      priv/gettext/LOCALE/LC_MESSAGES/errors.po

  ## Strings from the DSL

  Every string a resource's `mishka_gervaz` DSL holds is translated when it is drawn, through
  `translate_text/1`: labels, placeholders, prompts, `{label, value}` option labels, confirm
  messages, empty and error states, notices, headers and footers. A function value is called as
  it is and is not translated again. Mark a string with `dgettext_noop("mishka_gervaz", "...")` so
  `mix gettext.extract` finds it.

  ## Work in another process

  A new process has no Gettext locale of its own. Run work whose result holds words through
  `start_async/4`, `assign_async/4` or `in_caller_locale/1` so it is translated in the locale of
  the process that started it.

  The same three carry the value of each process dictionary key registered with
  `carry_process_keys/1`, so work that reads what its caller put in the process dictionary — the
  tenant a page renders for, say — reads it in the other process too. None is registered by
  default.

  State a library keeps behind its own API, such as Localize's locale, is carried by a wrapper
  registered with `carry_wrapper/2`: the caller's value is read with the library's getter, and the
  work runs inside the library's own `with_*` function. None is registered by default.

  """

  @doc """
  Injects Gettext macros into the using module.

  ## Options

  - `:backend` - The Gettext backend module to use. If not provided, the backend
    `backend_for/2` picks from the config when MishkaGervaz is compiled.

  ## Usage

      # With explicit backend (recommended for extraction)
      use MishkaGervaz.Messages, backend: MyApp.Gettext

      # With config-based backend
      use MishkaGervaz.Messages
  """
  require Phoenix.LiveView

  @default_backend (case {Application.compile_env(:mishka_gervaz, :gettext_backend),
                          Application.compile_env(:mishka_cms_core, :gettext_backend)} do
                      {nil, nil} -> MishkaGervaz.Gettext
                      {nil, _site} -> MishkaCmsCore.Gettext
                      {own, _site} -> own
                    end)

  @carried {__MODULE__, :carried_process_keys}
  @wrappers {__MODULE__, :carried_wrappers}
  @unset {__MODULE__, :unset}
  @reads {__MODULE__, :reads}

  defmacro __using__(opts) do
    default = @default_backend
    backend = Keyword.get(opts, :backend, default)

    quote do
      use Gettext, backend: unquote(backend)
    end
  end

  @doc """
  The Gettext backend MishkaGervaz translates through at runtime, picked by `backend_for/2` from
  `config :mishka_gervaz, :gettext_backend` and `config :mishka_cms_core, :gettext_backend`.
  """
  @spec gettext_backend() :: module()
  def gettext_backend do
    backend_for(
      Application.get_env(:mishka_gervaz, :gettext_backend),
      Application.get_env(:mishka_cms_core, :gettext_backend)
    )
  end

  @doc """
  Picks the backend from MishkaGervaz's own `:gettext_backend` and the site catalog Mishka CMS
  names: MishkaGervaz's own when it is set, else `MishkaCmsCore.Gettext` when Mishka CMS names one,
  else `MishkaGervaz.Gettext`.

  ## Examples

      iex> MishkaGervaz.Messages.backend_for(MyApp.Gettext, MySite.Gettext)
      MyApp.Gettext

      iex> MishkaGervaz.Messages.backend_for(nil, MySite.Gettext)
      MishkaCmsCore.Gettext

      iex> MishkaGervaz.Messages.backend_for(nil, nil)
      MishkaGervaz.Gettext
  """
  @spec backend_for(module() | nil, module() | nil) :: module()
  def backend_for(nil, nil), do: MishkaGervaz.Gettext
  def backend_for(nil, _site), do: MishkaCmsCore.Gettext
  def backend_for(own, _site), do: own

  @doc """
  Translates a string a resource declared in its `mishka_gervaz` DSL, in the locale of the process
  that draws it.

  A binary is looked up in the `mishka_gervaz` domain of `gettext_backend/0`: the translation when
  the current locale has one, the string itself otherwise. `nil` and every other value are
  returned unchanged, so a function or a number a DSL option held passes through.

  A DSL string is a Gettext message, so its placeholders are Gettext's: `%{count}` is filled from
  `bindings` (`translate_text/2`), and one with no binding is kept as written. A backend whose
  catalogue reads MessageFormat 2, as Mishka CMS's does, reads `%{count}` as the variable
  `{$count}`; there a literal brace is written `\\{` and `\\}`.

  A resource marks a string only its DSL holds with `dgettext_noop("mishka_gervaz", "...")`, which
  returns the English string; MishkaGervaz translates it each time it is drawn.

      label dgettext_noop("mishka_gervaz", "Heading")

  ## Examples

      iex> MishkaGervaz.Messages.translate_text("No translation for this")
      "No translation for this"

      iex> MishkaGervaz.Messages.translate_text(nil)
      nil
  """
  @spec translate_text(term()) :: term()
  def translate_text(text), do: translate_text(text, %{})

  @doc """
  `translate_text/1` with the values of its placeholders: `bindings` fill each `%{name}` of the
  translation. A placeholder `bindings` holds no value for is kept as written.

  ## Examples

      iex> MishkaGervaz.Messages.translate_text("Page %{page} of %{total}", page: 2, total: 5)
      "Page 2 of 5"

      iex> MishkaGervaz.Messages.translate_text("Delete %{count} posts?", %{})
      "Delete %{count} posts?"
  """
  @spec translate_text(term(), keyword() | map()) :: term()
  def translate_text("", _bindings), do: ""

  def translate_text(text, bindings) when is_binary(text) do
    backend = gettext_backend()
    locale = Gettext.get_locale(backend)

    case backend.lgettext(locale, "mishka_gervaz", nil, text, Map.new(bindings)) do
      {:ok, translated} -> translated
      {:default, default} -> default
      {:missing_bindings, incomplete, _missing} -> incomplete
    end
  end

  def translate_text(other, _bindings), do: other

  @doc """
  Registers process dictionary keys whose values `in_caller_locale/1`, `start_async/4` and
  `assign_async/4` carry into the work they start, beside the Gettext locales.

  Call it when the application starts, with the keys its own functions read with `Process.get/1`.
  Registering a key again changes nothing. A key the calling process holds no value for is not
  carried, so the other process reads it as unset too.

  ## Examples

      MishkaGervaz.Messages.carry_process_keys([{MyApp.Tenant, :current}])

      Process.put({MyApp.Tenant, :current}, "acme")

      Task.async(MishkaGervaz.Messages.in_caller_locale(fn -> Process.get({MyApp.Tenant, :current}) end))
      |> Task.await()
      #=> "acme"
  """
  @spec carry_process_keys([term()]) :: :ok
  def carry_process_keys(keys) when is_list(keys) do
    registered = carried_process_keys()

    case Enum.uniq(registered ++ keys) do
      ^registered -> :ok
      updated -> :persistent_term.put(@carried, updated)
    end
  end

  @doc """
  The process dictionary keys `carry_process_keys/1` registered, in the order they were first
  registered.
  """
  @spec carried_process_keys() :: [term()]
  def carried_process_keys, do: :persistent_term.get(@carried, [])

  @doc """
  Registers a wrapper that `in_caller_locale/1`, `start_async/4` and `assign_async/4` run the work
  they start inside, for state a library keeps behind its own API rather than a key it names.

  `read` is called in the calling process when the work is wrapped, and `wrap` in the other process
  with what `read` returned and the work, which it must call and whose result it returns. Call it
  when the application starts, with remote captures so registering it again changes nothing.

  ## Examples

      MishkaGervaz.Messages.carry_wrapper(&Localize.get_locale/0, &Localize.with_locale/2)

      Localize.put_locale("ar")

      Task.async(MishkaGervaz.Messages.in_caller_locale(fn -> Localize.get_locale() end))
      |> Task.await()
      #=> the "ar" tag
  """
  @spec carry_wrapper((-> state), (state, (-> result) -> result)) :: :ok
        when state: term(), result: term()
  def carry_wrapper(read, wrap) when is_function(read, 0) and is_function(wrap, 2) do
    registered = carried_wrappers()

    case Enum.uniq(registered ++ [{read, wrap}]) do
      ^registered -> :ok
      updated -> :persistent_term.put(@wrappers, updated)
    end
  end

  @doc """
  The wrappers `carry_wrapper/2` registered, as `{read, wrap}` pairs in the order they were first
  registered.
  """
  @spec carried_wrappers() :: [{(-> term()), (term(), (-> term()) -> term())}]
  def carried_wrappers, do: :persistent_term.get(@wrappers, [])

  @doc """
  Wraps `fun`, of arity 0 or 1, to run in the Gettext locales of the process that calls this, with
  the values it holds for the keys `carry_process_keys/1` registered and inside each wrapper
  `carry_wrapper/2` registered.

  Give the wrapped function to the work another process runs, such as `Task.async/1` or
  `Task.async_stream/3`: a new process starts with no locale of its own, so words it translates are
  otherwise in the default locale. The locale set with `Gettext.put_locale/1` and each one set with
  `Gettext.put_locale/2` are carried. Both are read when `fun` is wrapped.

  ## Examples

      Gettext.put_locale(MyApp.Gettext, "ar")

      Task.async(MishkaGervaz.Messages.in_caller_locale(fn -> Gettext.get_locale(MyApp.Gettext) end))
      |> Task.await()
      #=> "ar"
  """
  @spec in_caller_locale((-> result) | (arg -> result)) :: (-> result) | (arg -> result)
        when result: term(), arg: term()
  def in_caller_locale(fun) when is_function(fun, 0) do
    locales = caller_locales()
    values = caller_values()
    wrappers = caller_wrappers()

    fn ->
      put_locales(locales)
      put_values(values)
      wrapped(wrappers, fun)
    end
  end

  def in_caller_locale(fun) when is_function(fun, 1) do
    locales = caller_locales()
    values = caller_values()
    wrappers = caller_wrappers()

    fn arg ->
      put_locales(locales)
      put_values(values)
      wrapped(wrappers, fn -> fun.(arg) end)
    end
  end

  @doc """
  `Phoenix.LiveView.start_async/4`, with `fun` run in the caller's Gettext locales and with its
  values for the keys `carry_process_keys/1` registered, inside the wrappers `carry_wrapper/2`
  registered (`in_caller_locale/1`).

  Use it in place of `Phoenix.LiveView.start_async/4` wherever the result holds words a person
  reads.
  """
  @spec start_async(Phoenix.LiveView.Socket.t(), term(), (-> term()), keyword()) ::
          Phoenix.LiveView.Socket.t()
  def start_async(socket, name, fun, opts \\ []) when is_function(fun, 0) do
    Phoenix.LiveView.start_async(socket, name, in_caller_locale(fun), opts)
  end

  @doc """
  `start_async/4` for a read of the database: it is never cut off, neither by a newer ask of the same
  read (a search typed letter by letter, a filter changed twice, a table refreshed by two changes)
  nor by the end of what asked for it.

  A second ask while `name` runs is kept (the newest one only) and started when the running read
  answers; that answer is stale and `read_answered/2` says so, so only the newest read is drawn. The
  LiveView or component's `handle_async/3` calls `read_answered/2` first.

  LiveView stops the tasks of a component that leaves the page, and those of a page that closes. A
  task stopped in the middle of a query takes its database connection down with it: the pool opens a
  new one, and a test's shared Ecto sandbox ends for the rest of the test
  (`DBConnection.OwnershipError`). The task of a read therefore traps exits: it ends its queries, gives
  the connection back, and its answer goes nowhere. A query nobody
  waits for is so run and not cancelled; the repo's `:timeout` still bounds it.
  """
  @spec start_read(Phoenix.LiveView.Socket.t(), term(), (-> term())) ::
          Phoenix.LiveView.Socket.t()
  def start_read(socket, name, fun) when is_function(fun, 0) do
    reads = Map.get(socket.private, @reads, %{})

    case reads do
      %{^name => _queued} ->
        Phoenix.LiveView.put_private(socket, @reads, Map.put(reads, name, fun))

      _idle ->
        socket
        |> Phoenix.LiveView.put_private(@reads, Map.put(reads, name, nil))
        |> start_async(name, whole(fun))
    end
  end

  @doc """
  Called first in `handle_async/3` with the answering read's `name`: `{:fresh, socket}` for the
  newest read, to be drawn, or `{:stale, socket}` for one a newer ask replaced, which has just been
  started (`start_read/3`); drop the stale answer. A name never started with `start_read/3` is
  always fresh.
  """
  @spec read_answered(Phoenix.LiveView.Socket.t(), term()) ::
          {:fresh | :stale, Phoenix.LiveView.Socket.t()}
  def read_answered(socket, name) do
    reads = Map.get(socket.private, @reads, %{})

    case Map.fetch(reads, name) do
      {:ok, nil} ->
        {:fresh, Phoenix.LiveView.put_private(socket, @reads, Map.delete(reads, name))}

      {:ok, newer} ->
        {:stale,
         socket
         |> Phoenix.LiveView.put_private(@reads, Map.put(reads, name, nil))
         |> start_async(name, whole(newer))}

      :error ->
        {:fresh, socket}
    end
  end

  @spec whole((-> result)) :: (-> result) when result: term()
  defp whole(read) do
    fn ->
      Process.flag(:trap_exit, true)
      read.()
    end
  end

  @doc """
  `Phoenix.LiveView.assign_async/4`, with `fun` run in the caller's Gettext locales and with its
  values for the keys `carry_process_keys/1` registered, inside the wrappers `carry_wrapper/2`
  registered (`in_caller_locale/1`).
  """
  @spec assign_async(
          Phoenix.LiveView.Socket.t(),
          atom() | [atom()],
          (-> {:ok, map()} | {:error, term()}),
          keyword()
        ) :: Phoenix.LiveView.Socket.t()
  def assign_async(socket, keys, fun, opts \\ []) when is_function(fun, 0) do
    Phoenix.LiveView.assign_async(socket, keys, in_caller_locale(fun), opts)
  end

  defp caller_locales do
    for {key, locale} <- Process.get(), is_binary(locale), gettext_key?(key), do: {key, locale}
  end

  defp gettext_key?(Gettext), do: true

  defp gettext_key?(key) when is_atom(key) do
    Code.ensure_loaded?(key) and function_exported?(key, :__gettext__, 1)
  end

  defp gettext_key?(_key), do: false

  defp put_locales(locales) do
    Enum.each(locales, fn
      {Gettext, locale} -> Gettext.put_locale(locale)
      {backend, locale} -> Gettext.put_locale(backend, locale)
    end)
  end

  # Each registered key the calling process holds a value for, with that value.
  defp caller_values do
    for key <- carried_process_keys(),
        value = Process.get(key, @unset),
        value != @unset,
        do: {key, value}
  end

  defp put_values(values), do: Enum.each(values, fn {key, value} -> Process.put(key, value) end)

  defp caller_wrappers, do: Enum.map(carried_wrappers(), fn {read, wrap} -> {wrap, read.()} end)

  defp wrapped(wrappers, fun) do
    wrappers
    |> Enum.reduce(fun, fn {wrap, state}, inner -> fn -> wrap.(state, inner) end end)
    |> then(& &1.())
  end
end
