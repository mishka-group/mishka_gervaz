defmodule MishkaGervaz.StartReadLiveTest do
  @moduledoc """
  `MishkaGervaz.Messages.start_read/3` and `read_answered/2`, driven by a page that asks for the
  same read while it runs: the running read is never cancelled (a task killed in the middle of a
  query drops its database connection), the newest ask runs once it has answered, the asks in
  between are dropped, and only the newest answer is drawn. A read whose component left the page, or
  whose page closed, runs to its end too.
  """
  use ExUnit.Case, async: true

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  @endpoint MishkaGervaz.Test.Web.Endpoint

  defmodule ReadPage do
    use Phoenix.LiveView

    alias MishkaGervaz.Messages

    def mount(_params, %{"test" => test}, socket),
      do: {:ok, assign(socket, test: :erlang.binary_to_term(test), drawn: nil)}

    def render(assigns) do
      ~H"""
      <p id="drawn">{@drawn}</p>
      """
    end

    def handle_event("ask", %{"n" => n}, socket) do
      test = socket.assigns.test

      read = fn ->
        send(test, {:started, n, self()})

        receive do
          :answer -> n
        end
      end

      {:noreply, Messages.start_read(socket, :read, read)}
    end

    def handle_async(:read, result, socket) do
      case Messages.read_answered(socket, :read) do
        {:fresh, fresh} -> {:noreply, draw(fresh, result)}
        {:stale, newer} -> {:noreply, newer}
      end
    end

    defp draw(socket, {:ok, n}), do: assign(socket, :drawn, n)
  end

  defmodule ReadPart do
    use Phoenix.LiveComponent

    alias MishkaGervaz.Messages

    def update(%{test: test}, socket) do
      read = fn ->
        send(test, {:started, "part", self()})

        receive do
          :answer -> send(test, :read_whole)
        end
      end

      {:ok, Messages.start_read(socket, :read, read)}
    end

    def render(assigns) do
      ~H"""
      <p id="part"></p>
      """
    end
  end

  defmodule PartPage do
    use Phoenix.LiveView

    def mount(_params, %{"test" => test}, socket),
      do: {:ok, assign(socket, test: :erlang.binary_to_term(test), part?: true)}

    def render(assigns) do
      ~H"""
      <.live_component :if={@part?} module={ReadPart} id="part" test={@test} />
      """
    end

    def handle_event("drop", _params, socket), do: {:noreply, assign(socket, :part?, false)}
  end

  defp open(page \\ ReadPage) do
    session = %{"test" => :erlang.term_to_binary(self())}
    {:ok, view, _html} = live_isolated(build_conn(), page, session: session)
    view
  end

  defp ask(view, n), do: render_hook(view, "ask", %{"n" => n})

  test "a read asked again while it runs is not cut; only the newest ask runs after it and is drawn" do
    view = open()

    ask(view, "1")
    assert_receive {:started, "1", first}
    watch = Process.monitor(first)

    ask(view, "2")
    ask(view, "3")
    refute_received {:started, _n, _pid}
    assert Process.alive?(first)

    send(first, :answer)
    assert_receive {:DOWN, ^watch, :process, ^first, :normal}
    assert_receive {:started, "3", newest}
    refute_received {:started, "2", _pid}

    send(newest, :answer)
    assert render_async(view) =~ ~r{<p id="drawn"[^>]*>3</p>}
  end

  test "a read asked once is drawn as it answers" do
    view = open()

    ask(view, "1")
    assert_receive {:started, "1", only}
    send(only, :answer)

    assert render_async(view) =~ ~r{<p id="drawn"[^>]*>1</p>}
  end

  test "a read whose component leaves the page is not cut, and its answer goes nowhere" do
    view = open(PartPage)
    assert_receive {:started, "part", reading}
    watch = Process.monitor(reading)

    render_hook(view, "drop", %{})
    refute has_element?(view, "#part")
    %{components: {components, _ids, _uuids}} = :sys.get_state(view.pid)
    assert components == %{}

    send(reading, :answer)
    assert_receive :read_whole
    assert_receive {:DOWN, ^watch, :process, ^reading, :normal}
    refute has_element?(view, "#part")
  end

  test "a read whose page closes is not cut" do
    Process.flag(:trap_exit, true)
    view = open(PartPage)
    assert_receive {:started, "part", reading}
    watch = Process.monitor(reading)
    page = Process.monitor(view.pid)

    Process.exit(view.pid, :kill)
    assert_receive {:DOWN, ^page, :process, _pid, :killed}

    send(reading, :answer)
    assert_receive :read_whole
    assert_receive {:DOWN, ^watch, :process, ^reading, :normal}
  end
end
