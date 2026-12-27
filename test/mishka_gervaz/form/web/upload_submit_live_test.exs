defmodule MishkaGervaz.Form.Web.UploadSubmitLiveTest do
  @moduledoc """
  A file dropped on `MishkaGervaz.Test.Web.CratePageLive`'s form and saved: the action gets the
  file at a path the form made up and the client's name as plain data, and a save with a file not
  yet in is refused under the file's field.

  A browser sends the form's change with a chosen file before it uploads it; `render_upload/3`
  alone skips that change, so a test that replaces a file kept from a failed save sends it with
  `render_change/2` first.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.CrateItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @form "#crate-form"

  setup do
    on_exit(fn -> CrateItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)
  end

  defp open do
    {:ok, view, _html} = live(build_conn(), "/crates")
    render_async(view)
    view
  end

  defp drop(view, name, content) do
    manifest =
      file_input(view, @form, :manifest_crate, [
        %{name: name, content: content, type: "text/plain"}
      ])

    render_upload(manifest, name)
    view
  end

  defp save(view, values),
    do: view |> form(@form, %{"form" => values}) |> render_submit()

  defp remove_file(view) do
    view
    |> element(~s|#crate-form button[phx-click="cancel_upload"]|)
    |> render_click()

    view
  end

  describe "the save's working word" do
    @busy ~s|#crate-form button[type="submit"] [data-role="gervaz-working-busy"]|

    test "reads Saving… with no file chosen and Uploading… only while a file is on its way" do
      view = open()
      assert has_element?(view, @busy, "Saving…")

      manifest =
        file_input(view, @form, :manifest_crate, [
          %{name: "manifest.txt", content: "first contents", type: "text/plain"}
        ])

      render_upload(manifest, "manifest.txt", 50)
      assert has_element?(view, @busy, "Uploading…")

      render_upload(manifest, "manifest.txt", 50)
      assert has_element?(view, @busy, "Saving…")
    end
  end

  describe "a save that fails" do
    test "keeps the dropped file, so the next save hands it over" do
      view = open() |> drop("manifest.txt", "first contents")

      save(view, %{"title" => ""})
      assert Ash.read!(CrateItem) == []
      assert has_element?(view, ~s|#crate-form button[phx-click="cancel_upload"]|)

      save(view, %{"title" => "Spare parts"})

      assert [crate] = Ash.read!(CrateItem)
      assert crate.manifest_name == "manifest.txt"
      assert crate.manifest_body == "first contents"
      refute has_element?(view, ~s|#crate-form button[phx-click="cancel_upload"]|)
    end

    test "then a removed file is not handed over and the save goes through" do
      view = open() |> drop("manifest.txt", "first contents")

      save(view, %{"title" => ""})
      view |> remove_file() |> save(%{"title" => "Spare parts"})

      assert [crate] = Ash.read!(CrateItem)
      assert crate.manifest_name == nil
    end

    test "then a file dropped in place of the first is the one handed over" do
      view = open() |> drop("manifest.txt", "first contents")

      save(view, %{"title" => ""})
      view |> remove_file() |> drop("second.txt", "second contents")
      save(view, %{"title" => "Spare parts"})

      assert [crate] = Ash.read!(CrateItem)
      assert crate.manifest_name == "second.txt"
      assert crate.manifest_body == "second contents"
    end

    test "then a file chosen in place of the kept one, sent as a browser sends it, is the one handed over" do
      view = open() |> drop("manifest.txt", "first contents")

      save(view, %{"title" => ""})

      second =
        file_input(view, @form, :manifest_crate, [
          %{name: "second.txt", content: "second contents", type: "text/plain"}
        ])

      view |> form(@form) |> render_change(second)
      refute has_element?(view, "#crate-field-manifest", "You can add one file")
      assert has_element?(view, ~s|#crate-form button[aria-label="Remove second.txt"]|)
      refute has_element?(view, ~s|#crate-form button[aria-label="Remove manifest.txt"]|)

      render_upload(second, "second.txt")
      save(view, %{"title" => "Spare parts"})

      assert [crate] = Ash.read!(CrateItem)
      assert crate.manifest_name == "second.txt"
      assert crate.manifest_body == "second contents"
    end
  end

  describe "a save the action refuses with a sentence on the form" do
    @form_errors "#crate-form-errors"

    defp refused(view) do
      view |> drop("manifest.txt", "refused") |> save(%{"title" => "Spare parts"})
      assert has_element?(view, @form_errors, "This manifest is refused.")
      view
    end

    test "takes the sentence away once another file is chosen" do
      view = open() |> refused()

      second =
        file_input(view, @form, :manifest_crate, [
          %{name: "second.txt", content: "second contents", type: "text/plain"}
        ])

      view |> form(@form) |> render_change(second)
      refute has_element?(view, @form_errors)
    end

    test "takes the sentence away once a field is changed" do
      view = open() |> refused()

      view |> form(@form, %{"form" => %{"title" => "Other parts"}}) |> render_change()
      refute has_element?(view, @form_errors)
    end

    test "takes the sentence away once the file is removed" do
      view = open() |> refused() |> remove_file()

      refute has_element?(view, @form_errors)
    end
  end

  describe "a save with a file still on its way" do
    test "is refused under the upload's field and saves nothing, and goes through once the file is there" do
      view = open()

      manifest =
        file_input(view, @form, :manifest_crate, [
          %{name: "manifest.txt", content: "first contents", type: "text/plain"}
        ])

      render_upload(manifest, "manifest.txt", 50)
      save(view, %{"title" => "Spare parts"})

      assert Ash.read!(CrateItem) == []

      assert has_element?(
               view,
               "#crate-field-manifest",
               "Wait for the file to finish uploading, then save again."
             )

      render_upload(manifest, "manifest.txt", 50)
      save(view, %{"title" => "Spare parts"})

      assert [crate] = Ash.read!(CrateItem)
      assert crate.manifest_body == "first contents"
    end

    test "after a failed save, a file sent with no change to the form first is refused, not a crash" do
      view = open() |> drop("manifest.txt", "first contents")

      save(view, %{"title" => ""})
      drop(view, "second.txt", "second contents")
      save(view, %{"title" => "Spare parts"})

      assert Ash.read!(CrateItem) == []
      assert has_element?(view, "#crate-field-manifest", "Wait for the file to finish uploading")
    end
  end

  describe "files dropped on an upload of up to two" do
    defp drop_photos(view, files) do
      photos =
        file_input(
          view,
          @form,
          :photos_crate,
          Enum.map(files, fn {name, content} ->
            %{name: name, content: content, type: "text/plain"}
          end)
        )

      render_upload(photos, files |> hd() |> elem(0))
      view
    end

    test "three files say how many the upload takes" do
      view = open() |> drop_photos([{"a.txt", "a"}, {"b.txt", "b"}, {"c.txt", "c"}])

      assert has_element?(view, "#crate-field-photos", "You can add up to 2 files")
    end

    test "an empty file the browser leaves out is named as empty" do
      view = open()

      view
      |> element(~s|#crate-form [data-upload="photos"][phx-hook$=".EmptyFiles"]|)
      |> render_hook("upload_empty", %{"upload" => "photos", "names" => ["../empty.txt"]})

      assert has_element?(view, "#crate-field-photos", "This file is empty: empty.txt")

      view
      |> element(~s|#crate-form [data-upload="photos"][phx-hook$=".EmptyFiles"]|)
      |> render_hook("upload_empty", %{"upload" => "photos", "names" => []})

      refute has_element?(view, "#crate-field-photos", "This file is empty")
    end

    test "the hook reads a picked file from the picker's own input event, as a drop is read" do
      [js] =
        [Mix.Project.build_path(), "phoenix-colocated/mishka_gervaz/**/*.js"]
        |> Path.join()
        |> Path.wildcard()
        |> Enum.map(&File.read!/1)
        |> Enum.filter(&(&1 =~ "upload_empty"))

      assert js =~ ~s|addEventListener("drop"|
      assert js =~ ~s|addEventListener("input"|
      assert js =~ "isTrusted"

      refute js =~ ~s|addEventListener("change"|,
             "LiveView empties a multiple file input on its input event, so a change listener reads no files"
    end

    test "each file's remove button names the file" do
      view = open() |> drop_photos([{"a.txt", "a"}])

      assert has_element?(view, ~s|#crate-field-photos button[aria-label="Remove a.txt"]|)
    end
  end

  test "a form holding a dropped file holds changes though its fields are back where they started" do
    view = open() |> drop("manifest.txt", "contents")

    view |> form(@form, %{"form" => %{"title" => "Spare parts"}}) |> render_change()
    view |> form(@form, %{"form" => %{"title" => ""}}) |> render_change()

    assert has_element?(view, ~s|#crate-form-wrapper[data-dirty="true"]|)
  end

  describe "a file no save would take holds no change of the form" do
    @dirty ~s|#crate-form-wrapper[data-dirty="true"]|

    # The form's change as a browser sends it with a chosen file.
    defp change(view, values \\ %{}) do
      view |> form(@form, %{"form" => values}) |> render_change()
      view
    end

    test "one taken off after a refused save, while a kept one and typed words still do" do
      view = open() |> drop("manifest.txt", "first contents") |> change()
      assert has_element?(view, @dirty)

      save(view, %{"title" => ""})
      assert has_element?(view, ~s|#crate-form button[aria-label="Remove manifest.txt"]|)
      assert has_element?(view, @dirty)

      remove_file(view)
      refute has_element?(view, @dirty)

      change(view, %{"title" => "Spare parts"})
      assert has_element?(view, @dirty)
    end

    test "one taken off before any save" do
      view = open() |> drop("manifest.txt", "first contents") |> change() |> remove_file()
      refute has_element?(view, @dirty)
    end

    test "one the browser's own check refused, until a file it takes is chosen" do
      view = open()

      large =
        file_input(view, @form, :manifest_crate, [
          %{name: "large.txt", content: String.duplicate("x", 20_000_000), type: "text/plain"}
        ])

      view |> form(@form) |> render_change(large)
      assert has_element?(view, "#crate-field-manifest", "File is too large")
      refute has_element?(view, @dirty)

      fits =
        file_input(view, @form, :manifest_crate, [
          %{name: "fits.txt", content: "x", type: "text/plain"}
        ])

      view |> form(@form) |> render_change(fits)
      assert has_element?(view, @dirty)
    end
  end

  describe "a client name that is not a plain file name" do
    for {name, safe} <- [
          {"../../etc/passwd", "passwd"},
          {"docs/readme.txt", "readme.txt"},
          {"<b>x</b>.txt", "b>.txt"},
          {"..\\..\\boot.ini", "boot.ini"},
          {"line\nbreak\u0000.txt", "linebreak.txt"}
        ] do
      test "#{inspect(name)} is saved with the file handed over and the name kept as #{safe}" do
        view = open() |> drop(unquote(name), "crate contents")

        save(view, %{"title" => "Spare parts"})

        assert [crate] = Ash.read!(CrateItem)
        assert crate.manifest_name == unquote(safe)
        assert crate.manifest_body == "crate contents"
        assert Path.dirname(crate.manifest_path) == Path.expand(System.tmp_dir!())
        refute String.contains?(crate.manifest_path, unquote(safe))
        refute File.exists?(crate.manifest_path)
      end
    end
  end
end
