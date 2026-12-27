defmodule MishkaGervaz.Form.Web.UploadHelpers do
  @moduledoc """
  Shared utility functions for file upload wiring in MishkaGervaz forms.

  Provides helpers to:
  - Build `allow_upload/3` options from DSL config
  - Generate namespaced upload names to avoid collisions
  - Parse accept strings
  - Check if a form config has uploads

  See `MishkaGervaz.Form.Web.Live` (calls `build_allow_upload_opts/2` +
  `namespaced_upload_name/2` at mount), `MishkaGervaz.Form.Web.Events.UploadHandler`
  (uses `namespaced_upload_name/2` for `consume_uploaded_entries`),
  `MishkaGervaz.Form.Templates.Standard` (uses `find_upload_for_field/2` +
  `upload_error_to_string/1`), and `MishkaGervaz.Form.Entities.Upload`.
  """

  use MishkaGervaz.Messages

  @doc """
  Parse an accept string into a list of MIME types / extensions.

  Returns `:any` if nil, or a list of trimmed parts.

  ## Examples

      iex> parse_accept(nil)
      :any

      iex> parse_accept("image/*,.pdf")
      ["image/*", ".pdf"]
  """
  @spec parse_accept(String.t() | list(String.t()) | nil) :: :any | list(String.t())
  def parse_accept(nil), do: :any
  def parse_accept(accept) when is_list(accept), do: accept

  def parse_accept(accept) when is_binary(accept) do
    accept
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  @doc """
  Build keyword options for `Phoenix.LiveView.allow_upload/3` from a DSL upload config map.

  `:accept` is always given, as `allow_upload/3` requires it: an upload that names no `accept`
  takes a file of any type (`:any`).

  ## Examples

      iex> build_allow_upload_opts(%{accept: "image/*", max_entries: 3, max_file_size: 10_000_000, auto_upload: true}, "my-form")
      [accept: ~w(image/*), max_entries: 3, max_file_size: 10_000_000, auto_upload: true]

      iex> build_allow_upload_opts(%{}, "my-form")
      [accept: :any, max_entries: 1, max_file_size: 8_000_000, auto_upload: false]
  """
  @spec build_allow_upload_opts(map(), String.t()) :: keyword()
  def build_allow_upload_opts(upload_config, _component_id) do
    [
      accept: parse_accept(upload_config[:accept]),
      max_entries: upload_config[:max_entries] || 1,
      max_file_size: upload_config[:max_file_size] || 8_000_000,
      auto_upload: upload_config[:auto_upload] || false
    ]
    |> maybe_put_opt(:chunk_size, upload_config[:chunk_size])
    |> maybe_put_opt(:chunk_timeout, upload_config[:chunk_timeout])
    |> maybe_put_opt(:external, upload_config[:external])
    |> maybe_put_opt(:writer, upload_config[:writer])
  end

  @doc """
  Generate a namespaced upload name unique per component instance.

  This avoids collisions when multiple form components are on the same page.

  ## Examples

      iex> namespaced_upload_name(:avatar, "post-form")
      :avatar_post_form
  """
  @spec namespaced_upload_name(atom(), String.t()) :: atom()
  def namespaced_upload_name(upload_name, component_id) do
    safe_id =
      component_id
      |> to_string()
      |> String.replace(~r/[^a-zA-Z0-9_]/, "_")

    String.to_atom("#{upload_name}_#{safe_id}")
  end

  @doc """
  Whether a file the reader chose waits in one of the form's uploads: `assigns` (a socket's)
  holds an entry of it, sent or on its way. Such a form holds a change no value shows yet. A file
  the browser's own check refused (too large, of a type the upload does not take) and one that was
  taken off wait for nothing: no save takes them.
  """
  @spec pending?(map(), map()) :: boolean()
  def pending?(%{static: %{uploads: [_ | _] = uploads, id: id}}, assigns) do
    held = assigns[:uploads] || %{}

    Enum.any?(uploads, fn upload_config ->
      case held[namespaced_upload_name(upload_config.name, id)] do
        %{entries: entries} -> Enum.any?(entries, &match?(%{valid?: true, cancelled?: false}, &1))
        _not_allowed -> false
      end
    end)
  end

  def pending?(_state, _assigns), do: false

  @doc """
  Check if a Static config struct has any uploads configured.
  """
  @spec has_uploads?(map()) :: boolean()
  def has_uploads?(%{uploads: uploads}) when is_list(uploads) and uploads != [], do: true
  def has_uploads?(_), do: false

  @doc """
  Find the upload config for a given field name.

  Matches by `field` first, then by `name`.
  """
  @spec find_upload_for_field(map(), atom()) :: map() | nil
  def find_upload_for_field(%{uploads: uploads}, field_name) when is_list(uploads) do
    Enum.find(uploads, fn u -> u[:field] == field_name end) ||
      Enum.find(uploads, fn u -> u[:name] == field_name end)
  end

  def find_upload_for_field(_, _), do: nil

  @doc """
  Why a save cannot take each upload's files yet, by the upload's field: a file still on its way,
  or one the upload refused (too large, of a type it does not take, one too many). An upload whose
  files are all in, or that holds none, is left out, so an empty map means the save can go on.

  A file LiveView has not finished cannot be consumed, so the save is refused with this message
  under the field instead.
  """
  @spec unfinished_uploads(Phoenix.LiveView.Socket.t(), map()) :: %{atom() => [String.t()]}
  def unfinished_uploads(
        %{assigns: %{uploads: %{} = uploads}},
        %{static: %{uploads: [_ | _] = configs, id: id}}
      ) do
    for config <- configs,
        %{entries: entries} <- [Map.get(uploads, namespaced_upload_name(config.name, id))],
        [entry | _] <- [Enum.reject(entries, & &1.done?)],
        into: %{},
        do: {config[:field] || config.name, [unfinished_message(entry)]}
  end

  def unfinished_uploads(_socket, _state), do: %{}

  defp unfinished_message(%{valid?: true}),
    do: dgettext("mishka_gervaz", "Wait for the file to finish uploading, then save again.")

  defp unfinished_message(_refused),
    do: dgettext("mishka_gervaz", "Remove the file that cannot be uploaded, then save again.")

  @doc """
  A new path in the system's temp folder for a copy of an uploaded file.

  The name is random and never takes anything from the client, so a client name such as
  `"../../etc/passwd"` can neither leave the temp folder nor make the copy fail.
  """
  @spec temp_upload_path() :: String.t()
  def temp_upload_path do
    token = Base.url_encode64(:crypto.strong_rand_bytes(18), padding: false)
    Path.join(System.tmp_dir!(), "gervaz_upload_#{token}")
  end

  @doc """
  The client's file name made safe to hand to an action as plain data.

  Keeps only the part after the last `/` or `\\`, takes out control characters and the
  characters that turn text direction around, and falls back to `"file"` when nothing is left.

  ## Examples

      iex> safe_client_name("../../etc/passwd")
      "passwd"

      iex> safe_client_name("docs\\\\readme.txt")
      "readme.txt"

      iex> safe_client_name("line\\nbreak.txt")
      "linebreak.txt"

      iex> safe_client_name("..")
      "file"
  """
  @spec safe_client_name(String.t() | nil) :: String.t()
  def safe_client_name(name) when is_binary(name) do
    last_part =
      name
      |> String.replace_invalid()
      |> String.split(["/", "\\"])
      |> List.last()
      |> String.replace(~r/[\p{Cc}\x{202A}-\x{202E}\x{2066}-\x{2069}]/u, "")
      |> String.trim()

    named_file(last_part)
  end

  def safe_client_name(_name), do: "file"

  defp named_file(name) when name in ["", ".", ".."], do: "file"
  defp named_file(name), do: name

  @doc """
  Convert an upload error atom to a human-readable string.
  """
  @spec upload_error_to_string(atom()) :: String.t()
  def upload_error_to_string(:too_large), do: dgettext("mishka_gervaz", "File is too large")
  def upload_error_to_string(:too_many_files), do: dgettext("mishka_gervaz", "Too many files")

  def upload_error_to_string(:not_accepted),
    do: dgettext("mishka_gervaz", "File type not accepted")

  def upload_error_to_string(:external_client_failure),
    do: dgettext("mishka_gervaz", "Upload failed")

  def upload_error_to_string(error),
    do: dgettext("mishka_gervaz", "Upload error: %{error}", error: inspect(error))

  @doc """
  Convert an upload error atom to a human-readable string that names the upload's own limit.

  `:too_many_files` says how many files the upload takes, from its `max_entries`, and
  `:not_accepted` which types, from its `accept`, a whole group such as `audio/*` in words ("any
  audio file"); every other error reads as
  `upload_error_to_string/1` puts it.
  """
  @spec upload_error_to_string(atom(), map()) :: String.t()
  def upload_error_to_string(:too_many_files, upload_config) when is_map(upload_config) do
    dngettext(
      "mishka_gervaz",
      "You can add one file",
      "You can add up to %{count} files",
      upload_config[:max_entries] || 1
    )
  end

  def upload_error_to_string(:not_accepted, %{accept: accept})
      when (is_binary(accept) and accept != "") or (is_list(accept) and accept != []) do
    types =
      accept
      |> List.wrap()
      |> Enum.flat_map(&String.split(&1, ",", trim: true))
      |> Enum.map_join(", ", &(&1 |> String.trim() |> accepted_type()))

    dgettext("mishka_gervaz", "File type not accepted. It takes: %{types}", types: types)
  end

  def upload_error_to_string(error, _upload_config), do: upload_error_to_string(error)

  defp accepted_type("image/*"), do: dgettext("mishka_gervaz", "any image")
  defp accepted_type("audio/*"), do: dgettext("mishka_gervaz", "any audio file")
  defp accepted_type("video/*"), do: dgettext("mishka_gervaz", "any video")
  defp accepted_type(type), do: String.trim_trailing(type, "/*")

  defp maybe_put_opt(opts, _key, nil), do: opts
  defp maybe_put_opt(opts, key, value), do: Keyword.put(opts, key, value)
end
