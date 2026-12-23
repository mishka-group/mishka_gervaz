defmodule MishkaGervaz.Form.Web.KeyMapErrorsLiveTest do
  @moduledoc """
  An error on one key of a top-level `:key_map` (`MishkaGervaz.Test.Web.HookItem`), worded as Ash
  words an error inside a map (`field: :url, path: [:settings]`), is drawn under that key's own
  input, joined to the key's label, and not under the whole field. Each key is saved as its
  declared type.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.HookItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @form "#hook-form"

  setup do
    on_exit(fn -> HookItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)
  end

  defp open do
    {:ok, view, _html} = live(build_conn(), "/hooks")
    render_async(view)
    view
  end

  # The messages drawn in the box of one key, and those drawn for the field as a whole, outside
  # every key's box.
  defp messages(view) do
    doc = view |> render() |> LazyHTML.from_fragment()
    key_box = ~s|div:has(> label[for="hook-form_settings_url"])|

    under_key = doc |> LazyHTML.query(key_box <> " p") |> Enum.map(&LazyHTML.text/1)

    under_field =
      doc
      |> LazyHTML.query(~s|div:has(> div > [role="group"]) > div:not(:has([role="group"])) p|)
      |> Enum.map(&LazyHTML.text/1)

    {Enum.map(under_key, &String.trim/1), Enum.map(under_field, &String.trim/1)}
  end

  test "a refused key shows its message under its own input while typing" do
    view = open()

    view
    |> form(@form, %{"form" => %{"title" => "Ping", "settings" => %{"url" => "ftp://x"}}})
    |> render_change()

    {under_key, under_field} = messages(view)
    assert under_key == ["Address must start with http"]
    assert under_field == []
  end

  test "only the refused key's input is ringed, never the whole group of keys" do
    view = open()

    view
    |> form(@form, %{"form" => %{"title" => "Ping", "settings" => %{"url" => "ftp://x"}}})
    |> render_change()

    doc = view |> render() |> LazyHTML.from_fragment()

    ringed =
      doc
      |> LazyHTML.query(~s|[data-invalid="true"]|)
      |> Enum.flat_map(&LazyHTML.attribute(LazyHTML.query(&1, "input, select"), "id"))

    assert ringed == ["hook-form_settings_url"]
    assert doc |> LazyHTML.query(~s|[data-invalid="true"]:has([role="group"])|) |> Enum.empty?()
  end

  test "the refused key's input says it is wrong and names its message" do
    view = open()

    view
    |> form(@form, %{"form" => %{"title" => "Ping", "settings" => %{"url" => "ftp://x"}}})
    |> render_change()

    assert [error] =
             view
             |> render()
             |> LazyHTML.from_fragment()
             |> LazyHTML.query(~s|#{@form} [aria-invalid="true"]|)
             |> LazyHTML.attribute("aria-describedby")

    assert has_element?(view, ~s|##{error}|, "Address must start with http")
    assert has_element?(view, ~s|#hook-form_settings_url[aria-describedby="#{error}"]|)
  end

  test "a refused save shows it under the key, saves nothing, and a fixed key clears it" do
    view = open()

    view
    |> form(@form, %{"form" => %{"title" => "Ping", "settings" => %{"url" => "ftp://x"}}})
    |> render_submit()

    assert Ash.read!(HookItem) == []
    assert {["Address must start with http"], []} = messages(view)
    refute render(view) =~ "url: "

    view
    |> form(@form, %{"form" => %{"title" => "Ping", "settings" => %{"url" => "https://x"}}})
    |> render_submit()

    assert [%{title: "Ping"}] = Ash.read!(HookItem)
  end

  test "an error on a key named by a string is drawn under that key" do
    view = open()

    view
    |> form(@form, %{
      "form" => %{"title" => "Ping", "settings" => %{"url" => "https://x", "ratio" => "2"}}
    })
    |> render_submit()

    assert Ash.read!(HookItem) == []

    doc = view |> render() |> LazyHTML.from_fragment()

    texts =
      doc
      |> LazyHTML.query(~s|div:has(> label[for="hook-form_settings_ratio"]) p|)
      |> Enum.map(&String.trim(LazyHTML.text(&1)))

    assert texts == ["Ratio must be at most 1"]
  end

  test "a field type of its own that says key_errors? draws each key's errors under its key" do
    view = open()

    view
    |> form(@form, %{"form" => %{"title" => "Ping", "headers" => %{"token" => "bad"}}})
    |> render_submit()

    assert Ash.read!(HookItem) == []

    doc = view |> render() |> LazyHTML.from_fragment()

    under_key =
      doc |> LazyHTML.query(~s|[data-key="token"] p|) |> Enum.map(&String.trim(LazyHTML.text(&1)))

    assert under_key == ["Token is not a token"]
    refute render(view) =~ "Headers is not a token"
  end

  test "a save stores each key as its declared type, not as the text the form posts" do
    view = open()

    view
    |> form(@form, %{
      "form" => %{
        "title" => "Typed",
        "settings" => %{
          "url" => "https://x",
          "port" => "8080",
          "ratio" => "0.25",
          "secure" => "true"
        }
      }
    })
    |> render_submit()

    assert [%{settings: settings}] = Ash.read!(HookItem)
    assert settings == %{"url" => "https://x", "port" => 8080, "ratio" => 0.25, "secure" => true}
  end
end
