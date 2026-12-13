defmodule MishkaGervaz.Form.Web.Events.UploadHandler do
  @moduledoc """
  Handles file upload events.

  ## Overridable Functions

  - `handle_upload/3` - Process completed uploads
  - `cancel_upload/3` - Cancel an in-progress upload

  ## User Override

      defmodule MyApp.Form.UploadHandler do
        use MishkaGervaz.Form.Web.Events.UploadHandler

        def handle_upload(state, upload_key, socket) do
          # Custom upload processing
          super(state, upload_key, socket)
        end
      end

  See `MishkaGervaz.Form.Web.Events`,
  `MishkaGervaz.Form.Web.UploadHelpers`, and the sibling sub-handlers.
  """

  alias MishkaGervaz.Form.Web.State

  @doc false
  @spec resolve_upload_name(map(), atom()) :: atom()
  def resolve_upload_name(%{static: %{id: id}}, upload_key) do
    MishkaGervaz.Form.Web.UploadHelpers.namespaced_upload_name(upload_key, id)
  end

  def resolve_upload_name(_state, upload_key), do: upload_key

  defmacro __using__(_opts) do
    quote do
      alias MishkaGervaz.Form.Web.State

      import MishkaGervaz.Form.Web.Events.UploadHandler, only: [resolve_upload_name: 2]

      @doc """
      Process completed uploads for a given upload key.

      Resolves namespaced upload name, consumes entries, and updates upload state.
      """
      @spec handle_upload(State.t(), atom(), Phoenix.LiveView.Socket.t()) ::
              Phoenix.LiveView.Socket.t()
      def handle_upload(state, upload_key, socket) do
        ns_name = resolve_upload_name(state, upload_key)

        uploaded_files =
          Phoenix.LiveView.consume_uploaded_entries(socket, ns_name, fn %{path: path}, entry ->
            {:ok,
             %{
               path: path,
               client_name:
                 MishkaGervaz.Form.Web.UploadHelpers.safe_client_name(entry.client_name),
               client_type: entry.client_type
             }}
          end)

        upload_state = Map.put(state.upload_state, upload_key, uploaded_files)
        state = State.update(state, upload_state: upload_state, dirty?: true)
        Phoenix.Component.assign(socket, :form_state, state)
      end

      @doc """
      Cancel an in-progress upload entry.

      Resolves namespaced upload name before cancelling. Takes away `state.form_errors`, as a
      change does, so a refusal of the removed file is not left on the form.
      """
      @spec cancel_upload(State.t(), atom(), String.t(), Phoenix.LiveView.Socket.t()) ::
              Phoenix.LiveView.Socket.t()
      def cancel_upload(state, upload_key, ref, socket) do
        ns_name = resolve_upload_name(state, upload_key)
        cancelled = Phoenix.LiveView.cancel_upload(socket, ns_name, ref)

        Phoenix.Component.assign(
          cancelled,
          :form_state,
          State.update(state, form_errors: [])
        )
      end

      defoverridable handle_upload: 3, cancel_upload: 4
    end
  end
end

defmodule MishkaGervaz.Form.Web.Events.UploadHandler.Default do
  @moduledoc false
  use MishkaGervaz.Form.Web.Events.UploadHandler
end
