defmodule MishkaGervaz.Form.Web.SearchSelectFieldTest do
  @moduledoc """
  A `:select` in `:search` mode is drawn and works as a relation's search picker over its own
  options: it searches the labels without regard to case, shows a page at a time with Load more,
  keeps the picked value and label, posts the value with the form, does nothing on a click away
  from its shut list, and offers a clear button while a value is picked unless it is required. A
  `:select` key of a key list row or a key map in `:search` mode is the same picker.

  `MishkaGervaz.Test.Resources.SearchSelectEntry` holds a Country picker (43 options from the
  mount's `defaults`, a page of 15) and a required Currency picker (8 bare codes, a page of 5).
  Each case drives the form's own events and reads what the form draws and saves.
  """
  use ExUnit.Case, async: false

  @moduletag :capture_log

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.Form.Web.{DataLoader, Events, Live, Renderer, State}
  alias MishkaGervaz.Form.Web.DataLoader.RecordLoader
  alias MishkaGervaz.Test.Resources.SearchSelectEntry

  import MishkaGervaz.Test.FormWebHelpers, only: [build_socket: 1]

  @user %{id: "user-1", site_id: nil}

  setup do
    SearchSelectEntry |> Ash.read!() |> Enum.each(&Ash.destroy!/1)
    :ok
  end

  defp mount(defaults \\ %{}) do
    socket = %Phoenix.LiveView.Socket{
      assigns: %{__changed__: %{}, flash: %{}},
      transport_pid: self()
    }

    {:ok, socket} =
      Live.update(
        %{
          id: "search-select-entry",
          resource: SearchSelectEntry,
          current_user: @user,
          defaults: Map.put(defaults, :countries, SearchSelectEntry.countries())
        },
        socket
      )

    socket
  end

  defp edit(entry) do
    state =
      "search-select-entry"
      |> State.init(SearchSelectEntry, @user)
      |> State.update(mode: :update, defaults: %{countries: SearchSelectEntry.countries()})

    {:ok, form} = RecordLoader.Default.load_for_edit(state, entry.id, actor: @user)
    DataLoader.Default.handle_async_result(:load_record, {:ok, {:ok, form}}, build_socket(state))
  end

  defp event(socket, name, params) do
    {:noreply, socket} = Events.handle(name, params, socket)
    socket
  end

  defp focus(socket, field), do: event(socket, "relation_focus", %{"filter" => field})

  defp search(socket, field, term) do
    event(socket, "validate", %{
      "_target" => ["_search_#{field}"],
      "_search_#{field}" => term,
      "form" => %{"name" => "Entry"}
    })
  end

  defp pick(socket, field, value, label),
    do: event(socket, "relation_select", %{"filter" => field, "id" => value, "label" => label})

  defp html(socket) do
    (&Renderer.render/1)
    |> render_component(%{form_state: socket.assigns.form_state})
    |> LazyHTML.from_fragment()
  end

  defp picker(socket, field),
    do: LazyHTML.query(html(socket), "#search-select-search-select-entry-#{field}")

  defp labels(socket, field) do
    socket
    |> picker(field)
    |> LazyHTML.query("[role=option]")
    |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))
  end

  defp attribute(nodes, selector, name) do
    nodes |> LazyHTML.query(selector) |> LazyHTML.attribute(name) |> List.first()
  end

  defp hd_value(nodes), do: nodes |> LazyHTML.attribute("phx-value-id") |> List.first()

  defp options(socket, field), do: socket.assigns.form_state.relation_options[field]

  describe "drawing" do
    test "the field is the search picker with its hook, not a native select" do
      socket = mount()
      country = picker(socket, "country")

      assert LazyHTML.attribute(country, "phx-hook") == [
               "MishkaGervaz.UIAdapters.Tailwind.SearchSelect"
             ]

      assert attribute(country, "input[role=combobox]", "name") == "_search_country"
      assert attribute(country, "input[type=hidden]", "name") == "form[country]"
      assert html(socket) |> LazyHTML.query(~s(select[name="form[country]"])) |> Enum.empty?()
    end

    test "the open list shows the first page and Load more" do
      socket = mount() |> focus("country")

      assert length(labels(socket, "country")) == 15
      assert options(socket, :country).has_more?
      assert LazyHTML.text(picker(socket, "country")) =~ "Load more"
    end

    test "Load more adds the next page, and the last page has no Load more" do
      socket =
        mount() |> focus("country") |> event("relation_load_more", %{"filter" => "country"})

      assert length(labels(socket, "country")) == 30

      socket = event(socket, "relation_load_more", %{"filter" => "country"})
      assert length(labels(socket, "country")) == 43
      refute options(socket, :country).has_more?
    end

    test "page_size sets the page, and bare values are their own labels" do
      socket = mount() |> focus("currency")

      assert labels(socket, "currency") == ~w(USD EUR GBP JPY CHF)
      assert options(socket, :currency).has_more?
    end
  end

  describe "searching" do
    test "a search keeps the options whose label holds the text, without regard to case" do
      socket = mount() |> focus("country") |> search("country", "LAND")

      assert labels(socket, "country") == ["Iceland"]
    end

    test "a search is paged as the whole list is" do
      socket = mount() |> focus("country") |> search("country", "country")

      assert length(labels(socket, "country")) == 15
      assert options(socket, :country).has_more?
    end

    test "a typed search lists only its matches, so Down then Enter picks a match, not the empty choice" do
      socket = mount() |> focus("market")

      assert labels(socket, "market") == ["Every market", "North", "South", "East", "West"]

      socket = search(socket, "market", "st")

      assert labels(socket, "market") == ["East", "West"]

      assert socket |> picker("market") |> LazyHTML.query("[role=option]") |> hd_value() ==
               "East"

      assert socket |> search("market", "") |> labels("market") |> hd() == "Every market"
    end

    test "a search that matches nothing reads the field's empty text" do
      socket = mount() |> focus("country") |> search("country", "zzz")

      assert labels(socket, "country") == []
      assert LazyHTML.text(picker(socket, "country")) =~ "No country matches that"
    end
  end

  describe "picking" do
    test "a pick keeps the value and its label, and closes the list" do
      socket = mount() |> focus("country") |> search("country", "swe")
      socket = pick(socket, "country", "SE", "Sweden")
      country = picker(socket, "country")

      assert socket.assigns.form_state.field_values[:country] == "SE"
      assert attribute(country, "input[type=hidden]", "value") == "SE"
      assert attribute(country, "input[role=combobox]", "value") == "Sweden"
      refute options(socket, :country).dropdown_open?
    end

    test "picking the picked option again keeps it, so a required field stays filled" do
      socket = mount() |> pick("currency", "EUR", "EUR") |> focus("currency")
      socket = pick(socket, "currency", "EUR", "EUR")
      currency = picker(socket, "currency")

      assert socket.assigns.form_state.field_values[:currency] == "EUR"
      assert attribute(currency, "input[type=hidden]", "value") == "EUR"
      assert attribute(currency, "input[role=combobox]", "value") == "EUR"
      refute options(socket, :currency).dropdown_open?

      event(socket, "save", %{"form" => %{"name" => "Entry", "currency" => ""}})
      assert [%{currency: "EUR"}] = Ash.read!(SearchSelectEntry)
    end

    test "a value in the validated params, as an on_validate hook writes, becomes the pick" do
      socket = mount() |> focus("country")

      socket =
        event(socket, "validate", %{
          "_target" => ["_search_country"],
          "_search_country" => "Sweden",
          "form" => %{"name" => "Entry", "country" => "SE"}
        })

      assert socket.assigns.form_state.field_values[:country] == "SE"
      assert attribute(picker(socket, "country"), "input[type=hidden]", "value") == "SE"

      socket = event(socket, "relation_close_dropdown", %{"filter" => "country"})
      assert attribute(picker(socket, "country"), "input[type=hidden]", "value") == "SE"

      event(socket, "save", %{"form" => %{"name" => "Entry", "country" => "SE"}})
      assert [%{country: "SE"}] = Ash.read!(SearchSelectEntry)
    end

    test "an empty value in the params leaves the pick to the clear button" do
      socket = mount() |> pick("country", "DE", "Germany")

      socket =
        event(socket, "validate", %{
          "_target" => ["form", "name"],
          "form" => %{"name" => "Entry", "country" => ""}
        })

      assert socket.assigns.form_state.field_values[:country] == "DE"
    end

    test "a save posts the picked values" do
      mount()
      |> pick("country", "DE", "Germany")
      |> pick("currency", "EUR", "EUR")
      |> event("save", %{"form" => %{"name" => "Entry"}})

      assert [%{country: "DE", currency: "EUR"}] = Ash.read!(SearchSelectEntry)
    end

    test "the value posted in the form's own params is saved too" do
      mount()
      |> event("save", %{"form" => %{"name" => "Entry", "country" => "IS", "currency" => "SEK"}})

      assert [%{country: "IS", currency: "SEK"}] = Ash.read!(SearchSelectEntry)
    end

    test "a record's value is shown by its label" do
      entry = Ash.create!(SearchSelectEntry, %{name: "Old", country: "SE", currency: "NOK"})
      socket = edit(entry)

      assert attribute(picker(socket, "country"), "input[role=combobox]", "value") == "Sweden"
      assert attribute(picker(socket, "currency"), "input[role=combobox]", "value") == "NOK"
    end
  end

  describe "a click away" do
    test "from a shut list changes nothing" do
      socket = mount() |> pick("country", "DE", "Germany")
      before = socket.assigns.form_state

      socket = event(socket, "relation_close_dropdown", %{"filter" => "country"})

      assert socket.assigns.form_state == before
    end

    test "from an open list closes it and keeps the pick" do
      socket = mount() |> pick("country", "DE", "Germany") |> focus("country")
      socket = event(socket, "relation_close_dropdown", %{"filter" => "country"})

      refute options(socket, :country).dropdown_open?
      assert socket.assigns.form_state.field_values[:country] == "DE"
    end
  end

  describe "the clear button" do
    test "is drawn on a field that is not required while a value is picked" do
      socket = mount()

      assert attribute(picker(socket, "country"), "[data-role=gervaz-search-clear]", "aria-label") ==
               nil

      socket = pick(socket, "country", "DE", "Germany")
      clear = LazyHTML.query(picker(socket, "country"), "[data-role=gervaz-search-clear]")

      assert LazyHTML.attribute(clear, "aria-label") == ["Clear"]
      assert LazyHTML.attribute(clear, "phx-click") == ["relation_clear"]
      assert LazyHTML.attribute(clear, "type") == ["button"]
      assert hd(LazyHTML.attribute(clear, "class")) =~ "pointer-coarse:w-11"
    end

    test "is never drawn on a required field" do
      socket = mount() |> pick("currency", "EUR", "EUR")

      assert picker(socket, "currency")
             |> LazyHTML.query("[data-role=gervaz-search-clear]")
             |> Enum.empty?()
    end

    test "empties the field, keeps the box in place, and the save stores nothing" do
      socket =
        mount()
        |> pick("country", "DE", "Germany")
        |> pick("currency", "USD", "USD")
        |> focus("country")
        |> event("relation_close_dropdown", %{"filter" => "country"})

      drawn = options(socket, :country).drawn
      assert drawn == 1

      socket = event(socket, "relation_clear", %{"filter" => "country"})

      refute Map.has_key?(socket.assigns.form_state.field_values, :country)
      assert options(socket, :country).drawn == drawn
      assert attribute(picker(socket, "country"), "input[type=hidden]", "value") in [nil, ""]

      event(socket, "save", %{"form" => %{"name" => "Entry", "country" => ""}})
      assert [%{country: nil, currency: "USD"}] = Ash.read!(SearchSelectEntry)
    end
  end

  describe "a search key in a key list row" do
    @path "amounts.0.currency"

    defp key_picker(socket),
      do: LazyHTML.query(html(socket), ~s([id="search-select-search-select-entry-#{@path}"]))

    defp key_labels(socket) do
      socket
      |> key_picker()
      |> LazyHTML.query("[role=option]")
      |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))
    end

    defp with_row, do: event(mount(), "add_nested", %{"field" => "amounts"})

    defp row_value(socket) do
      socket.assigns.form_state.form
      |> Phoenix.HTML.Form.input_value(:amounts)
      |> MishkaGervaz.Form.Types.Field.KeyList.rows()
      |> List.first(%{})
      |> then(&(Map.get(&1, "currency") || Map.get(&1, :currency)))
    end

    test "is the search picker, its value posted under the row's own name" do
      picker = key_picker(with_row())

      assert LazyHTML.attribute(picker, "phx-hook") == [
               "MishkaGervaz.UIAdapters.Tailwind.SearchSelect"
             ]

      assert attribute(picker, "input[type=hidden]", "name") == "form[amounts][0][currency]"
      assert attribute(picker, "input[role=combobox]", "name") == "_search_#{@path}"
    end

    test "shows its key's page_size options a page, with Load more" do
      socket = with_row() |> focus(@path)
      assert key_labels(socket) == ~w(USD EUR GBP JPY)
      assert LazyHTML.text(key_picker(socket)) =~ "Load more"

      socket = event(socket, "relation_load_more", %{"filter" => @path})
      assert length(key_labels(socket)) == 8
      refute LazyHTML.text(key_picker(socket)) =~ "Load more"
    end

    test "searches its labels without regard to case, and keeps a new empty row while it does" do
      socket =
        with_row()
        |> focus(@path)
        |> event("validate", %{
          "_target" => ["_search_#{@path}"],
          "_search_#{@path}" => "k",
          "form" => %{
            "name" => "Entry",
            "amounts" => %{"0" => %{"currency" => "", "amount" => ""}}
          }
        })

      assert key_labels(socket) == ~w(SEK NOK DKK)
    end

    test "a pick writes the row's value and shows it, and the save keeps it" do
      socket = with_row() |> focus(@path) |> pick(@path, "SEK", "SEK")

      assert row_value(socket) == "SEK"
      assert attribute(key_picker(socket), "input[type=hidden]", "value") == "SEK"
      assert attribute(key_picker(socket), "input[role=combobox]", "value") == "SEK"

      event(socket, "save", %{
        "form" => %{
          "name" => "Entry",
          "currency" => "USD",
          "amounts" => %{"0" => %{"currency" => "SEK", "amount" => "5"}, "_empty" => "1"}
        }
      })

      assert [%{amounts: [row]}] = Ash.read!(SearchSelectEntry)
      assert (row["currency"] || row[:currency]) == "SEK"
    end

    test "a click away from its shut list changes nothing" do
      socket = with_row() |> pick(@path, "EUR", "EUR")
      before = socket.assigns.form_state

      assert event(socket, "relation_close_dropdown", %{"filter" => @path}).assigns.form_state ==
               before
    end

    test "the clear button empties the row's value" do
      socket = with_row() |> pick(@path, "EUR", "EUR")

      assert [_button] =
               Enum.to_list(LazyHTML.query(key_picker(socket), "[data-role=gervaz-search-clear]"))

      socket = event(socket, "relation_clear", %{"filter" => @path})

      assert row_value(socket) in [nil, ""]
      assert attribute(key_picker(socket), "input[type=hidden]", "value") in [nil, ""]
    end

    test "a filter that names no search key is not taken for one" do
      socket = with_row()

      for filter <- ["amounts.0.amount", "amounts.x.currency", "amounts.currency", "name.0.x"] do
        assert event(socket, "relation_focus", %{"filter" => filter}).assigns.form_state ==
                 socket.assigns.form_state
      end
    end
  end

  describe "a search key in a key map" do
    test "a pick writes the map's value, and the clear empties it" do
      socket = mount() |> focus("settings.region") |> pick("settings.region", "South", "South")
      held = Phoenix.HTML.Form.input_value(socket.assigns.form_state.form, :settings)

      assert held["region"] == "South"

      picker =
        LazyHTML.query(html(socket), ~s([id="search-select-search-select-entry-settings.region"]))

      assert attribute(picker, "input[type=hidden]", "name") == "form[settings][region]"
      assert attribute(picker, "input[role=combobox]", "value") == "South"

      socket = event(socket, "relation_clear", %{"filter" => "settings.region"})
      held = Phoenix.HTML.Form.input_value(socket.assigns.form_state.form, :settings)

      assert held["region"] in [nil, ""]
    end
  end
end
