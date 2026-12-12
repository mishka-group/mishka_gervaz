defmodule MishkaGervaz.Table.Templates.MediaGalleryThumbnailUrlTest do
  @moduledoc """
  `MediaGallery.thumbnail_url/3` adds `?v=<updated_at>` so a replaced file shows at once, and
  leaves alone a URL that is already versioned or is not a path at all: a signed URL whose
  signature covers its query, and a `data:` URL whose payload would be broken.
  """
  use ExUnit.Case, async: true

  alias MishkaGervaz.Table.Templates.MediaGallery

  @updated_at ~U[2026-12-12 10:00:00Z]

  defp url(value, record \\ %{updated_at: @updated_at}) do
    column = %{name: :url, visible: true, static: false, render: nil, requires: nil}

    MediaGallery.thumbnail_url(
      %{columns: [column]},
      %{template: nil},
      Map.put(record, :url, value)
    )
  end

  test "a plain path gets the row's version" do
    assert url("/uploads/a.jpg") == "/uploads/a.jpg?v=#{DateTime.to_unix(@updated_at)}"
  end

  test "a URL that carries a query already is returned as it is" do
    assert url("/media/a.jpg/width=400?sig=abc") == "/media/a.jpg/width=400?sig=abc"
  end

  test "a data: URL is returned as it is" do
    assert url("data:image/webp;base64,UklGRg==") == "data:image/webp;base64,UklGRg=="
  end

  test "a row without updated_at is returned as it is" do
    assert url("/uploads/a.jpg", %{}) == "/uploads/a.jpg"
  end

  test "a row with no thumbnail has none" do
    assert url(nil) == nil
  end
end
