defmodule MishkaGervaz.Toast do
  @moduledoc """
  Short notes a LiveView page shows at the bottom of the screen after something happened, "Order
  refunded.", each in a tone, with an optional Undo and an optional link, drawn by the UI adapter's
  `toast/1`. They leave by themselves: the page's own process takes each one away when its time is
  up, with a timer message, so nothing in them is JavaScript.

  A page puts the hook that keeps them on its socket once, and draws them:

      def mount(_params, _session, socket), do: {:ok, MishkaGervaz.Toast.attach(socket)}

      def render(assigns) do
        ~H\"\"\"
        ...
        <MishkaGervaz.Toast.toasts toasts={@gervaz_toasts} ui={MyAppWeb.UIAdapter} />
        \"\"\"
      end

  Then pushes one where something happened:

      MishkaGervaz.Toast.push(socket, :ok, "Order refunded.",
        navigate: "/admin/refunds",
        link_label: "See refunds"
      )

      MishkaGervaz.Toast.push(socket, :info, "Product deleted.", undo: {:restore, product.id})

  A LiveComponent of the page, which runs in the page's process, sends one with `send_toast/3`.
  An Undo takes its toast away and sends the page `{:toast_undo, undo}`, where `undo` is the term
  the push gave; the page's `handle_info/2` does what it stands for.

  The toasts are kept in the socket's `:gervaz_toasts` assign, the newest last, at most four. A
  toast with the same words as one already shown takes its place, so a button pressed twice shows
  its sentence once, with its time starting again. A toast with an Undo takes the place of an
  earlier one with an Undo: only the newest change is offered back, so Undo toasts never stack. A
  toast stays 5 seconds, 8 with a link and 20 with an Undo, so there is time to read it and to
  reach the button; `ms:` sets its own time.

  F8 moves the focus to the first button of the toasts from anywhere on the page, so a keyboard
  reaches an Undo without passing every control before it. When the toast that has the focus leaves,
  the focus goes back to where it was before.

  A toast with an action, an Undo or a link, is never taken away under the person's hand: while
  the pointer is on it or focus is in one of its buttons its time does not run out, and when they
  leave its time starts again, whole. The browser says so with the small `.Hold` hook on the
  toast's wrapper (LiveView has no binding for the pointer coming and going), which sends
  `"gervaz_toast_hold"` and `"gervaz_toast_release"`. The hook lets go when the tab is hidden or
  the window loses focus, since no pointer can be on the toast then, so a toast in a background tab
  leaves on time. A hold lasts at most 30 seconds, so a pointer that never leaves (a touch screen,
  a pointer resting where the toast appeared) cannot keep it for ever. Each timer carries the
  toast's round, which every hold and release moves on, so a timer started before them never takes
  it away. A toast with no action keeps its time.
  """

  use Phoenix.Component
  use MishkaGervaz.Messages

  import MishkaGervaz.Helpers, only: [dynamic_component: 1]

  alias Phoenix.LiveView.JS

  @max 4
  @hold_ms 30_000
  @key "F8"

  # The `.Hold` hook below by its full name: a colocated hook is named after its module, and only a
  # literal `phx-hook=".Hold"` is spelled out by the compiler, not one chosen per toast.
  @hold "#{inspect(__MODULE__)}.Hold"
  @tones [:ok, :info, :warn, :error]

  @typedoc "A toast as the page keeps it."
  @type t :: %{
          id: pos_integer(),
          tone: :ok | :info | :warn | :error,
          text: String.t(),
          undo: term(),
          undo_label: String.t() | nil,
          navigate: String.t() | nil,
          href: String.t() | nil,
          link_label: String.t() | nil,
          ms: non_neg_integer(),
          round: non_neg_integer(),
          held?: boolean()
        }

  @doc """
  Puts the hook that keeps the page's toasts on its socket, and starts their list (the
  `:gervaz_toasts` assign). The hook takes a toast away when its time is up or its Close is
  pressed, answers its Undo by sending the page `{:toast_undo, undo}`, and shows a toast a
  component sent with `send_toast/3`. Run it once, in the page's `mount/3`.
  """
  @spec attach(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def attach(socket) do
    socket
    |> assign(:gervaz_toasts, list(socket))
    |> Phoenix.LiveView.attach_hook(:gervaz_toasts, :handle_info, &heard/2)
    |> Phoenix.LiveView.attach_hook(:gervaz_toasts, :handle_event, &pressed/3)
  end

  @doc """
  Shows a toast in `tone` (`:ok`, `:info`, `:warn`, `:error`) saying `text`. A toast already shown
  with the same `text` is taken away first, so the same sentence never stacks.

  ## Options
    * `:undo` - what its Undo button stands for, any term; no button without it. The page is sent
      `{:toast_undo, undo}` when it is pressed
    * `:undo_label` - the button's words (default "Undo")
    * `:navigate` - a path inside the app the toast links to
    * `:href` - a plain address it links to instead, such as a file to download
    * `:link_label` - the link's words (default "Open")
    * `:ms` - how long it stays, in milliseconds (default 5000, 8000 with a link, 20000 with an
      Undo)
  """
  @spec push(Phoenix.LiveView.Socket.t(), atom(), String.t(), keyword()) ::
          Phoenix.LiveView.Socket.t()
  def push(socket, tone, text, opts \\ []) do
    toast = new(tone, text, opts)
    expire_later(socket, toast, toast.ms)

    kept = Enum.reject(list(socket), &replaced_by?(&1, toast))
    assign(socket, :gervaz_toasts, Enum.take(kept ++ [toast], -@max))
  end

  defp replaced_by?(%{text: text}, %{text: text}), do: true
  defp replaced_by?(%{undo_label: old}, %{undo_label: new}), do: is_binary(old) and is_binary(new)

  defp expire_later(socket, toast, ms) do
    if Phoenix.LiveView.connected?(socket),
      do: Process.send_after(self(), {:gervaz_toast_expire, toast.id, toast.round}, ms)
  end

  @doc """
  Sends the page a toast from a LiveComponent, which runs in the page's process; `attach/1`'s
  hook shows it as `push/4` would. Takes `push/4`'s arguments.
  """
  @spec send_toast(atom(), String.t(), keyword()) ::
          {:gervaz_toast, atom(), String.t(), keyword()}
  def send_toast(tone, text, opts \\ []), do: send(self(), {:gervaz_toast, tone, text, opts})

  @doc "Takes the toast `id` away."
  @spec dismiss(Phoenix.LiveView.Socket.t(), pos_integer()) :: Phoenix.LiveView.Socket.t()
  def dismiss(socket, id),
    do: assign(socket, :gervaz_toasts, Enum.reject(list(socket), &(&1.id == id)))

  @doc """
  Draws the page's toasts in a polite live region at the bottom of the screen, at its end side
  (above the bottom edge on a phone), each with the UI adapter's `toast/1`. The container is the
  one live region: a toast inside it is not a region of its own, so a screen reader reads it once.

  While a drawer or a bottom sheet of `MishkaGervaz.UIAdapters.Tailwind` is open (its `<body>`
  carries `data-gervaz-panel`), the toasts rise to 108px from the bottom, above the panel's foot
  and the submit row of a gervaz form in it (71px and 95px tall from the bottom edge), so a toast
  never covers the panel's buttons. A window in the middle of the screen has its buttons at its end
  side, as high or low as its content makes it, so while one is open the toasts stand in the other
  corner, at the start side. Below 640px it is a bottom sheet, and lifts them as one.

  ## Attributes
    * `:toasts` - the toasts, the page's `@gervaz_toasts`
    * `:ui` - the UI adapter module (default `MishkaGervaz.UIAdapters.Tailwind`)
    * `:id` - the region's id (default `"gervaz-toasts"`); each toast is `"<id>-<toast id>"`
  """
  attr :toasts, :list, default: []
  attr :ui, :atom, default: MishkaGervaz.UIAdapters.Tailwind
  attr :id, :string, default: "gervaz-toasts"

  @spec toasts(map()) :: Phoenix.LiveView.Rendered.t()
  def toasts(assigns) do
    assigns = assign(assigns, :key, @key)

    ~H"""
    <div
      id={@id}
      role="region"
      aria-label={dgettext("mishka_gervaz", "Notifications")}
      aria-keyshortcuts={@key}
      phx-window-keydown={JS.focus_first(to: "#" <> @id)}
      phx-key={@key}
      aria-live="polite"
      class={[
        "pointer-events-none fixed bottom-6 end-6 z-[70] flex flex-col items-end gap-2 max-[640px]:bottom-4 max-[640px]:start-3 max-[640px]:end-3",
        "[body[data-gervaz-panel=drawer]_&]:bottom-[108px] [body[data-gervaz-panel=sheet]_&]:bottom-[108px] max-[640px]:[body[data-gervaz-panel=window]_&]:bottom-[108px]",
        "min-[641px]:[body[data-gervaz-panel=window]_&]:start-6 min-[641px]:[body[data-gervaz-panel=window]_&]:end-auto min-[641px]:[body[data-gervaz-panel=window]_&]:items-start"
      ]}
    >
      <div
        :for={toast <- @toasts || []}
        id={"#{@id}-#{toast.id}-hold"}
        data-toast-id={toast.id}
        phx-hook={action?(toast) && hold_hook()}
        class="pointer-events-auto flex max-w-full justify-end max-[640px]:w-full"
      >
        <.dynamic_component
          module={@ui}
          function={:toast}
          id={"#{@id}-#{toast.id}"}
          toast_id={toast.id}
          tone={toast.tone}
          text={toast.text}
          undo_label={toast.undo_label}
          navigate={toast.navigate}
          href={toast.href}
          link_label={toast.link_label}
        />
      </div>
    </div>
    <script :type={Phoenix.LiveView.ColocatedHook} name=".Hold">
      export default {
        mounted() {
          this.inside = new Set();
          const id = () => this.el.dataset.toastId;
          this.pushEvent("gervaz_toast_drawn", { id: id() });
          const hold = (why) => {
            if (document.hidden) return;
            if (this.inside.size === 0) this.pushEvent("gervaz_toast_hold", { id: id() });
            this.inside.add(why);
          };
          const release = (why) => {
            if (!this.inside.delete(why) || this.inside.size > 0) return;
            this.pushEvent("gervaz_toast_release", { id: id() });
          };
          this.letGo = () => {
            if (this.inside.size === 0) return;
            this.inside.clear();
            this.pushEvent("gervaz_toast_release", { id: id() });
          };
          this.onVisibility = () => document.hidden && this.letGo();
          document.addEventListener("visibilitychange", this.onVisibility);
          window.addEventListener("blur", this.letGo);
          this.el.addEventListener("mouseenter", () => hold("pointer"));
          this.el.addEventListener("mouseleave", () => release("pointer"));
          this.el.addEventListener("focusin", (e) => {
            if (e.relatedTarget && !this.el.contains(e.relatedTarget)) this.from = e.relatedTarget;
            hold("focus");
          });
          this.el.addEventListener("focusout", (e) => {
            if (this.el.contains(e.relatedTarget)) return;
            if (e.relatedTarget) this.from = null;
            release("focus");
          });
        },
        destroyed() {
          document.removeEventListener("visibilitychange", this.onVisibility);
          window.removeEventListener("blur", this.letGo);
          if (this.from?.isConnected && document.activeElement === document.body) this.from.focus();
        }
      };
    </script>
    """
  end

  defp action?(%{undo_label: undo, link_label: link}), do: is_binary(undo) or is_binary(link)

  defp hold_hook, do: @hold

  defp new(tone, text, opts) do
    link? = is_binary(opts[:navigate]) or is_binary(opts[:href])

    %{
      id: System.unique_integer([:positive, :monotonic]),
      tone: tone(tone),
      text: text,
      undo: opts[:undo],
      undo_label:
        if(Keyword.has_key?(opts, :undo),
          do: opts[:undo_label] || dgettext("mishka_gervaz", "Undo")
        ),
      navigate: opts[:navigate],
      href: opts[:href],
      link_label: if(link?, do: opts[:link_label] || dgettext("mishka_gervaz", "Open")),
      round: 0,
      held?: false
    }
    |> then(&Map.put(&1, :ms, opts[:ms] || ms(&1)))
  end

  defp tone(tone) when tone in @tones, do: tone
  defp tone(:success), do: :ok
  defp tone(:warning), do: :warn
  defp tone(:danger), do: :error
  defp tone(_tone), do: :info

  defp ms(%{undo_label: label}) when is_binary(label), do: 20_000
  defp ms(%{link_label: label}) when is_binary(label), do: 8_000
  defp ms(_plain), do: 5_000

  defp heard({:gervaz_toast_expire, id, round}, socket) do
    case Enum.find(list(socket), &(&1.id == id)) do
      %{round: ^round} -> {:halt, dismiss(socket, id)}
      _restarted_or_gone -> {:halt, socket}
    end
  end

  defp heard({:gervaz_toast_expire, id}, socket), do: heard({:gervaz_toast_expire, id, 0}, socket)

  defp heard({:gervaz_toast, tone, text, opts}, socket),
    do: {:halt, push(socket, tone, text, opts)}

  defp heard(_other, socket), do: {:cont, socket}

  defp pressed("gervaz_toast_close", %{"id" => id}, socket) do
    {_toast, new_socket} = take(socket, id)
    {:halt, new_socket}
  end

  defp pressed("gervaz_toast_undo", %{"id" => id}, socket) do
    case take(socket, id) do
      {%{undo: undo}, socket} when not is_nil(undo) ->
        send(self(), {:toast_undo, undo})
        {:halt, socket}

      {_gone, socket} ->
        {:halt, socket}
    end
  end

  defp pressed("gervaz_toast_drawn", %{"id" => id}, socket) do
    new_socket =
      change(socket, id, fn
        %{round: 0} = toast -> next_round(socket, toast, false, toast.ms)
        held_or_drawn -> held_or_drawn
      end)

    {:halt, new_socket}
  end

  defp pressed("gervaz_toast_hold", %{"id" => id}, socket),
    do: {:halt, change(socket, id, &next_round(socket, &1, true, @hold_ms))}

  defp pressed("gervaz_toast_release", %{"id" => id}, socket) do
    new_socket =
      change(socket, id, fn
        %{held?: true} = toast -> next_round(socket, toast, false, toast.ms)
        not_held -> not_held
      end)

    {:halt, new_socket}
  end

  defp pressed(_event, _params, socket), do: {:cont, socket}

  defp next_round(socket, toast, held?, ms) do
    moved = %{toast | held?: held?, round: toast.round + 1}
    expire_later(socket, moved, ms)
    moved
  end

  defp change(socket, id, fun) do
    case Integer.parse(to_string(id)) do
      {id, ""} ->
        toasts = Enum.map(list(socket), &if(&1.id == id, do: fun.(&1), else: &1))
        assign(socket, :gervaz_toasts, toasts)

      _not_a_toast ->
        socket
    end
  end

  defp take(socket, id) do
    case Integer.parse(to_string(id)) do
      {id, ""} -> {Enum.find(list(socket), &(&1.id == id)), dismiss(socket, id)}
      _not_a_toast -> {nil, socket}
    end
  end

  defp list(socket), do: Map.get(socket.assigns, :gervaz_toasts) || []
end
