defmodule MishkaGervaz.FormatDateTest do
  @moduledoc """
  The date column, the datetime column and the media card write their dates through the
  `:date_formatter` hook when one is set, and with `Calendar.strftime/2` when none is.

  The hook is application config, so this file is not async.
  """
  use ExUnit.Case, async: false

  import Phoenix.LiveViewTest

  alias MishkaGervaz.Table.Templates.MediaGallery
  alias MishkaGervaz.Table.Types.Column
  alias MishkaGervaz.UIAdapters.Tailwind

  defmodule Stub do
    @moduledoc false
    def format(value, format) do
      send(self(), {:formatted, value, format})
      "stub:" <> format
    end
  end

  defp put_hook(hook) do
    previous = Application.fetch_env(:mishka_gervaz, :date_formatter)

    case hook do
      nil -> Application.delete_env(:mishka_gervaz, :date_formatter)
      hook -> Application.put_env(:mishka_gervaz, :date_formatter, hook)
    end

    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(:mishka_gervaz, :date_formatter, value)
        :error -> Application.delete_env(:mishka_gervaz, :date_formatter)
      end
    end)
  end

  defp column(format), do: %{ui: %{extra: %{format: format}}}

  defp cell(module, value, format),
    do: rendered_to_string(module.render(value, column(format), %{}, Tailwind))

  describe "with the hook set" do
    setup do: put_hook({Stub, :format})

    test "the media card asks the hook with its own format" do
      at = ~U[2026-08-13 10:00:00Z]

      assert MediaGallery.media_date(%{inserted_at: at}) == "stub:%b %d, %Y"
      assert_received {:formatted, ^at, "%b %d, %Y"}
    end

    test "the date and datetime columns ask the hook with the column's format" do
      assert cell(Column.Date, ~D[2026-08-13], "%d %B %Y") =~ "stub:%d %B %Y"
      assert_received {:formatted, ~D[2026-08-13], "%d %B %Y"}

      assert cell(Column.DateTime, ~U[2026-08-13 10:00:00Z], "%a %H:%M") =~ "stub:%a %H:%M"
      assert_received {:formatted, ~U[2026-08-13 10:00:00Z], "%a %H:%M"}
    end
  end

  describe "with no hook" do
    setup do: put_hook(nil)

    test "the dates are written by Calendar.strftime/2" do
      assert MediaGallery.media_date(%{inserted_at: ~U[2026-08-13 10:00:00Z]}) == "Aug 13, 2026"
      assert cell(Column.Date, ~D[2026-08-13], "%Y-%m-%d") =~ "2026-08-13"

      assert cell(Column.DateTime, ~U[2026-08-13 10:00:00Z], "%Y-%m-%d %H:%M") =~
               "2026-08-13 10:00"

      refute_received {:formatted, _value, _format}
    end
  end
end
