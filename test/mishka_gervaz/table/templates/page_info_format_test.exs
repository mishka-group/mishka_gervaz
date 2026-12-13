defmodule MishkaGervaz.Table.Templates.PageInfoFormatTest do
  @moduledoc """
  `page_info_format` fills `%{page}`, `%{total}` and `%{count}`, and prints any other placeholder as
  written.
  """
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Web.State
  alias MishkaGervaz.Test.Resources.NumberedScrollResource
  alias MishkaGervaz.UIAdapters.Tailwind

  defp render_footer(format) do
    state =
      "posts"
      |> State.init(NumberedScrollResource, nil)
      |> State.update(
        loading: :loaded,
        has_initial_data?: true,
        page: 2,
        total_pages: 3,
        total_count: 50
      )

    ui = %{state.static.pagination_ui | page_info_format: format}
    static = %{state.static | pagination_ui: ui}

    render_component(&Shared.render_pagination/1, %{
      static: static,
      state: state,
      myself: nil,
      __changed__: %{}
    })
  end

  test "fills %{page}, %{total} and %{count}" do
    assert render_footer("Page %{page} of %{total}, %{count} rows") =~
             "Page 2 of 3, 50 rows"
  end

  test "the default reads the page and the number of pages, and ? for an unknown number" do
    container = fn total_pages ->
      rendered_to_string(
        Tailwind.pagination_container(%{
          __changed__: nil,
          page: 2,
          total_pages: total_pages,
          total_count: 50,
          inner_block: []
        })
      )
    end

    assert container.(5) =~ "Page 2 of 5"
    assert container.(nil) =~ "Page 2 of ?"
  end

  test "the message is translated before its placeholders are filled" do
    Gettext.put_locale(MishkaGervaz.Messages.gettext_backend(), "fa")

    assert render_footer("Page %{page} of %{total}") =~ "[fa:mishka_gervaz] Page 2 of 3"
  end

  test "prints {from} and {to} as written" do
    assert render_footer("{from} to {to} of %{count}") =~ "{from} to {to} of 50"
  end
end
