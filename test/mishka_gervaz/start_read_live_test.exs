defmodule MishkaGervaz.StartReadLiveTest do
  @moduledoc """
  `MishkaGervaz.Messages.start_read/3` and `read_answered/2`, driven by a page that asks for the
  same read while it runs: the running read is never cancelled (a task killed in the middle of a
  query drops its database connection), the newest ask runs once it has answered, the asks in
  between are dropped, and only the newest answer is drawn.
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

  defp open do
    session = %{"test" => :erlang.term_to_binary(self())}
    {:ok, view, _html} = live_isolated(build_conn(), ReadPage, session: session)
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
end
