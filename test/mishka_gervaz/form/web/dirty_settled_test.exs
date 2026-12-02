defmodule MishkaGervaz.Form.Web.DirtySettledTest do
  @moduledoc """
  A form holds changes only while a value differs from what it held before its first change,
  whichever event got it there: a combobox's pick of the value it already holds, a row added to a
  list and left empty, or a calendar opened and shut changes nothing, so the page is never told
  the form holds changes and its leave guard stays unarmed. A real change still counts, and a
  change put back holds none again.

  The forms are mounted as a page mounts them, with `notify_dirty`, and driven through
  `MishkaGervaz.Form.Web.Live.handle_event/3`, the way the browser's events reach them.
  """
  use ExUnit.Case, async: false

  @moduletag :capture_log

  alias MishkaGervaz.Form.Web.Live
  alias MishkaGervaz.Test.Resources.{FormPost, SearchSelectEntry, StringListForm}

  @user %{id: "user-1", role: :admin, site_id: nil}

  defp mount(resource, id, defaults \\ %{}) do
    socket = %Phoenix.LiveView.Socket{
      assigns: %{__changed__: %{}, flash: %{}},
      transport_pid: self()
    }

    {:ok, socket} =
      Live.update(
        %{
          id: id,
          resource: resource,
          current_user: @user,
          defaults: defaults,
          notify_dirty: true
        },
        socket
      )

    socket
  end

  defp event(socket, name, params) do
    {:noreply, socket} = Live.handle_event(name, params, socket)
    socket
  end

  defp dirty?(socket), do: socket.assigns.form_state.dirty?

  describe "an event that changes no value" do
    test "a combobox's pick of the value it already holds" do
      socket =
        FormPost
        |> mount("post-form", %{language: "en"})
        |> event("combobox_select", %{"field" => "language", "value" => "en"})

      refute dirty?(socket)
      refute_received {:form_dirty, "post-form", true}
    end

    test "a row added to a list and left empty" do
      socket =
        StringListForm
        |> mount("list-form")
        |> event("add_list_item", %{"field" => "tags"})

      refute dirty?(socket)
      refute_received {:form_dirty, "list-form", true}
    end

    test "a key list row added and left empty" do
      socket =
        SearchSelectEntry
        |> mount("entry-form", %{countries: SearchSelectEntry.countries()})
        |> event("add_nested", %{"field" => "amounts"})

      refute dirty?(socket)
      refute_received {:form_dirty, "entry-form", true}

      socket =
        event(socket, "relation_select", %{"filter" => "amounts.0.currency", "id" => "EUR"})

      assert dirty?(socket)
      assert_received {:form_dirty, "entry-form", true}
    end

    test "a search picker opened and closed, and a pick cleared that held nothing" do
      socket =
        SearchSelectEntry
        |> mount("entry-form", %{countries: SearchSelectEntry.countries()})
        |> event("relation_focus", %{"filter" => "country"})
        |> event("relation_close_dropdown", %{"filter" => "country"})
        |> event("relation_clear", %{"filter" => "country"})

      refute dirty?(socket)
      refute_received {:form_dirty, "entry-form", true}
    end
  end

  describe "an event that changes a value" do
    test "holds changes, and holds none once the value is put back" do
      socket =
        FormPost
        |> mount("post-form", %{language: "en"})
        |> event("combobox_select", %{"field" => "language", "value" => "fa"})

      assert dirty?(socket)
      assert_received {:form_dirty, "post-form", true}

      socket = event(socket, "combobox_select", %{"field" => "language", "value" => "en"})

      refute dirty?(socket)
      assert_received {:form_dirty, "post-form", false}
    end

    test "a row typed into a list holds changes" do
      socket =
        StringListForm
        |> mount("list-form")
        |> event("set_list_item", %{"field" => "tags", "index" => "0", "value" => "elixir"})

      assert dirty?(socket)
      assert_received {:form_dirty, "list-form", true}
    end
  end
end
