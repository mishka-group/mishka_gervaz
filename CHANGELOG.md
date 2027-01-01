# Changelog for MishkaGervaz 0.0.18

### Features:
- The archived view can stay in the URL: with `:archive_status` in the `params` of a table's `url_sync`, `<prefix>_archive_status=archived` is written while it is open, and a URL that says it opens it with the filters it names, so a reload, a bookmark and Back show the same rows. The active view leaves the URL as it was; any other value, a table with no archive, and `restricted true` for a reader who is no master open the active view. A page that owns its URL opens a view with `archive_status: :archived` or `:active` in the `url_state` it hands the table (`MishkaGervaz.Table.Web.UrlSync`)
- `toggle_select_page` ticks the rows the page shows, or unticks them when all of them are, in one message with one read; a template whose header box means this page sent one message for each row (`MishkaGervaz.Table.Web.Events`, `c:MishkaGervaz.Table.Web.Events.SelectionHandler.toggle_select_page/1`)
- The UI adapter draws a `:tabs` filter: `filter_tabs/1` is given each option with its label, value, count, whether it is picked, and the press that picks it or takes it off again, so an extension draws its tabs as chips of its own. The stock look is the same (`MishkaGervaz.Behaviours.UIAdapter`)

### Bug fixes:
- Every way to open the archived view follows the archive's `restricted` and `enabled`: the toggle, a URL, a page's `url_state` and the `switch_to_archive_on_empty_active` hook. A row's restore and permanent delete follow `restricted` too (`MishkaGervaz.Table.Web.State.Helpers.readable_archive_status/2`)
- `restricted true` of a row action, a dropdown's item and a bulk action holds when its event arrives, and so does the view its `visible` names, `:active` or `:archived`; a `visible` of `true`, `false` or a function decides only what is drawn (`MishkaGervaz.Table.Web.State.Helpers.action_runs?/2`)
- A `delete` for a row the table can no longer read does nothing (`MishkaGervaz.Table.Web.Events`)
- What a page fixed for its table (`fixed_filters`) holds in the archived view too: the first switch to it dropped the values, so a table kept to one thing showed the archived rows of all (`MishkaGervaz.Table.Web.DataLoader.apply_archive_status/3`)
- A file no save would take is no change of a form: one the browser's own check refused (too large, of a type the upload does not take) and one a person took off, also after a refused save. Such a form still asked "Discard your changes?" and "Leave site?". A file chosen and kept stays a change, also when another field refused the save (`MishkaGervaz.Form.Web.UploadHelpers.pending?/2`)
- A refused file type names a whole group of types in words: "It takes: .mp3, .wav, any audio file". It listed a bare "audio" among the extensions (`MishkaGervaz.Form.Web.UploadHelpers.upload_error_to_string/2`)
- Text typed in the form of an unfolded row is not lost without a word: while that form holds changes, the row's caret, another row's caret and Close ask "Discard your changes?". Keep editing leaves the row and the text, Discard does what was pressed. A page that pushes `expand_row` or `close_expanded` itself is not asked, and a custom template's button asks with `phx-value-ask_first` (`MishkaGervaz.Table.Web.Events`, "A form in an unfolded row")
- Back to an address that names no sort puts the table in its own sort again; it kept the one picked before, and the sort's control showed it. A table without `:sort` in its `url_sync` `params`, and a `url_state` decoded without its URL, keep the sort they have (`MishkaGervaz.Table.Web.State.UrlSync`)
- The shut box of a `:search_multi` relation filter says what is picked: the name of one pick, the `include_nil` choice too, or "3 selected", also when the address picked it. It read as its placeholder, as if nothing was picked. A form's field keeps its chips (`MishkaGervaz.UIAdapters.Tailwind.multi_select/1`)
- Erasing the text of a `:search` relation filter clears the filter as the box loses the focus, or on Enter; the old pick came back. Another search left without a pick, and Escape, keep the pick, and so does a form's field (`MishkaGervaz.UIAdapters.Tailwind.search_select/1`)

# Changelog for MishkaGervaz 0.0.17

### Features:
- `field :labels, :nested do movable true end` lets a person put the rows of a nested list in another order: each row's head gets a "Move up" and a "Move down" button, one place a press, by mouse, touch or keyboard, and the focus follows the row (`Phoenix.LiveView.JS`). It works for an embedded list and for a list of maps, whose `on_validate` hook hears the new order as it hears an added row (`move_nested`, `MishkaGervaz.Form.Web.Events`)
- `focus_field` on `MishkaGervaz.Form.Web.Live` names the field a drawer, a sheet or a window opens the form on, such as the one a link says to change; it opened on the first field, over a `JS.focus/1` the page sent
- The menu of a table's row actions works with the keyboard as a menu does: it opens with the focus on its first item, Down and Up move through its items and round its ends, Home and End go to the first and the last, and Down on its trigger opens it (`MishkaGervaz.UIAdapters.Tailwind.dropdown/1`). An adapter that draws a popover menu of its own gets the same keys with `phx-hook={MishkaGervaz.UIAdapters.Tailwind.menu_hook()}`
- A form marks the control of a field in error with `aria-invalid` and names its error in `aria-describedby`, so a screen reader says that it is wrong and why. Every control says both, a calendar, a picker, a switch, cards, an upload, a key of a key map and a sub-field of a nested row included: the adapter's controls take `aria_invalid` and `aria_describedby`, `field_wrapper/1` takes `error_id` and `field_error/1` takes `id`, and a custom adapter's are given them too
- F8 moves the focus to the first button of a page's toasts, so a keyboard reaches an Undo at once, and the focus goes back to where it was when that toast leaves (`MishkaGervaz.Toast.toasts/1`)
- A `:date` or `:datetime` field takes `today`, the day its calendar marks and opens on, as a `Date` or a function of the form state, for a form about a place whose day is not UTC's; left out, it is the day in UTC as before (`MishkaGervaz.Form.Types.Field.DateTime.today/1`)
- A time a person types means the clock they see: `config :mishka_gervaz, :time_zone, {Module, :function}` names the function that returns the reader's time zone, and a `:datetime` field, also the one of a `:nested` row, shows and takes its value there, says the zone under it (`:time_zone_name` words it) and still holds and saves UTC. A calendar marks that clock's today, a `Date` as `min` or `max` is a day on it, and a `:date` or `:date_range` filter over a moment counts its days on it. A time summer time leaves out becomes the first one after it, one it tells twice the first of the two. With no function named everything is as before (`MishkaGervaz.Clock`)
- A form field takes `marks_dirty false`: another value in it is no change, so a person who only picked an option that opens other fields is not asked "Discard your changes?"; the value is saved as any other (`MishkaGervaz.Form.Entities.Field`)
- A bulk action's question names the row when one is picked: it asks with the title of the row's own action of the same kind ("Archive the page “About”?"), when that is a function of the row; it said "Archive the selected page?" (`MishkaGervaz.Question`)

### Dependencies:
- Needs ash 3.43.0 or newer, with its safety fixes

### Bug fixes:
- A pick stays when the person types in the next field at once. The browser posts the form as it was before the pick was drawn, and over a slow link the old value came back without a word: in a searched select, a combobox, a calendar, a searched key of a key map or key list, and in a table's searched relation filter, picked or cleared. A field the server emptied because it waits for another one (`depends_on`) stays empty the same way. The form posts how many picks its page had drawn, and the ones it had not are kept, also for `on_validate` and a save. A template that draws its table's filters with `render_filter/1` gets it by itself; one that draws its own `<.form>` or relation filter puts `<MishkaGervaz.LatePicks.mark picks={@state.picks} />` in it, and without it nothing changes (`MishkaGervaz.LatePicks`)
- A searched box names the option that was picked, also when the focus came back to it before the pick was drawn, as Tab brings it over a slow link: the box kept the name of the pick before, and a combobox posted that one again with the next change, or kept the letters typed before Enter picked an option. What the person has typed in the box since the pick stays (`MishkaGervaz.UIAdapters.Tailwind.search_select/1`, `MishkaGervaz.UIAdapters.Tailwind.combobox/1`)
- A searched box never shows an id for a name. A pick keeps its label while a search finds only other options, and the label is found for a value that came with the form or from the page (`put_values/2`) instead of from the list; a value nothing names is shown when it is a word, such as a model that is off the list, and an id leaves the box empty, or reads "—" as a chip of a `:search_multi` relation (`MishkaGervaz.Form.Web.Events.RelationHandler.name_picks/2`, `MishkaGervaz.Table.Web.Events.RelationFilterHandler`, `MishkaGervaz.UIAdapters.Tailwind`)
- What is typed in a create form stays when the page passes back, as `defaults`, what the form told it. A form whose values were again the ones it opened with, such as after a second pick, took them for new defaults and started over; now only a default the form does not hold yet does that (`MishkaGervaz.Form.Web.Live`). The words typed in a searched box also stay when an earlier search was left before the pick (`MishkaGervaz.Form.Web.Events.RelationHandler`, `"select"` and `"toggle"`)
- A checkbox that is shut looks shut: it is dimmed with its words and shows the "not allowed" cursor over the box and the label. "Select all" over an empty grid kept its dark words and the hand of a box that can be pressed (`MishkaGervaz.UIAdapters.Tailwind.checkbox/1`)
- "Select all" of a list with no row has nothing to pick: its box goes off and cannot be pressed, no bulk bar is drawn, and a bulk action that comes with no picked row does nothing; it said "All 0 selected" and offered the action. The box also goes off when a search finds none, or when the last row leaves while every row is picked, so a row that comes later is not picked by itself (`MishkaGervaz.Table.Web.State.settle_select_all/1`)
- With every row picked, a row unpicked by hand that a search then hides is no longer taken off the bulk bar's count: the bar said "0 selected" over a picked row, and the action's question the same (`MishkaGervaz.Table.Web.State.marked_ids/1`)
- A field that waits for another one (`depends_on`) opens whatever control that one is: cards, segments, a select, a multi-select, a switch or a typed value. Only a relation, a calendar, a combobox and a searched select opened it, so under any other parent it stayed shut on "Select Kind first" for ever. It is open from the start under a `default` and under the option a required select shows as picked, `load` finds the parent's value in `state.field_values`, and a new value empties it, as under a relation (`MishkaGervaz.Form.Web.Events.put_select_picks/2`)
- Two fields that load as a form opens both say so: the second one's load took the first one's "Loading options..." away (`MishkaGervaz.Form.Web.DataLoader`)
- A toast no longer covers the button at the foot of an open window: while a window stands in the middle of the screen, the toasts stand in the other bottom corner, at the start side (`MishkaGervaz.Toast.toasts/1`)
- An option is found by the name it shows: a translated label holds invisible direction marks around its values, so typing "before create" found nothing in a list that shows "Page: before create". Every search over a list in memory (a form's relation, `:select` and key picker, a combobox, a multi select, a table's filter) now leaves the marks out of the label and of what is typed or pasted (`MishkaGervaz.Helpers.search_text/1`); what is shown and saved stays as it was
- A filter that a page fixes or opens at `false` (`fixed_filters`, `MishkaGervaz.Table.Web.Live`) keeps the table to it. It was left out, so the table showed every row (`MishkaGervaz.Table.Web.Events.given_values/2`)
- The first ArrowDown in an open relation list goes to the option after the picked one: the picked option leads the list, so ArrowDown and Enter picked the same option again instead of another (`MishkaGervaz.UIAdapters.Tailwind.search_select/1`)
- The filter bar of a table with `show_total false` shows no total: it said "Showing 4" as soon as one page held every row (`MishkaGervaz.Table.Templates.Shared.render_filters/1`)
- A pick in a relation's list shows the errors of the fields that declare `live_errors` before a new record's first save, as typing does; a pick used to clear them (`MishkaGervaz.Form.Web.Events.ValidationHandler.unsaved_errors/4`)
- The open list of a `:search_multi` relation, on a form or in a table's filter, keeps its order while records are picked in it, so a second quick press lands on the row it aims at; a picked row used to move to the top at once. The picks lead the list when it opens again (`multi_select/1` of `MishkaGervaz.UIAdapters.Tailwind`)
- Taking a chip off a `:search_multi` relation leaves its list as it was, open or shut; it used to open the list (`MishkaGervaz.Form.Web.Events.RelationHandler`, `"toggle"`)
- A form in a drawer, a sheet or a window leaves the focus to an element marked `data-panel-focus` elsewhere in the panel's body, such as a list above the form. The form focused its own first field as it was drawn, so the panel scrolled past the list to the form (`MishkaGervaz.Form.Templates.Standard`)
- A picked row that is archived, brought back or destroyed elsewhere leaves the picks as it leaves the list, so the bulk bar counts only rows an action can reach; the row went and the bar still counted it. A row a filter hides stays picked, as before (`MishkaGervaz.Table.Web.Live`)
- The open list of a `:search_multi` relation lies right under its input, over the picks, and a pick scrolls nothing while the list is open: each new chip pushed the list down, so a quick second press landed on the row above. The closed look is the same (`MishkaGervaz.UIAdapters.Tailwind.multi_select/1`)
- A file whose type an upload does not take is refused with the types it takes ("File type not accepted. It takes: .pdf, .md"), read from the upload's `accept`; the sentence named none (`MishkaGervaz.Form.Web.UploadHelpers.upload_error_to_string/2`)
- A pick in the searched list of a `:search_multi` relation, on a form or in a table's filter, brings back every option: the browser empties the search box at a pick, pressed or with Enter, and the list stayed narrowed to words no longer there (`MishkaGervaz.Form.Web.Events.RelationHandler`, `"toggle"`, and `MishkaGervaz.Table.Web.Events.RelationFilterHandler.every_option/3`)
- A numbered page that rows leave takes in the rows that come after it: a page of 50 whose rows a bulk action all archived showed nothing over "4" until a reload, and the rows that moved up could not be reached. Only the missing rows are read, once after a burst, and drawn under the rows the page shows (`MishkaGervaz.Table.Web.DataLoader.fill_page/1`)
- A checkbox of the stock adapter is large enough to touch: its label is at least 44 px tall on a touch screen with words, and a box alone, such as the tick of a table's row, has 44 px square around it without taking more room; it was as large as its 16 px box (`MishkaGervaz.UIAdapters.Tailwind.checkbox/1`)
- A table's and a form's read is no longer stopped when its component leaves the page or the page closes: LiveView stops the task in the middle of its query, and each one cost the pool a connection, and a test its shared Ecto sandbox (`DBConnection.OwnershipError`). The read ends its queries and its answer goes nowhere; a table's total after realtime changes and a group's Load more are read so too (`MishkaGervaz.Messages.start_read/3`)
- A form that is drawn anew, because its record was read again or its changes were discarded, puts the new value in the input that has the focus too: LiveView leaves a focused input alone, so the old value stayed in it and the next save wrote it back (`MishkaGervaz.Form.Templates.Standard`)
- The confirm button of a question takes no click or tap in its first half second: below 640px the question is a sheet whose confirm can open under the finger that asked, so a double tap on a row's button also answered it. Enter answers at once as before (`MishkaGervaz.UIAdapters.Tailwind.question/1`)
- A calendar or list that grows while it is open in a window or drawer is scrolled into view again: on a month of six weeks its Clear and Done stood under the window's foot, so a click on them hit the foot's buttons (`MishkaGervaz.UIAdapters.Tailwind.date_input/1`, `search_select/1`)
- An error on a key of a map field that does not draw its keys is no longer named by a key that is an id or a path, such as `0193….sku SKU is there twice`: only a key that reads as a word names its message (`MishkaGervaz.Form.Templates.Standard`)
- A drawer, sheet or window gives the focus back when it closes on a page with more than one of them, and when the server opened it: every panel hears an Escape, and a closed one took the focus the open one was to give back, so the keyboard fell to the page's start (`MishkaGervaz.UIAdapters.Tailwind.window/1`)
- A toast with an Undo stays 20 seconds: it left after 8, often before it was read, and a late press landed on what lay under it; `ms:` sets its own time (`MishkaGervaz.Toast.push/4`)
- A table's `:relation` filter in `:static` mode over its own `resource` offers that resource's records: only a filter named after a `belongs_to` relationship was filled, so any other showed its empty choice alone. The options are read once, by the table's relation loader, as the reader, when the table's state is built; a filter with `depends_on` is left as it was (`MishkaGervaz.Table.Web.State.Helpers.load_static_options/2`)
- A `:static` relation filter set by the URL keeps its options: reading the label of its value used to empty the list, so the select showed the empty choice and could not be changed (`MishkaGervaz.Table.Web.State.Helpers.hydrate_filter/3`)
- A form's `:number` field over an integer attribute says "must be a whole number" when a fraction such as `1.5` is typed: the field's type was asked without the attribute's type, so the action's own "is invalid" was shown instead. A field type's `validate/2` now finds the type of the attribute the field writes in `:ash_type` of its config, so a `:json` field also says whether an object or an array is wanted (`MishkaGervaz.Form.Web.State.FieldBuilder.build_field_config/3`)
- A form of a record that is there already no longer says "is required" of an empty field the person was not in yet: a change of any other field showed every error at once, so a box that opened with a choice was refused before a word was typed. The field speaks once the person leaves it, and all of them from the first save on (`MishkaGervaz.Form.Web.Events.ValidationHandler.validate/5`)
- A save refused for a field that `visible` hides says so on the form, named by the field: a value typed before the person chose another way (an amount, then percent) refused the save with nothing on the screen (`MishkaGervaz.Form.Web.Events.SubmitHandler.error_fields/1`)
- The time of a toast with an Undo or a link starts as the browser has drawn it, not as the server pushed it, so a slow page takes no part of it (`MishkaGervaz.Toast.toasts/1`)
- More rows asked for while a filter, a sort or a new URL still loads, as the scroll of an `:infinite` table does by itself, no longer take that load's place: the table read the second page of the new list and never its first, so a filter with a few rows showed none. `load_more/2` and `load_earlier/2` do nothing while a load runs (`MishkaGervaz.Table.Web.DataLoader`)
- A refused save shows why under a tall text box too: for a `:textarea` and a `:json` field the move ends on the messages under the box, and Shift+Tab leads back into it. A browser scrolls only to the caret of a text box, so the messages stayed out of view and the save looked as if nothing had happened (`MishkaGervaz.Form.Templates.Standard.render_failed_save/1`)
- A table's `:date_range` filter takes in the whole of its last day, and a `:date` filter the whole of its day, over a field that holds a moment (`inserted_at`): the moment was compared with the date, so "to 31 January" left out all of the 31st but its midnight, and a `:date` filter found that midnight alone. A filtered table can show more rows, and a higher count, than before. A field that holds a date is as it was (`MishkaGervaz.Table.Types.Filter.DateRange`)

# Changelog for MishkaGervaz 0.0.16

### Features:
- `MishkaGervaz.Messages.carry_wrapper/2` registers a wrapper that `in_caller_locale/1`, `start_async/4` and `assign_async/4` run their work inside: a getter read in the caller and a `with_*` function given its value in the task, so state a library keeps behind its own API is carried by that API, such as Localize's locale with `carry_wrapper(&Localize.get_locale/0, &Localize.with_locale/2)`, without naming its process dictionary key
- `drawer/1`, `sheet/1` and `window/1` take `return_focus`, a selector of the element that takes the focus back when a panel drawn with `show` closes, such as the button whose event asked the server to open it; a panel drawn with `show` used to hand the focus to the page's `<body>` (`MishkaGervaz.UIAdapters.Tailwind.drawer/1`)

### Dependencies:
- Every requirement in `mix.exs` names the newest release on Hex: ash 3.42.1 and ash_phoenix 2.3.27 (they fix EEF-CVE-2026-137151, EEF-CVE-2026-141257 and EEF-CVE-2026-149224), spark 2.7.12, splode 0.3.3, jason 1.4.5, html_sanitize_ex 1.5.6, lazy_html 0.1.17, phoenix_live_view 1.2.18 (it fixes EEF-CVE-2026-134907, EEF-CVE-2026-144882 and EEF-CVE-2026-147458), the dev tools and earmark_parser 1.4.49 (ex_doc's parser)

### Bug fixes:
- A table mounted with `fixed_filters` keeps them when the URL changes: a tab, a filter or a search the reader picks patches the URL, and the table used to open only the URL's filters, so a page kept to one record (an eval suite's cases, a workflow's runs) dropped the record and its rows stayed as they were, or its read failed for a missing argument. The fixed values now stand over every URL, its own value for the same filter included (`MishkaGervaz.Table.Web.State.UrlSync.apply_url_filters/2`)
- A form's `:select` field in `:search` mode takes a value an `on_validate` or `before_save` hook writes into its params as its pick, as a relation drawn as a plain select does, so a form that accepts an exact id typed in the search box shows it and saves it; it used to keep only clicked options, and a click away from the box dropped the typed id before the save. An empty value leaves the pick to the clear button (`MishkaGervaz.Form.Web.Events.put_select_picks/2`)
- A form's `:select` field in `:search` mode keeps its pick when the picked option is picked again, as a native select does: it used to empty the field, so a person who opened the list and pressed the same option to be sure was told "is required" on the next save (`MishkaGervaz.Form.Web.Events.RelationHandler`, `"select"`); a relation's picker picked again still empties, and the clear button empties either
- Clearing a table's picks (`"clear_selection"`, as a page sends it after its own bulk action) no longer brings back a picked row that left the view: a row realtime had removed, such as one the bulk action archived out of the table's filters, stayed on screen in its old state until a reload. The picked rows the view shows are read again in one read of the table's own query and drawn unchecked, a row it no longer finds leaves the list, and a picked row the view does not show is not drawn; it used to read each picked row by id, one read a row, past the filters
- A search picker with `include_nil` (a form's relation or `:select` field in `:search` mode, a table's relation filter) no longer puts its empty choice above a typed search's matches, so typing a name and pressing Down and Enter picks the first match instead of the empty choice and clearing the field; the empty choice still leads the list no search narrows, and comes back when the box is emptied, a table filter's box too (`MishkaGervaz.Form.Web.DataLoader.RelationLoader.nil_choice/3`, `MishkaGervaz.Table.Web.DataLoader.RelationLoader.nil_choice/3`)
- A drawer, sheet or window takes no clicks from the moment its close starts, so a click during its 200ms fade reaches the page under its backdrop instead of being lost; opening it again takes clicks as before (`MishkaGervaz.UIAdapters.Tailwind.hide_drawer/2`, `hide_sheet/2`, `hide_window/2`)
- A realtime update heard in the same burst as `MishkaGervaz.Table.Web.Live.reorder/2`, such as the other file of a swap heard on the table's own topic, is no longer placed again after the redraw: the row the redraw read stands once, in its place, instead of moving to the top or the end, and a row the redraw leaves out stays out until Load more reads its page

# Changelog for MishkaGervaz 0.0.15

### Features:
- A table filter's `options` takes `fn state -> options end` beside a list and a zero-arity function: it is read once as the table mounts, with the table's state, so the options follow who is looking (`state.current_user`, its `site_id`, and `state.master_user?`), such as a site admin offered only their own site's languages and a master on every site offered every site's (`MishkaGervaz.Table.Web.State.FilterBuilder.resolve_state_options/2`)
- A `:combobox` field's `options` takes `fn state -> options end`, read with the form state each time the field is drawn, so its suggestions follow who fills the form and what it holds, such as the site a master picked in the form (`MishkaGervaz.Form.Types.Field.Combobox`); a list and a zero-arity function are still read once, at init
- `config :mishka_gervaz, :date_formatter, {Module, :function}` names the function that writes a date column's, a datetime column's and a media card's date, called with the value and the column's `Calendar.strftime/2` format, so an application writes month and weekday names in the reader's language; with none set the dates are written by `Calendar.strftime/2` as before (`MishkaGervaz.Helpers.format_date/2`)
- Any table filter counts its options with a `counts` function, a `:select` as well as a `:tabs`, read after each load and each burst of realtime changes under the table's other filters but not its own, into `filter_counts`; `fn query, context -> … end` also gets the context an `apply` function gets, and the function may hand back other facts of the same read, so a page draws summary tiles from the table's own read (`MishkaGervaz.Table.Web.DataLoader.count_filters/1`)
- `MishkaGervaz.Table.Web.Live.recount/1` asks a table to count its filters' options again without reading its rows, for a page that hears a change of another resource its counts read
- The `before_table` slot is given the table, `%{state: state, static: static, myself: myself}`, so a page draws from its state (a filter's counts) and sends it events such as `set_filter` (`MishkaGervaz.Table.Web.Live`)
- A `:multi_select` field takes `page_size`: it shows that many choices and every picked one, and a "+N more" press shows the rest in place (`Phoenix.LiveView.JS`, kept while the form redraws), so a list that grows with what is installed stays short (`MishkaGervaz.Form.Templates.Standard`)
- A form field of type `:time`, inferred for an Ash `:time` attribute: the browser's time input, its hours and minutes completed to the `"22:00:00"` a `:time` attribute takes, `ui` `step` the minutes between the times it offers, and an edit showing the stored time (`MishkaGervaz.Form.Types.Field.Time`, `MishkaGervaz.UIAdapters.Tailwind.time_input/1`)
- A table's `source` takes `read_in_process true` to read its rows in the LiveView's own process as it is drawn, the render before the socket connects included, instead of in a task: for a read that costs nothing, such as rows handed to `Ash.DataLayer.Simple` in memory, the rows are in the first paint and in the render that answers each filter, search, sort or page, with no loading state between (`MishkaGervaz.Table.Web.DataLoader.load_async/3`)
- A table answers `set_filter` with a filter's `name` and `value`: that filter takes the value, an empty one clears it, and every other filter keeps what it holds, so a custom template's tabs or chips beside its search box no longer clear the words typed in it, as the whole-form `filter` event does (`MishkaGervaz.Table.Web.Events`)
- A page mounting a table passes `filters`, the values it opens with by filter name, read when the component mounts and never again, so a table the page takes away and draws again (a tab shown again) opens with what the reader chose, which the page hears in the table's `on_filter` hook (`MishkaGervaz.Table.Web.Live`)
- A page mounting a table or a form passes `ui_adapter` (and `ui_adapter_opts`) to draw that mount with its own adapter, in place of the resource's `presentation ui_adapter`, so one resource shared by several libraries takes each library's look where that library mounts it; every other mount keeps the resource's (`MishkaGervaz.Table.Web.State.apply_presentation/2`, `MishkaGervaz.Form.Web.State.apply_presentation/2`)
- An adapter names its own pieces beyond gervaz's callbacks with `use MishkaGervaz.Behaviours.UIAdapter, pieces: [...]`, and an adapter that falls back to it passes them on and may override them, at every level of a chain of adapters (`MishkaGervaz.Behaviours.UIAdapter.pieces/1`)
- A relation field in `:search`, `:search_multi` or `:load_more` mode, and a `:select` in `:search` mode, takes `ui` `no_match_text`, the line its open list reads while a typed search matches nothing, so `empty_text` keeps meaning there is nothing to pick at all; `empty_text` when not set (`MishkaGervaz.UIAdapters.Tailwind.search_select/1`)
- A page that lists its rows itself, such as a log streamed as it is written, keyed by a field other than `id` and paged by its own keyset, draws a resource's table filters with `MishkaGervaz.Table.Web.FilterBar`: the table's template lays them out (`render_filters/1`), the page hands them their `values` (from its URL, say) on every render, and each change the reader makes sends the page `{:gervaz_filter, id, values}`; the filters that read rows of their own (`:relation`, a `:tabs` filter with `counts`) are left out. The filter form's values are read by `MishkaGervaz.Table.Web.Events.form_values/2`, `set_filter/3` and `given_values/2`, which the table uses too
- A `nested_field`'s `visible` takes `fn row -> boolean end` beside `true` and `false`, so a sub-field is drawn in some rows of a `:nested` field and not others, and shows again once its row's values take it (`visible fn row -> row["op"] != "empty" end`); a row where it is hidden leaves it out of its required check (`MishkaGervaz.Form.Types.Field.Nested.visible?/2`)

- `MishkaGervaz.Table.Web.FilterBar` keeps a `:relation` filter in `:search` or `:search_multi` mode: a combobox that searches as it is typed and shows "Load more" past `page_size`, so a page that lists its rows itself can offer a long list, such as a master's sites, without a plain select; a pick is told to the page as `{:gervaz_filter, id, values}`, and a value the page hands it is labelled with one read. A `:static` relation filter is still left out. `MishkaGervaz.Table.Web.Events.RelationFilterHandler.picked/3` takes a select, clear or toggle without reading the table's rows

- A form field's `ui` `extra` takes `fn state -> map end` beside a map, read each time the field is drawn, so an option the UI adapter reads follows what the form holds with no reload, such as a code field whose language is another field's value (`extra fn state -> %{code: state.form.params["language"] || "lua"} end`); a function that gives no map hands on none

- A table template that draws its rows in groups, such as the columns of a board, loads more of one group in place: its button pushes `"load_more_group"` with the group's name, the resource's `on_load_group` hook (`fn query, group, state -> query end`) narrows the table's read to that group, and the next page of its rows, less the rows shown, is added to the table's stream in one read; `state.groups` says by group how many rows it added and whether it has more, and a load that starts the list afresh empties it (`MishkaGervaz.Table.Web.DataLoader.load_group/3`)
- A page mounting a table passes `fixed_filters`, filter values it fixes for that mount, such as one record's rows on that record's page (`%{workflow: id}` on a `visible false` filter): "Clear filters" and `clear_filters` keep them, and they are not a filter the reader set, so the Clear button is not drawn for them alone and an empty table says its `message`, not its `filtered_message` (`MishkaGervaz.Table.Web.State.reader_filter_values/1`)
- A table's `on_template_switch` hook (`fn template_name, socket -> socket | {:halt, socket} end`) hears the template switcher's press; `{:halt, socket}` skips the table's own switch and read, so a page that owns its address (`url_sync` in `:read_only` mode) writes the template into its URL and hands the table the new `url_state`, and a filter, a search or a reload keeps the view

### Bug fixes:
- The media gallery leaves a thumbnail URL with a query (a signed URL, whose signature covers the query) and a `data:` URL as they are, instead of adding `?v=<updated_at>` to them; a plain path still gets its version (`MishkaGervaz.Table.Templates.MediaGallery`)
- A collapsible form group with no label hides its summary line, so a button of the form opens it (`MishkaGervaz.UIAdapters.Tailwind`)
- A search select in a form, and a multi select, put the picked label back in the box (empty with no pick) when Escape, a click away or Tab closes the list without a pick: LiveView kept the typed text of a box that still had the focus, so after Escape it read as a pick that was never made (`MishkaGervaz.UIAdapters.Tailwind.search_select/1`)
- A form's own relation loader (`data_loader do relation MyLoader end`) is used for a relation's search, focus, "Load more" and the label of a picked record, not only its first load: these read through the default loader before (`MishkaGervaz.Form.Web.Events.RelationHandler.relation_loader/1`)
- A DSL string's placeholders are Gettext's own, filled in the same lookup that translates the string: `page_info_format "Page %{page} of %{total}"` (also `%{count}`), and `%{count}` in a bulk action's `confirm` and in each string of its question, so they read right through a Gettext backend whose catalogue is MessageFormat 2, which reads `%{count}` as `{$count}` and a bare `{count}` as a literal; a placeholder with no value is kept as written. The `{page}`, `{total}` and `{count}` forms are gone (`MishkaGervaz.Messages.translate_text/2`)
- A refused save's sentence drawn on the form, such as an action's refusal of a picked file, is taken away by the next change to the form, a file chosen in its place included, and by removing the file, instead of staying while the person fixes what was refused; a save refused again says it again (`MishkaGervaz.Form.Web.Events.ValidationHandler.validate/5`, `MishkaGervaz.Form.Web.Events.UploadHandler.cancel_upload/4`)
- An error a failed save holds on a field the form does not draw for this reader in its mode, such as a `show_on :update` field on a create form or a `restricted` field for a site admin, is said on the form with its other form-level errors, instead of under a field that is not there, so the save no longer fails in silence (`MishkaGervaz.Form.Web.Events.SubmitHandler.error_fields/1`)
- A `:combobox` field narrows its list to the options whose label or value holds the typed text, case aside, shows at most 50 (the adapter's `limit` assign) with a line saying how many more there are, and says a typed value no option holds is kept, so a long list is found by typing (`MishkaGervaz.UIAdapters.Tailwind.combobox/1`)
- A table's search box and its `:text` filters read a value from the URL as plain text: a tag in it (`<script>`) is letters to find, no longer taken out, so a search for one no longer turns into no search and lists every row; HEEx escapes it where it is shown (`MishkaGervaz.Table.Web.UrlSync`)
- A table row with `row do event … end` sends that event, with its `payload` (or `%{id: …}`), to the page that mounts the table when it is pressed, from a button over the row that Tab reaches; its checkbox, caret and actions stay above it. The option was documented but did nothing. ([#69](https://github.com/mishka-group/mishka_gervaz/issues/69))
- A realtime table is handed a broadcast only on a topic it subscribed to itself, so a topic of the page that merely starts with the table's prefix (one record's topic, `prefix:<id>`) reaches the page's own `handle_info/2` instead of being taken, and stopped, by the table (`MishkaGervaz.Table.Realtime.forward/1`)
- With `Realtime.attach(halt: false)`, a page that also forwards a broadcast by hand from its `handle_info/2` no longer hands the table the same notification twice, so its `on_realtime` runs once
- With `Realtime.attach(halt: false)`, a broadcast is marked as handed only until the page's next message, so the same broadcast heard again right after (a page that does not forward by hand) reaches its tables again instead of being taken as handed already (`MishkaGervaz.Table.Realtime`)
- "Clear filters", `clear_filters` and the filter form's reset run the table's `on_filter` hook with the values left, as a filter does, so a page that keeps the filters (an export of what the table shows) no longer keeps the cleared ones; `remove_filter` and `set_filter` leave a filter the mount fixed (`fixed_filters`) as it is (`MishkaGervaz.Table.Web.Events`)
- A field drawn as a group of inputs (a key map, a key list, nested rows, cards) no longer has a red ring drawn tight round the whole group when it is in error; its message stays below it, and a key of a key map with an error of its own has its own input ringed, as a single input is (`MishkaGervaz.UIAdapters.Tailwind.field_wrapper/1` `:group`)
- An error a failed save holds on a `:hidden` field, such as an action's refusal said on an id the page hands the form, is said on the form with its other form-level errors, instead of under a field that draws none, so the save no longer fails in silence (`MishkaGervaz.Form.Web.Events.SubmitHandler.error_fields/1`)
- The open list of a `:search`, `:search_multi` or `:load_more` relation in a drawer, sheet or window floats over the fields under it again, as it does elsewhere, instead of taking its place in the panel body's flow and pushing them down; it stands at the level of the body's sticky Cancel and Save, which stay over it, and is still scrolled into view as it opens (`MishkaGervaz.UIAdapters.Tailwind.search_select/1`, `multi_select/1`, `load_more_select/1`)
- A toast with an Undo or a link is no longer taken away under the person's hand: while the pointer is on it or focus is in it its time does not run out, and when they leave its time starts again, whole; a toast with no action keeps its time. The browser says so through the toast's small `.Hold` hook (`MishkaGervaz.Toast`)
- A toast no longer outlives its time when no person is on it: the `.Hold` hook lets go when the tab is hidden or the window loses focus, a hold lasts at most 30 seconds (a touch screen, a pointer resting where the toast appeared), and a toast with an Undo takes the place of an earlier one with an Undo, so Undo toasts no longer stack (`MishkaGervaz.Toast`)
- A text, password or number input with a `ui` `prefix` or `suffix` is one box: the group holds the border, the corners and the focus ring, the input inside draws none of its own, and each unit is an addon split from the value by a line; a field in error turns the whole group's border red, the units with the input (`MishkaGervaz.UIAdapters.Tailwind.field_wrapper/1`)
- An input with a `ui` `prefix` or `suffix` fills its group's height, a number's or a text's that draws a box around its input too, so its value stands level with its units instead of at the top of the box (`MishkaGervaz.UIAdapters.Tailwind.with_units/1`)
- A form's groups, and the groups of each step of a wizard or tabs form, stand apart by the gap the rows of a group keep (`data-role="gervaz-form-groups"`), so a group's first label no longer touches the last field of the group above it (`MishkaGervaz.Form.Templates.Standard`)
- A site user's table no longer reads for another site's change of a resource it follows with `also`: the change is dropped before its `rows` is asked when its record's multitenancy attribute holds another site, as the table's own resource's changes already were, so an `also ... slide_in: true` costs no query for other sites; a master's table still follows every site
- A form's save with a file still on its way, or one its upload refused, no longer crashes the LiveView ("cannot consume uploaded files when entries are still in progress"): the save is refused and the upload's field says why (`MishkaGervaz.Form.Web.UploadHelpers.unfinished_uploads/2`). A file chosen in place of one a failed save kept takes its place as a browser sends it; a test sends the form's change with `render_change/2` before `render_upload/3`, as a browser does

# Changelog for MishkaGervaz 0.0.14

### Features:
- A table's `realtime` takes `events`, the event names of the topics it subscribes to (`prefix:<event>` and `prefix:<site_id>:<event>`), for a resource that publishes under words of its own such as `publish_all :update, [:site_id, "changed"]`, and each `also` takes its own `events` the same way; the three Ash ones stay the default (`MishkaGervaz.Table.Realtime.topics/3`)
- Inside Mishka CMS, MishkaGervaz needs no Gettext config: with no `:gettext_backend` of its own, it
  translates through `MishkaCmsCore.Gettext` once the site names its catalog with
  `config :mishka_cms_core, :gettext_backend`, and through `MishkaGervaz.Gettext` outside Mishka CMS
  (`MishkaGervaz.Messages.backend_for/2`). Its own `:gettext_backend` still wins.
- A page chooses the steps of a wizard or tabs form it mounts: `navigation` (`:sequential` or
  `:free`) in place of the resource's, so one resource is drawn as steps in order while a record is
  made and as free tabs once it exists; `step`, the step the form opens on, from a URL say, with the
  steps before it counted as done; and `notify_step={true}`, which sends the page
  `{:form_step, id, step}` each time the form moves to another step
- A wizard step says `save true` to have its Next save what the form holds, a create first and an
  update after: the page is sent `{:form_saved, mode, record}` and the form opens the saved record
  for editing on the next step, so a reader who leaves half way keeps a draft. A render of the page
  made before it heard the save, passing the `record_id` it passed before, leaves the form on the
  saved record, so no empty first step is drawn in between. An update save of a form mounted with
  a `record_id` keeps the step or tab it was made on, where before the form went back to its first
  step
- A page adds its own markup to one step of a wizard or tabs form with an `:in_step` slot naming the
  step: it is drawn in the step's panel after its groups, inside the one form, and given the form
  as the `:body` slot is
- A `:key_list` field names each row by what it holds with `row_label`: a key, `row_label :currency`,
  whose value the row's head reads, so a list of amounts reads "USD" and "EUR" rather than "1" and
  "2", or `fn row -> label end` / `fn row, index -> label end`. A row whose label is empty, a new
  row, reads "New" until its key is chosen, every row without the option reads its number, and the
  label names the row's group for a screen reader. A `:select` key's empty choice reads "Choose"
  when it sets no placeholder or one that names one of its options, so it never looks chosen
- A table follows the notifications of other resources with `also` in its `realtime` section,
  `also MyApp.Order, rows: fn notification -> notification.data.customer_id end`, and subscribes to
  their topics: the rows `rows` names are read again through the table's read and filters, drawn
  in their place or taken out of the list, and an id of a row not shown is ignored. A page does the
  same itself with `MishkaGervaz.Table.Web.Live.touch(table_id, ids)`. A table that only follows
  other resources needs no `prefix` of its own, and the page's process subscribes to each topic
  once, however many of its tables follow it
- `also ..., slide_in: true`, and `touch(table_id, ids, slide_in: true)`, read the ids of rows the
  table does not show too, in the same one read: a row the other resource's change brings into the
  view, a refund on an order the table did not list yet, slides in first with the highlight of a
  created row, and one the table's read does not return stays out. Off by default
- `MishkaGervaz.Table.Realtime.attach(socket)` in a page's `mount/3` hands the realtime broadcasts
  of its tables to them, a `%Phoenix.Socket.Broadcast{}` or `%{topic: _, payload: _}` by its
  topic's prefix and a bare `%Ash.Notifier.Notification{}` by its resource, so a page writes no
  `handle_info/2` for table realtime. It stops each broadcast it hands on; `halt: false` lets the
  page's own `handle_info/2` see it too, and a message no table follows goes on to the page.
  `MishkaGervaz.Table.Realtime.forward/1` does the same from a page's own `handle_info/2`
- A `:tabs` filter draws its options as tabs, or as segments with `style :segments`, each with the
  count of rows behind it, an All option first (`include_all`), as radio inputs in the table's
  filter form, so a list's status tabs are one of its filters and follow the URL. The counts are
  read in a task after the rows, and after each burst of realtime changes, under the table's other
  filters but not the filter's own value: one `Ash.aggregate/3` call counts every option, or
  `counts fn query -> %{value => count} end` counts them with an aggregate the resource gives
- Every gervaz button that sends the server an event shows it is working and cannot be pressed
  twice: the form's submit, Next and Back, Discard, Cancel, the question window's confirm, row and
  bulk actions, Load more and Load earlier, the pager's buttons and a toast's Undo take no pointer
  while LiveView marks them `phx-click-loading` or `phx-submit-loading`, and read a working word
  beside a spinner, stacked in the button's place so it keeps its width and its icon and shown
  after 150 ms. The word is the submit button's `loading_label` ("Saving…" by default, and
  "Uploading…" while a chosen file has not finished uploading), a step's `ui do loading_label ...
  end` for its Next ("Saving…" on a step that saves, "Working…" on any other), `discard`'s `loading_label`, a row or bulk action's `ui do
  loading_label ... end` and a question's `loading_label`, each "Working…" by default. A drawer's,
  a sheet's or a window's `:actions` and `:footer` dim the page's own buttons the same way, and a
  form's dropzone takes no file while its files upload or the form saves.
  `MishkaGervaz.UIAdapters.Tailwind.working/1` and `working_class/0` give a custom template's
  buttons the same look. No `phx-disable-with` is used, so a button's icon is never lost
- A form `:relation` field in `:search`, `:search_multi` or `:load_more` mode names the line its
  open list reads with no option: `ui do empty_text "No categories yet" end`, or
  `fn -> gettext(...) end`, translated as its placeholder is, "No records found" when not set. The
  adapter's `search_select/1`, `multi_select/1` and `load_more_select/1` take it as `:empty_text`
- A drawer, sheet or window draws its head's `:icon` through the UI adapter's own `icon/1`, given
  as `:ui`, so an adapter with its own icon set has its names drawn in the tile; an adapter made
  with `use MishkaGervaz.Behaviours.UIAdapter` passes itself. Its head, tile, icon, title, sub
  line, body and foot take `:head_class`, `:tile_class`, `:icon_class`, `:title_class`,
  `:sub_class`, `:body_class` and `:footer_class`, so an adapter draws its own head (a larger tile
  and title, say) and a footer bar with `assign_new/3` before `super/1`, keeping the stock ids,
  roles, `show_window/2`, `hide_window/2` and Escape handling
  (`MishkaGervaz.UIAdapters.Tailwind.window/1`)
- A `:tabs` form whose tabs open freely draws Next with `free_next true` in its `layout`: it
  stands beside the submit button on every tab but the last, opens the next tab and saves nothing.
  The adapter's `step_navigation/1` draws it with `next_submits: false`, a plain button sending
  `next_step`; a `free_next` on a form that is not `:tabs` is refused at compile time. A page that
  mounts the form with `submit={:external}` and draws its own buttons, one bar in a window's
  `:footer` with a note, Cancel, Next and its submit button say, opens the next tab with
  `MishkaGervaz.Form.Web.Live.next_step/2` and draws Next while
  `MishkaGervaz.Form.Web.Live.step_after/2` names a tab
- A field's label takes its own classes without the rest of its wrapper changing: a field's `ui`
  `label_class`, else the `label_class` of the form's (or the domain's) `presentation` `theme`,
  which was declared and never drawn, else the UI adapter's own. The adapter's `field_wrapper/1`
  takes `:label_class`, so an adapter sets its own label with `assign_new/3` before `super/1`
- A drawer, sheet or window takes `:close_class` for its close button, and draws the button's icon,
  `:close_icon` (`"hero-x-mark"`) with `:close_icon_class`, through the adapter's `icon/1`
  (`MishkaGervaz.UIAdapters.Tailwind.window/1`)
- A drawer, sheet or window takes `:radius_class` for its corners, in place of the stock ones, so
  an adapter rounds them its own way without forcing a class over them; `:class` still sets its
  width (`MishkaGervaz.UIAdapters.Tailwind.window/1`)
- A drawer, sheet or window takes `footer_fill: false` to leave its foot's children as drawn on a
  phone; by default, as before, below 640px each grows to share the row and stands at least 48px
  tall (`MishkaGervaz.UIAdapters.Tailwind.window/1`)
- The tabs of a `:tabs` form take `:tab_class` for their shape and type, the current tab's
  underline colour kept (`MishkaGervaz.UIAdapters.Tailwind.step_indicator/1`), and a field's help
  text takes `:description_class` (`MishkaGervaz.UIAdapters.Tailwind.field_wrapper/1`); an adapter
  sets each with `assign_new/3` before `super/1`
- A `:select` field with `mode :search` is drawn and works as a relation's search picker over its
  own `options`, a list or a function as a native select takes, for a list too long for a native
  select such as countries or currencies: the same `search_select/1` and `.SearchSelect` hook, a
  search of the option labels without regard to case, a page of `page_size` options at a time
  with Load more (15 when not set), the picked option kept with its label (a record's value and a
  mount's `defaults` included), its value posted with the form as `form[<field>]`, and the
  click-away rule of a relation (a shut list changes nothing). A `:relation` with `options` and no
  `resource` in a paged mode is paged the same way, where it showed every option before, and a
  bare value a function gives is its own label. `page_size` has no default of its own: a
  relation's records are still read 20 at a time
- A `:select` key of a top-level `:key_map` field, or of each row of a top-level `:key_list` field,
  takes `mode: :search` (and `page_size:`) and is drawn as the same search picker, its value
  posted under the row's own name (`MishkaGervaz.Form.Web.Events.KeyPickerHandler`); typing in
  its search box searches without validating the form, so a new row that holds nothing yet stays
- A search picker of a field that is not required, a `:relation` in `:search` mode or a `:select`
  in `:search` mode, draws a clear button (×) at the end of its box while a value is picked: it
  sends the relation's `clear`, reads "Clear" to a screen reader, is 44 px wide on a touch screen,
  and hands the focus back to the emptied box. A required field draws none. The adapter's
  `search_select/1` draws it with `clearable: true`

### Bug fixes:
- A key map that is a field of its own posts its toggles, checkboxes and numbers typed, as one inside a nested row does: `%{"follow" => true, "timeout_ms" => 750}`, not `"true"` and `"750"`, and a toggle left off is dropped instead of stored as `"false"`
- A `:key_list` row Add just put in stays drawn while it is filled: a validate keeps a blank row, and only a save drops a row still blank then, where before the first validate took it away (`MishkaGervaz.Form.Types.Field.KeyList`, `MishkaGervaz.Form.Web.Events.Helpers.parse_typed_params/4`)
- A table deletes a row only when it shows a `:destroy` row action, among its row actions or a dropdown's items: a `"delete"` or `"destroy"` event sent to any other table, by hand or through `row_action`, deletes nothing; `"unarchive"` and `"permanent_destroy"` likewise run only for a table that shows an `:unarchive` or a `:permanent_destroy` row action (`MishkaGervaz.Table.Web.Events`)
- Enter in a table's filter form filters the rows as a change does and keeps every filter, where before the browser posted the form and reloaded the page without them (`MishkaGervaz.Table.Templates.Shared`, `MishkaGervaz.Table.Templates.MediaGallery`)
- A page size read from the URL is held to what the table's own page size picker allows: no more than its `max_page_size`, and its default page size for one its `page_size_options` do not offer (`MishkaGervaz.Table.Web.UrlSync.apply_url_state/2`)
- A long title or sentence with no space in the question window wraps inside the window instead of widening it (`MishkaGervaz.UIAdapters.Tailwind.question/1`)
- A table whose page hands it no `url_state` keeps its rows when the page renders it again for a reason of its own, where before each such render read the rows again from the database; a row that arrived over realtime while that read ran was dropped for it, so it never showed (`MishkaGervaz.Table.Web.Live`)
- A form holds changes only while a value differs from what it held before its first change,
  whatever event got it there: a combobox's pick of the value it already holds, a list row or a
  key list row added and left empty, or a calendar's pick of the day the date already holds no longer tells a page
  with `notify_dirty` that the form holds changes, so its "Leave site?" guard stays unarmed. A file an upload took in
  and not saved still counts, and so does one on its way
- Escape pressed while a `:search` or `:search_multi` relation list in a drawer, sheet or window is open closes only that list, wherever the focus is; with no list open it closes the panel as before. While its list is open the `.SearchSelect` hook listens for keydown on the window in the capture phase, ahead of LiveView's window bindings, and stops the Escape there; the panel's own Escape binding is unchanged (`MishkaGervaz.UIAdapters.Tailwind.search_select/1`, `multi_select/1`)
- An upload drop zone holds its hidden (`sr-only`) file input in a positioned box, so the input no longer stands against the page's body and makes the whole window scroll past its bottom (`MishkaGervaz.UIAdapters.Tailwind.upload_dropzone/1`)
- A `:string_list` field hands its UI adapter the field's `ui` `extra`, and the form takes `set_list_item` (field, index, value) to fill one row, so an adapter can draw each row as a richer control such as a picture field with a media library
- A `:json` field takes `empty` (`[]` or `%{}`), the value it draws as a blank box, so a field whose attribute defaults to an empty list or map reads as empty instead of `[]`
- A `:string_list` field's Add puts the cursor in the last row when that row is still empty, instead of seeming to do nothing, and is off at the field's most items (`max_length`, taken from its array attribute's `max_length` constraint when left out) with "Up to N" beside it (`MishkaGervaz.UIAdapters.Tailwind.string_list_input/1`)
- A `:string_list` field's Add is decided by the server from the rows it holds, which the row just typed in reaches first: Add pressed right after typing appends a row instead of taking the typed row for an empty one and running the next text into it; with the last row still empty the server adds none and puts the cursor in it (`MishkaGervaz.UIAdapters.Tailwind.string_list_input/1`, the form state's `list_focus`)
- A `:string_list` field's Add that appends a row puts the cursor in that new row, as it does in an empty last row it keeps, and the button reads its label alone, so the default "+ Add" and a label such as "+ Add an image" show one plus instead of an icon and a second one (`MishkaGervaz.UIAdapters.Tailwind.string_list_input/1`)
- A drawer's, sheet's or window's body keeps a field the focus moves to clear of a form's sticky tabs and submit row: the field a refused save focuses is scrolled into view with its label above and its error under it, where before the error could sit behind the submit row (`MishkaGervaz.UIAdapters.Tailwind.drawer/1`)
- A `:search_multi` relation's pick, pressed or with Enter, empties the search box at every width and leaves the list open for the next pick; before, a box that kept the focus through a press on a touch screen kept its text, as LiveView does not change the text of a focused box (the `.SearchSelect` hook, `MishkaGervaz.UIAdapters.Tailwind.multi_select/1`)
- A refused save pressed with the submit button now moves the reader to the first field with an error: the move comes in an update after the save's reply, where before LiveView gave the focus back to the button as it applied the reply, which in a drawer, sheet or window also scrolled the body so the field sat under the form's sticky tabs (`MishkaGervaz.Form.Web.Live`, the form state's `failed_focus`)
- A searched relation field (`:search`, `:search_multi`, `:load_more`) a page empties with `MishkaGervaz.Form.Web.Live.put_values/2` drops the options its list held, the picked one among them, so its list is read again on the next open and never offers the pick the page took out, such as a product of a site no longer chosen
- A `:search` or `:search_multi` relation field with no `placeholder` of its own reads "Search..." in its box, where before it read nothing (`MishkaGervaz.Form.Types.Field.Relation`)
- A `:search` relation's open list, while text is typed, shows the picked option only when the search found it or its label holds the text, so a search that matches nothing reads the empty text instead of the picked option alone (`MishkaGervaz.UIAdapters.Tailwind.search_select/1`)
- A `:search_multi` relation's open list does the same while text is typed: a picked option is listed only when the search found it or its label holds the text, so a search that matches nothing reads the empty text, and the chips under the input still show every pick (`MishkaGervaz.UIAdapters.Tailwind.multi_select/1`)
- Escape pressed while the Save button's menu of other ways to create (`submit_alternatives`) is open closes only that menu: its `.AltMenu` hook takes the key on the window in the capture phase, so a drawer or window around the form does not close or ask to on the same key (`MishkaGervaz.Form.Templates.Standard`)
- A question window (`MishkaGervaz.UIAdapters.Tailwind.question/1`) takes the keyboard as it opens: the focus moves to its answer field, else its first button, Tab stays inside it (`focus_wrap`), and its `.QuestionFocus` hook gives the focus back to the element that had it when it closes, so a keyboard or screen reader user is in the question and not in the page or window behind it
- Escape pressed right after typing in a drawer, sheet or window asks "Discard your changes?" as a later Escape does: the panel's Escape first sends the focused field's typing still waiting on its debounce (a `Phoenix.LiveView.JS` blur on the field, which keeps the focus), then the close, so the server knows the form holds changes. It is the panel's own `phx-window-keydown` and needs no hook, so a page whose LiveSocket loads none of gervaz's hooks, a site's public page say, draws a drawer with no "unknown hook" error (`MishkaGervaz.UIAdapters.Tailwind.drawer/1`)
- A `:search_multi` relation's search input is a `role="combobox"` with `aria-autocomplete`, `aria-haspopup`, `aria-controls` and `aria-expanded` over a `role="listbox"` with `aria-multiselectable="true"`, each option a `role="option"` saying with `aria-selected` whether it is picked, as a search select's is. ArrowDown and ArrowUp move a highlight through the open list and Enter toggles it (`MishkaGervaz.UIAdapters.Tailwind.multi_select/1`)
- A window's body takes the window's rounded bottom corners, so the strip under a sticky submit row no longer pokes past them.
- A create form's validate fills the same `defaults` a save does (a hidden parent id among them), so a check that reads one says its error while the author types; a field the author empties stays empty.
- The close button of a window that draws no head stands beside its body's scrollbar instead of
  over it: it sits in a corner that keeps the scrollbar's room
  (`MishkaGervaz.UIAdapters.Tailwind.window/1`)
- A `:load_more` or `:infinite` table's "Showing 1–3 of 3" counts the rows the view shows: a row
  that comes in over realtime, or moves into the list, raises its last row, and a row taken out
  of the list before it was shown no longer lowers it, where before it read "Showing 1–2 of 3"
  with three rows drawn (`MishkaGervaz.Table.Templates.Shared.range_label/1`)
- A form's `cancel` button is drawn as the form opens on a create as on an edit, where before a
  create form showed no Cancel until something was typed. `discard` still shows only while the
  form holds changes
- A form `:combobox` field shows it has a list to pick from: the chevron a select draws sits at
  its input's end, with room kept so typed text never runs under it, and the input is a
  `role="combobox"` with `aria-haspopup="listbox"` over a `role="listbox"` of options, as a search
  select's is. ArrowDown and ArrowUp move a highlight through the open list and Enter picks it;
  with none highlighted Enter submits the form as before, keeping the typed value
  (`MishkaGervaz.UIAdapters.Tailwind.combobox/1`)
- A `:segments` tabs filter in the filter toolbar is never wider than the toolbar: on a phone its
  options wrap onto more rows inside the table's frame, where before the frame cut them off
- A toast no longer covers the buttons of an open drawer or bottom sheet: while one is open the
  toasts rise above its foot and a gervaz form's submit row in it (a window in the middle of the
  screen lifts them only on a phone, where it is a bottom sheet). The adapter's drawer, sheet and
  window mark the page's `<body>` with `data-gervaz-panel` while open, and every close takes the
  mark away (`MishkaGervaz.Toast.toasts/1`, `MishkaGervaz.UIAdapters.Tailwind.drawer/1`)
- A form field it does not draw reads nothing: a relation field `restricted` for the reader
  (`restricted true` for a user who is not a master) or shown in another mode (`show_on :create` on
  an edit) no longer looks up the label of its value or loads its dependent options when the form
  opens, which cost a query each (`MishkaGervaz.Form.Web.State.Helpers.drawn?/2`)
- A read asked for again while it runs is no longer cancelled: a table's page read and filter
  counts and a form's record, relation options and relation search keep the running read, run the
  newest ask once it has answered, and draw only that one (`MishkaGervaz.Messages.start_read/3`,
  `read_answered/2`). A read cancelled in the middle of a query dropped its database connection,
  and in a test it ended the shared Ecto sandbox (`DBConnection.OwnershipError`)
- A table that keeps a count (`:numbered`, or `show_total true`) reads a first page that holds its
  whole list with no count query: the total is the number of rows read, so a short list costs one
  query. A full first page, a later page and Load more are counted as before
- A toast is read once by a screen reader: the toasts' container is the page's one polite live
  region, and a toast inside it no longer carries a `role="status"` of its own
- `MishkaGervaz.Table.Web.Live.reorder/2` draws a row that is still arriving: a page that hands the
  table a new row as a realtime notification and asks for it in order at once sees it where the
  order puts it, also just past the rows shown, where before the row was left out
- A window a page closes when its form is saved fades out over the values that were saved: the
  save's own render keeps them, with no error left on it, and the form starts over in a later
  render, which LiveView holds until the fade ends. Before, the form was emptied in the save's
  render and the window faded out over an empty form
- A drawer, a sheet or a window focuses the first field of its body as it opens, so what the reader
  types goes there at once; a body with no field takes the focus at its own top. Before, the close
  button took the focus, so typing went nowhere. The close button is still reached by Shift+Tab
  and Escape, and closing scrolls the body back to the top, so it opens at the top again and not
  where the reader left it
- A gervaz form with tabs or steps in a drawer, a sheet or a window puts the reader in the first
  field of its current tab or step as the panel opens, and not on its tab or step buttons: the
  current step is marked `data-panel-focus`, and the panel focuses the first field of an element so
  marked in its body
- The field a drawer, a sheet or a window focuses as it opens keeps the focus once the panel's
  transition ends. Before, LiveView's focus wrap moved the focus to the panel itself at that moment,
  since the panel had a `tabindex`, so typing went nowhere
- A gervaz form in a drawer, a sheet or a window that its opener starts over with `reset` keeps the
  reader in its first field: the form drawn anew focuses the field the panel focused as it opened,
  the first field of its current tab or step or its own first one, and an edit takes the focus the
  same way once its record has loaded. Before, the open focused the old form's field, the start
  over drew a new `<form>` in its place and the focus fell to the page, so typing went nowhere
- A form whose page refreshes its `defaults` while it is open keeps what was typed, its errors and
  the tab or step it is on, and its notices and options read the new values. It starts over only
  as a create form with no changes, when a field's own default is among what changed. Before, any
  change to `defaults`, such as a product's name or a count the page passes for a notice, started
  the form over on its first step and threw away what was set on the others
- A form that reads the record it is on again, after an update save, a Discard or a start over,
  keeps drawing its steps, the step it is on and the page's `:in_step` entries until the record
  arrives, and the fresh form takes their place then. A live component in an entry, a table with a
  stream say, keeps its rows. Before, the form drew its loading state in between, so every step
  flickered and a live component in an entry came back empty. A save sent in between does nothing
- A save, Next or answered question a form drops while it reads its record again is told to a page
  mounted with `notify_busy={true}`, as `{:form_busy, id, :submit}` or `{:form_busy, id, :next_step}`,
  so a page that keeps something for that save, the kind of save a button asked for, lets go of it
  and a later save does not act on it. The press is dropped, never run once the record arrives: it
  was made on the form as it was before, a second press of a save already made or a save of values
  a Discard put back
- Cancel on an edit with no `on_cancel` hook puts back the record's saved values and stays on the
  record, on the step or tab it is on. Before, it threw the record away and returned the form to an
  empty create form
- An uploaded file is copied to a random name in the temp folder, never to one built from the
  client's file name, and the action gets the client's name only as data, the part after its last
  `/` or `\` with control characters taken out. Before, a client name such as `../../etc/passwd`,
  `docs/readme.txt` or `<b>x</b>.txt` went into the temp path, so the copy failed and the save
  crashed the LiveView
- A save that fails keeps the files dropped on the form, so the next save hands them over, and a
  file removed after it is not handed over again. Before, the failed save used the files up: the
  next save handed the action a file that was gone, and removing or dropping it again left the
  form unable to save. A save that goes through no longer crashes the LiveView as the form starts
  over while it lets its files go
- An upload says how many files it takes ("You can add up to 5 files") when more are dropped, and
  names each empty file the browser left out ("This file is empty: notes.txt"), dropped or chosen
  with the file picker; its errors are
  translated. Each file's remove button carries an `aria-label` that names the file. Before, an
  empty file vanished with no word and the remove buttons had no name a screen reader could read
- A wizard or tabs form that moves to another step, by Next, Back, a tab or a `step` the page
  passes, focuses the first field of the step it moved to. Before, the button pressed went away
  with its step and the focus fell to the page
- A `:tabs` form whose steps open in order keeps every tab open on a saved record, however it is
  opened and wherever it moves, and never draws the tab shown as disabled: Back counts the step it
  lands on as visited. Before, opening a saved record on its first step, or a step save that read
  the record again, locked the later tabs, and Back after a jump forward could land on a tab drawn
  shown and disabled at once
- The tab strip of a `:tabs` form scrolls the current tab into view as the form moves, so on a
  phone, where the strip scrolls sideways, the tab shown is never off the edge. It scrolls the
  strip alone, never the page
- A form changed back to where it started holds no changes: a typed change compares what the form
  holds with what it held as the first change arrived, so text typed and put back, or a
  multi-select ticked and unticked again, no longer asks "Discard your changes?" and tells a page
  with `notify_dirty` it holds none. A file waiting on an upload still counts as a change. Values
  compare the way a browser sends them: a required select with no empty choice holds the option it
  shows first, and a field a page gave in `defaults` holds what is typed over it
- A text or number input whose value a save refused keeps what was typed while the error stands
  under it: "1e5" refused stays "1e5" rather than the "100000" it was read as
- The open list of a `:search_multi` relation closes on Escape wherever the focus is, a clicked
  option included, and the focus goes back to its search input
- The open list of a `:search`, `:search_multi` or `:load_more` relation in a drawer, sheet or
  window takes its place in the panel body's flow (at most 15rem tall) and is scrolled into view
  as it opens, so on a phone it no longer hangs past the sheet's body over its sticky Cancel and
  Save; a `:search_multi` field's new chip is scrolled into view too, instead of sitting under those
  buttons until the body is scrolled (`MishkaGervaz.UIAdapters.Tailwind.search_select/1`,
  `multi_select/1`, `load_more_select/1`)
- The tab strip of a `:tabs` form draws its line as an inset shadow at its own bottom and its tabs
  no longer reach a pixel below it, so the strip no longer scrolls up and down and shows no stray
  scrollbar beside its tabs; the current tab's underline still covers the line
  (`MishkaGervaz.UIAdapters.Tailwind.step_indicator/1`)
- A form field's `ui` `wrapper_class`, declared and documented but never drawn, is given to the UI
  adapter's `field_wrapper/1` as the wrapper's `:class`, in place of its own
- An error on one key of a `:key_map` field, worded as Ash words an error inside a map
  (`field: :url, path: [:settings]`), is drawn under that key's own input, joined to the key's
  label, while typing and after a refused save. Before, it showed nothing while typing and, after a
  save, showed under the whole field named after the field, so a page had to put the key's name into
  the message itself (`MishkaGervaz.Form.Web.Events.SubmitHandler.format_form_errors/1`)
- The `presentation` `theme` options that were declared and never drawn are drawn: `form_class` on
  the `<form>`, `field_class` on every field's control in place of the UI adapter's classes, and
  `error_class` on the box of a field's error messages (`field_error/1`'s `:class`, given through
  `field_wrapper/1`'s new `:error_class`); a field's `ui` `class`, never drawn either, is its
  control's and wins over `field_class`
- An error on a key named by a string (`field: "url", path: [:settings]`) is drawn under that
  key's input too, and a field type of its own that draws a map's keys says `key_errors?/0` to
  get each key's errors in `assigns.key_errors` and draw them under the key, rather than under the
  whole field (`MishkaGervaz.Form.Behaviours.FieldType`)

### Dependencies:
- Needs Ash 3.39.1 or newer: Ash 3.38.1 and older have security advisories (EEF-CVE-2026-135701, EEF-CVE-2026-126333, EEF-CVE-2026-137159)
- ash 3.38.1 => 3.39.1
- ecto 3.14.3 => 3.15.0
- gettext 1.0.2 => 1.1.0
- igniter 0.8.6 => 0.9.0
- lazy_html 0.1.15 => 0.1.16
- yaml_elixir 2.12.2 => 2.13.0

# Changelog for MishkaGervaz 0.0.13

### Features:
- A refused save moves the reader to the first field with an error, in the order the form draws
  them: the field is focused and scrolled into view, and a collapsed group or another step that
  holds it opens first. A refusal no field shows moves the reader to the message above the submit
  row. It runs on `Phoenix.LiveView.JS`, so the page needs no hook
- A form mounted with `notify_failed={true}` sends its page `{:form_failed, id, failure}` each time a
  save is refused, `failure` being `%{mode:, fields:, messages:}`, for a toast of the page's own
- A `:number` or `:range` field that names no `min` or `max` takes the `min` and `max` constraints of
  its attribute, as a text field takes its `max_length`
- A form group draws its `ui` `description` under its label

### Bug fixes:
- An error under a field names the field: "is required" under Name reads "Name is required". A
  message that already ends a sentence is shown as written (`MishkaGervaz.Errors.label_message/2`)
- A number past its `min` or `max` shows one sentence that names the limit, "Seats must be 10 or
  less" or "Price must be 0.50 or more", where before it read "is too large" or "is too small"; the
  action's own sentence for the field still comes first
- A `:text`, `:textarea` or `:password` value past its `max_length` is refused in words, "Name must be
  20 characters or fewer", where it was accepted when it got past the input's `maxlength`
- A `:text`, `:combobox` or `:string_list` value that holds an HTML tag, such as `<b>Ann</b>`, stays
  as typed and is refused with "must be plain text, without HTML tags"; before, the tags were
  removed under the reader and the changed text was saved. A bare `<` or `>` is text and is taken. A
  custom field type refuses a value in `validate/2`, not by rewriting it in `sanitize/2`
- A `:number` field is a text input with the phone's decimal keyboard, so a typed `3-1` reads "must
  be a number"; before, the browser sent it as an empty value and the form said "is required"
- A required field's text, password, number, textarea or select input carries `required`, and every
  form is `novalidate`, so the browser never shows a message of its own or blocks a save: each
  message comes from the form, under its field, in the reader's language
- A form group with neither a label nor a description starts with its fields, with no gap above them
- On a tablet (641px to 980px) a table's rows are cards with their values in two columns, the
  checkbox and the actions on lines of their own, so a card is half as tall; on a phone they stay
  one column
- A toast with the same words as one already shown takes its place, so a button pressed twice shows
  its sentence once, with its time starting again
- On a touch screen a switch, a choice card and a segment of a segmented control are pressed over
  their whole area, at least 44 px tall, and a toast's Undo, link and close are 44 px targets; the
  radio of a choice card is drawn as a dot of its own
- The copy button (`copy_button/1`) keeps its size: while the host's `CopyToClipboard` hook marks
  it `data-copied`, a check icon of the same size takes the copy icon's place and a polite live
  region says "Copied". Before, the hook's "Copied!" text replaced the 12 px icon, so an icon-only
  button grew and its table cell moved. It needs the host hook that sets `data-copied` instead of
  writing into the button

### Dependencies:
- ash 3.37.7 => 3.38.1
- lazy_html 0.1.14 => 0.1.15
- igniter 0.8.5 => 0.8.6

# Changelog for MishkaGervaz 0.0.12

### Features:
- `field :kind, :choice_cards` and `field :billing, :segmented` hold one of a few values, drawn as a
  radio per option: a card each, or a segment each of one bar. An option may be a keyword list or
  map with `:description`, a second line under its label, `:icon`, and `disabled: true` for an
  option that is seen but cannot be picked. The UI adapter gains `choice_cards/1` and
  `segmented_control/1`
- `ui do prefix "USD" end` and `ui do suffix "%" end` put a unit at the start or end of a `:text`,
  `:password` or `:number` input, joined to it and named by `aria-describedby`; it is not saved
- `ui do note "…" end` on a `:toggle` or `:checkbox` field draws the text beside the control, inside
  its label; `description` stays the help text under any field
- A `:multi_select` option may carry a `:description`, drawn under its label; the field still saves
  the ticked values as a list, an empty list when none is ticked
- A `:tabs` form draws its steps as a tablist over their panels. With `navigation :free` any tab
  opens and Save stands on every tab: a save runs `before_save` and the action, and one that fails
  on another tab's field moves there, marks the tab and flashes its name. With `:sequential` only
  visited tabs open and the submit row is a wizard's
- `submit do discard label: "Discard" end` draws a button beside Save while the form holds changes,
  putting the form back to its starting values (`MishkaGervaz.Form.Web.Live.discard/1`); a tabs form
  stays on its tab
- A form mounted with `notify_dirty={true}` sends its page `{:form_dirty, id, dirty?}` when it comes
  to hold changes and when it holds none; its wrapper carries `data-dirty`. A submit button takes
  `confirm`, asked through `data-confirm`, on `cancel` and `discard` only while the form holds changes
- A `:number` or `:range` field takes a `Decimal` or a float `min` and `max`, compared as `Decimal`s
  and drawn on the input as plain digits
- `row do path fn record -> … end end` makes a whole table row open a path: a link over the row,
  reached with Tab, the checkbox, caret and actions above it
- A `:table_footer` slot on the table, drawn under the rows, receives `%{shown: n, total: n}` and
  carries the page's own text and buttons (`Shared.table_counts/1`)
- A row that arrives by a stream insert after the table loaded, over realtime or from a row
  action, fades from a highlight in a few seconds through CSS `@starting-style`;
  `template_options highlight_arrivals: false` turns it off
- `template_options switcher: false` keeps a table's `switchable_templates` and draws no switcher
  (`Shared.show_switcher?/1`)
- The UI adapter gains `drawer/1`, a right-side panel that is a bottom sheet below 640px, and
  `sheet/1`, a bottom sheet, for a form or a page. They open and close with `Phoenix.LiveView.JS`
  (`show_drawer/2`, `hide_drawer/2`, `show_sheet/2`, `hide_sheet/2`) and ask `confirm_close` before
  they close. Their head takes an `icon` in a tile coloured by `tone`, a `sub` line and `chips`
  under the title, and an `:actions` slot of buttons in the foot or, with `actions_at: :head`, in
  the head
- `field :iban, :text do live_errors true end` shows that field's own errors as it is typed, once it
  holds a value, in a form for a new record, which otherwise shows errors only after its first save
- The UI adapter gains `window/1`, a window in the middle of the screen that is a bottom sheet below
  640px, for a form or a short page. It takes the drawer's assigns and opens and closes through
  `show_window/2` and `hide_window/2`; without a title it draws no head and its close button stands
  in the corner. Every panel (drawer, sheet, window) keeps the focus inside it, its close button is
  `<id>-close` and 44px tall on a phone, and `request_close` runs in place of the close, for a page
  that decides on the server whether a panel may close
- A row action `type: :drawer` opens the row in the table's drawer: a record view
  (`open: fn record -> ~H"…" end`) or the resource's form editing it (`open: :form`), its head
  built from the row (`drawer: [title:, sub:, icon:, tone:, chips:, actions:, kind: :sheet]`).
  `MishkaGervaz.Table.Web.Live.close_drawer/2` closes it after a save and puts the saved row back
  in its place; a custom template draws it with `Shared.render_overlays/1`
- A `confirm` given as a keyword list (`title`, `body`, `tone: :danger | :warn | :info`, `answer`,
  `answer_label`, `confirm_label`, `cancel_label`) asks in the UI adapter's new `question/1` window
  instead of the browser's dialog, on a row action, a bulk action (`{count}` in its strings) and a
  form's `create` or `update` button. The server draws it: the action runs, or the form saves what
  was submitted, once it is answered, and with `answer` only once that word is typed
  (`MishkaGervaz.Question`, `Question.bind/4` for a custom action type)
- Toasts: the UI adapter gains `toast/1`, a short note in a tone (`:ok`, `:info`, `:warn`,
  `:error`) with an optional Undo and link, and `MishkaGervaz.Toast` keeps a page's toasts:
  `attach/1` in `mount/3`, `push/4` (`undo:`, `navigate:` or `href:`, `ms:`), `send_toast/3` from a
  component and `toasts/1` to draw them. Each leaves by itself through a timer message in the page's
  own process, no JavaScript, and an Undo sends the page `{:toast_undo, undo}`
- A column `ui do type :site end` names the site of each row of a multi-tenant table, and is drawn
  only while the table reads across tenants, as a master's read of every site does
  (`Shared.across_tenants?/1`, `DataLoader.read_tenant/1`)
- `pagination do ui do load_more_at :footer end end` draws a `:load_more` table's Load more at the
  end of its footer row, beside the `table_footer` slot, instead of in the pager. The slot's counts
  gain `more?` and `loading?`, `Shared.render_load_more/1` draws the button in a custom template and
  `MishkaGervaz.Table.Web.Live.load_more/2` is the JS of a page's own button; each press streams the
  next page, read by keyset when the read action allows it
- The UI adapter gains `skeleton/1`, placeholder rows or a block that hold the room of what loads.
  The default table template draws its frame with placeholder rows before its first read, and in
  place of its empty state while a read with no rows shown runs, as after a filter that found
  nothing, so the table keeps its height; `template_options skeleton_rows: n` sets how many
  (`Shared.skeleton_rows/2`, `Shared.reading_with_no_rows?/1`)
- A `:standard` form mounted with a `:body` slot lets the page place its groups in its own cards or
  steps: `<:body :let={form}>` with `<MishkaGervaz.Form.Web.Live.group form={form} name={:keys} />`
  wherever a group goes, the page's own markup between them. It stays one form, one changeset and
  one save; a field's error shows in its group's card, and the unsaved changes and Discard work as
  before. The slot is drawn while the form loads, each group showing that it loads
- A `:text`, `:textarea`, `:email`, `:password`, `:url` or `:tel` field draws its attribute's
  `max_length` constraint as the input's `maxlength`; `field ... do max_length 80 end` sets its own
- A submit, cancel or discard label, and a field's `description`, may be a function of the form state,
  so one form names its button for the action it was opened for and its help text for what the
  mount's defaults hold
- `submit: :external` on a form's mount hides its submit row for a create and for an edit, for a page
  whose own buttons carry `form=<form id>`; `submit: false` still hides a create's only
- A page puts a value it worked out into a mounted form without starting it over:
  `MishkaGervaz.Form.Web.Live.put_values("plan-form", %{proration_date: date})`, which is
  `send_update/2` with `put_values:`. The form is validated with it as a typed change is and the save
  sends it, a `:hidden` field's included; what the reader typed stays, and the dirty state and the
  step are untouched. A form still reading its record takes the values once it has read it
- A page draws a table's rows in its order again after a row's sort field changed, such as a file
  moved up or down a list ordered by its position: `MishkaGervaz.Table.Web.Live.reorder("files-table",
  moved)`, which is `send_update/2` with `reorder:`. The table reads as many rows as it shows again
  from its first page, in its order, with one more for each moved row
  (`DataLoader.rows_in_window/2`), and draws them afresh in that order, so the rows stand in the
  DOM where they belong with no CSS `order`. A row moved in from a later page stands in its place, a
  row shown that now stands just past them stays below them, and the calls of a burst are read once

### Bug fixes:
- A form field with `ui do span 2 end` (3, 4) is the whole row below the breakpoint where the grid
  has that many columns (`col-span-full md:col-span-2`), so on a phone it no longer makes a second,
  implicit column that squeezed every other field
- A bidirectional table's Previous, Next and page numbers add a history entry when they write the
  URL, so the browser's Back returns to the page before; a filter, a sort or a search still
  replaces the entry there
- A table's footer counts the rows the view shows (`shown_ids` of the table state): a row that
  arrives or moves into the list over realtime counts, and a row Load more reads again counts once;
  before, it counted to the offset Load more reads from
- The `sort` event sorts only by a column declared `sortable`; any other column name changes
  nothing, where before it sorted by it and could fail the read, as a calculation without
  `expression/2` does
- A table reads from the URL only what each parameter may hold (`UrlSync.decode/3`): a text of at most
  `max_filter_length` characters for the sort, search, page, page size and template, and a filter's
  value as its type takes it. A map such as `?sort[a]=b` and anything else reads as missing, and null
  bytes and bytes that are no UTF-8 are cut, where before the page failed. A `:text` or `:select`
  filter keeps a `,` or `~` of its text, and a list among the preserved params is written back
- A table whose read answers with an error shows its error state and logs one warning; before, the
  load crashed. `PaginationHandler.load_page/5` returns `{:error, error}` then
- A `:hidden` form field is drawn as a bare `<input type="hidden">` carrying its value, with no
  label and no text box; before it was a labelled text box a reader could see and type into
- A form in a drawer, sheet or window keeps its tabs or steps at the top of the panel's body and
  its submit row at the bottom while only its fields scroll, so Save is in reach on a short screen
  and after a failed save; each sticks where it rests, so neither slides when the body scrolls. The
  body is marked `data-role="gervaz-panel-body"`. On a phone the form's
  tabs and its submit row's buttons are 44 px tall

### Dependencies:
- phoenix_live_view 1.2.13 => 1.2.15 (EEF-CVE-2026-126334)
- phoenix 1.8.16 => 1.8.17
- ex_doc 0.40.4 => 0.40.5
- rewrite 1.3.0 => 1.3.1

# Changelog for MishkaGervaz 0.0.11

### Features:
- Named table views: `view :name do ... end` inside `table` has its own columns, sort and base filter, and is mounted with `view={:name}`

### Bug fixes:
- A link action named `:edit` or `:show` with no `path` builds its address from the table's route; a `path` still wins
- A `before_save` halt reason shows on the form above the submit row
- A `:number` field draws and saves a `Decimal`
- A `:multi_select` field submits the ticked options as a list
- A text field the author empties saves empty instead of its default
- A URL the table follows drops a search or filter it no longer carries, in the table state and in `UrlSync.apply_url_state/2`
- A search in the URL is read back into the table's own search filter, `:q` or `:search`

# Changelog for MishkaGervaz 0.0.10

### Features:
- A `:date` or `:datetime` field takes `min` and `max`: a `Date`, `DateTime`, `NaiveDateTime`, or
  a function read each time it is drawn or checked, so `min fn -> DateTime.utc_now() end` is always
  now. The calendar greys out the days outside them, a pick outside them moves to the nearest one
  allowed, the browser's own input carries `min` and `max`, and validate and save refuse a value
  outside them with the field's error
- `min` and `max` also take `fn state -> value end`, given the form state as `visible` is (`mode`,
  `current_user`, `master_user?`, `form`, `field_values`), and read the same for the picker and the
  save; `nil` is no bound. `fn %{mode: :create} -> DateTime.utc_now(); _state -> nil end` bounds a
  new record and leaves an edited one free. Number and range fields take the same functions
- A `:datetime` field's `ui` `step` is the minutes between the times its picker offers
- `ui` `first_day_of_week` is the day a `:date` or `:datetime` calendar's weeks start on (Monday
  when not set)

### Bug fixes:
- A date picker keeps its pick when a form change posted before the pick was drawn arrives after
  it; that change carried the old, empty value and emptied the field
- A `:range` field's slider runs from the field's `min` to its `max` (0 to 100 when not set) in its
  `ui` `step`; it read `min` and `max` from `ui`, which has neither, so it always ran 0 to 100. A
  `:number` input carries the same `min`, `max` and `step`, and both refuse a value outside them
  with "is too small" or "is too large"
- A relation select's open list, as wide as its input, wraps a long name at its spaces, breaking a
  word only when one alone is wider, instead of scrolling sideways and cutting it
- A search select or multi-select opens on a click in its input, or Tab into it, through the
  `.SearchSelect` hook; its `phx-focus` waited out the input's debounce, so a click from one open
  list to another select closed the first and left the second shut
- Escape closes an open relation select's list and leaves it closed: the `.SearchSelect` hook
  keeps the keyup of a key that types nothing (Escape, Enter, Tab, an arrow) from the input's
  search, and a table's relation filter searches nothing for one, so the Escape's keyup no longer
  searched and opened the list again
- An Escape pressed right after a relation select was opened or typed in closes its list: the
  hook sends the search still waiting out the debounce before the close, and closes a list whose
  opening is still on its way, so neither reopened it
- Escape in an open combobox or form calendar closes just its list, leaving a modal around the
  form open, and Tab out of one closes it, as it does a relation select's list now: they carry
  the `.SearchSelect` hook, which finds an open list by its `data-role="gervaz-relation-list"`
- A relation select's open list closes on any click outside it again: every search, multi and
  load-more select carries `phx-click-away`, open or shut, whose handler does nothing for a shut
  list. The load-more select carries the `.SearchSelect` hook too, for Escape
- A table's relation filter is drawn whole each time it changes, so an open select's
  `aria-expanded` and debounce are the open ones; it was built with `__changed__: %{}`
- A table's date range filter with only From or only To set filters from or up to that day,
  from the filter bar and from the URL; it needed both and did nothing with one
- A date range filter's From input stops at the To day and the To input starts at the From day,
  and a From after the To is taken the other way round instead of filtering out every row
- A date range filter's inputs are drawn again each time the filter changes on a live page, so a
  typed From sets the To input's `min` (and a To the From's `max`) and a reversed range shows
  swapped at once; they were drawn with `__changed__: %{}`, which a live diff read as unchanged, so
  only a reload showed them. Each input's id names the other side's day, so the input a swap
  changed is drawn anew and shows the swapped day even while it has focus

### Dependencies:
- dialyxir 1.4.8 => 1.4.9

# Changelog for MishkaGervaz 0.0.9

### Bug fixes:
- With select all, the bulk bar names the rows a bulk action reaches ("All 99 selected", or
  "96 selected" once rows are unchecked) when the table knows its total, and keeps "All selected"
  when it does not
- The search select (a relation picker in a form or a table filter) works from the keyboard:
  ArrowDown and ArrowUp move a highlight through the list, Enter picks the highlighted option (or
  the first not already picked) instead of submitting the form, and the input names the highlight in
  `aria-activedescendant`. It runs in a colocated hook, so the host adds gervaz's hooks from
  `phoenix-colocated/mishka_gervaz` to its `LiveSocket` (see the README)
- Escape in an open search select closes only its list, so a modal holding the form stays open;
  the next Escape closes the modal

# Changelog for MishkaGervaz 0.0.8

### Bug fixes:
- The table state's `records_result` and the accordion row results are specced as
  `%Phoenix.LiveView.AsyncResult{}`, since Phoenix LiveView defines no `AsyncResult.t/0` type and
  dialyzer reported it as unknown
- The data loader specs its rows as `Ash.Resource.Record.t()`, since `Ash.Resource.record/0` is not
  defined on OTP 29

### Dependencies:
- ash 3.37.2 => 3.37.4, spark 2.7.9 => 2.7.10, websock_adapter 0.7.0 => 0.7.2

# Changelog for MishkaGervaz 0.0.7

### Bug fixes:
- Picking a related record runs the form's `on_validate` hook like a typed change, so dependent
  fields refresh, and builds its errors with the form's validation handler

# Changelog for MishkaGervaz 0.0.6

### Features:
- A submit button's `loading_label` is what it reads while its save runs
- A `:select` field takes `fn state -> options end`, drawn with the form state

### Bug fixes:
- A group declared collapsed starts closed, and opens when a field inside it has an error
- The wizard's Next and Back move the form's own steps, one step at a time
- A key map stacks its keys on a phone, and the submit row and the steps wrap
- A search picker drops text that was typed and not picked once its list closes
- A search picker narrows its list from the form's change, whether the text is typed, pasted or
  filled in
- A field that holds one value draws empty when its params carry a map or a list
- Gettext template references carry line numbers

# Changelog for MishkaGervaz 0.0.5

### Features:
- Load more reads after the last row shown when the read action has `keyset?: true`. The table keeps
  the keyset of that row (`state.after_keyset`), so a row removed or added elsewhere in the list
  moves no row past it and every click adds a full page. A table without keyset keeps the offset
  (`state.next_offset`), which skips no row after removals; so does a keyset Ash refuses
- A table opened at page N, by `?<prefix>_page=4` after a reload or a shared link, shows a
  "Load earlier" button above its rows. Each click reads the page before the first row shown and
  puts it above, until page 1. Load more still continues after the last row. A template that draws
  its own Load more pager uses `Shared.render_load_earlier/1`, or `phx-click="load_earlier"` while
  `state.first_page > 1`
- Every pager is one row, `Shared.render_pagination_row/1`: the page size selector on the left, Load
  More or the pages in the centre, and on the right "Showing a–b of N" for a Load more or infinite
  table (`Shared.range_label/1`) or the page info on a numbered one. Below 640px the parts stack,
  centred, so a numbered pager no longer runs off a phone
- The accordion row action respects `visible`. The caret and the expanded details show only on rows
  whose accordion is visible and not `restricted`, and the caret column goes when no row can expand

### Bug fixes:
- A page past the last, such as `?<prefix>_page=999`, says "No rows on this page" with a "Go to
  page 1" button that reads page 1 and clears the URL, where a numbered table showed "Page 999 of
  2" over an empty body and a Load more table showed nothing to click
  (`Renderer.past_last_page?/1`; the Tailwind `empty_state` takes `action_click`)
- The bulk bar counts only the picked rows the table still finds. Pick a row, search it away, pick
  another: it reads "1 selected, 1 hidden by the filters", and a confirm's `{count}` is 1. A hidden
  pick stays picked and counts again once the search shows it. A picked row that realtime moves out
  of the view counts as hidden
- The row-actions menu of the Tailwind adapter is a native popover drawn in the top layer, so the
  table's scrolling frame or a card never clips it. It sits under its trigger, or above it near the
  bottom of the screen, and Tab reaches its items. Escape, a click elsewhere or on an item closes
  it. A heading such as "Danger Zone" shows only above a visible item
- Load more on a table without `keep_loaded_records` skips no row after rows another view removed.
  A row deleted, destroyed or restored in the view itself, or taken out by an `override_row_action`
  that answers `{:ok, :stream_delete, row}`, leaves the offset at once (`Events.drop_shown_row/3`)
  and is not counted a second time when its own realtime removal arrives

### Refactors:
- A load no longer holds the page's rows in the state: `records_result` is `%{page:, empty?:}` or the
  failure, and the rows reach the page through the stream. Code that read
  `records_result.result.data.results` needs another source
- Fewer queries. A realtime row costs one read through the table's own read
  (`DataLoader.rows_in_view/2`) in place of an `exists` and a `get`. A burst of notifications, such
  as a bulk action's, waits for one `realtime_flush` message and is read in one `id in ^ids` read,
  and none while the table reloads afresh. Load more on a `keep_loaded_records` table reads one
  page, and a bulk destroy, archive or restore reads none. A built-in `hooks` rule after a row
  action answers from the total without reloading the page
- `Shared.bulk_selection_count/1` subtracts the rows hidden by the filters.
  `DataLoader.PaginationHandler.build_page_opts/5` takes `from_start?` as its fifth argument;
  a load that starts the list afresh with rows picked adds one read of the picked
  ids

# Changelog for MishkaGervaz 0.0.4

### Features:
- `actions_layout` takes a `width`, a grid track such as `"minmax(96px,max-content)"`, which the
  table template uses as the Actions column's track in place of `max-content`. On a table whose rows
  show different buttons by their state, the columns no longer move when a row's buttons change.
  Without a `width` nothing changes
- A `:key_map` or `:key_list` field takes `options fn state -> keys end`, read with the form state
  when the field is drawn and when its params are parsed, so one create form opened with
  `send_update(..., defaults: %{source: "wordpress"}, reset: true)` draws and saves that source's
  keys. A key with `type: :password` is drawn through the adapter's `password_input` with
  autocomplete off and its value is never written back into the page, and a key with
  `required: true` shows the required mark

### Bug fixes:
- A bulk action's button shows the label, icon and class its `ui` block declares, where every bulk
  action showed the humanized action name, no icon and the adapter's class. A `type :update` bulk
  action runs the Ash action its `action` option names: `action {:master_x, :x}` runs `:master_x`
  for a master and `:x` for anyone else, and a plain atom runs itself, where an Ash error took the
  LiveView down
- A bulk action runs on the table's own read, with its filters, search, `path_params` and `on_load`
  hook, so picking every row reaches only the rows the table shows. `:all`, `{:all_except, ids}` and
  a list of picked ids all stay inside that read, where picking every row on a filtered table or on
  a master's table scoped to one site ran the action on every row of the resource
- A table with `keep_loaded_records true` stays whole. A bulk action, an unarchive that skipped some
  rows and a function handler that returns `:reload` reload every page the table had loaded, not
  just the first. A realtime notification changes `loaded_records` as it changes the stream: a row
  already kept is replaced in its place, a new one goes first, and one destroyed or moved out of
  the view is dropped, so a template drawn from them never shows a stale or deleted row
- A page holds every row it asks for. `load_page/5` reads the rest of a page that came back short
  while the read has more rows, so a page larger than the read action's `max_page_size` is full and
  Load more keeps growing the list past it, where the list stopped growing and the button stayed
- A table opens in the template its URL names. With `:template` in `url_sync` params, a reload, a
  shared link, a patch and the Back button apply one of the table's `switchable_templates`, by
  `name/0` or module, and switching writes the template's `name/0` to the URL. A name the table
  does not offer leaves its template
- A URL sort keeps only the fields the table sorts by, a sortable column's `sort_field` or name and
  the fields of the table's default sort. A sort that keeps none opens the table's own sort, where
  `?bloggers_sort=name:desc` on a resource with no `name` field left the table empty
- A URL page and page size are read as positive whole numbers, and anything else (`0`, `-3`, `two`,
  `1.5`, a list) counts as missing. A page whose offset the database cannot read opens page 1, as a
  URL without a page does, and any page that fits still opens. A `go_to_page` or `change_page_size`
  event with a value that is not a positive whole number no longer crashes the table, and
  `go_to_page` on a table that keeps no count opens page 1 for a page past the offset limit
- A search filter is written to the URL once, as `<prefix>_search`, when `:search` is a URL param,
  and no longer again as a filter
- A failed first load keeps the card with its filters, rail, switcher and the rows' place, and shows
  the table's error state with a Retry that loads the first page again with the same filters and
  sort. The table and media gallery templates call `render_error/1`, which draws the `error_state`
  message through the resource's UI adapter. A load that fails after one has succeeded keeps its
  rows
- A form's `restricted fn state -> boolean end` on a field answers whether it is restricted:
  `true` hides the field and leaves it out of what the form saves, `false` draws and saves it
- A field type's `validate/2` refuses a save as it refuses a value while typing, and a save it
  refuses writes nothing
- A field whose type is a module of its own is drawn by that module's `render/2`
- A create form starts with each field's `default` in its params, so the input shows it and a save
  keeps it, unless the mount's `defaults` give that field a value. The field options `apply`,
  `format`, `render`, `options_source` and `array_fields`, and an `auto_fields` override's `format`,
  which nothing read, leave the DSL
- The `after_save` and `on_error` server hooks run on a save: `after_save` with the saved record,
  and `on_error` with the form a failed save left, the state it returns being the one the form
  shows. `before_save` saves the params it returns as a bare map, as it does `{:cont, params}`. The
  hooks DSL offers only hooks a form runs, so `transform_params` and `transform_errors`, which
  nothing ran, leave it
- A notice at `:before_fields` is drawn before the fields no group holds, and a step offers no
  `visible` option, since no navigation or step bar reads it
- A form with a closed mode needs none of that mode's source actions. With `access :update, false`
  a create-only form with just `create` set compiles without the "Missing required form source
  action(s)" warning, because the required actions are those of the open modes

### Docs:
- The table source usage rules say that the active and archived views each keep their own filters,
  sort and selection, that a URL-synced table writes the URL without the active view's filters and
  sort after the first switch to the archive, and that which view is open is not URL state

# Changelog for MishkaGervaz 0.0.3

### Bug fixes:
- A search select is a combobox over a listbox. Its text input names the listbox it controls, each
  choice is an option with `aria-selected`, a group of options is a group named by its heading, and
  the list is named by the field's label. The options stay buttons, so Tab reaches them and Enter or
  Space picks one, and Escape closes the open list. Screen readers now hear a list of options, which
  one is picked and what the input is for, where the picked one was told apart by its tint alone
- The first click on an option of a search select picks it. The search and multi select kept their
  `phx-debounce` while their list was open, so pressing an option after typing blurred the input,
  LiveView sent the waiting keyup, and the answer redrew the list between the press and the release.
  They now keep the debounce only while the list is shut. With the list open each keyup searches at
  once, and the list on screen is the one the click acts on
- Dependencies and security: `phoenix_html` 4.4.0 replaces 4.3.0, which carried advisory
  EEF-CVE-2026-117645. `ash` 3.37.2 replaces 3.37.0 and fixes EEF-CVE-2026-96581 (an upsert on the
  primary key ignored attribute multitenancy) and EEF-CVE-2026-114214 (a through relationship
  loaded with limit 1 returned unrelated records). `ash_phoenix` 2.3.26, `crux` 0.1.5, `igniter`
  0.8.5, `spark` 2.7.9, `splode` 0.3.3 and `websock_adapter` 0.7.0 follow, so every dependency is
  at its latest release

### Refactors:
- A GitHub Actions workflow runs `mix hex.audit` on pull requests, master and every day and sends
  its report to code scanning, the test workflow runs `mix deps.audit` (`mix_audit` is a dev and
  test dependency), and Dependabot checks the Hex dependencies and the Actions every week. Hex
  dependency graph submission feeds GitHub's dependency graph
- The workflows and `.tool-versions` run on Erlang 29.1.2 and Elixir 1.20.5. The temporary OTP 29.0.5
  pin is removed, because the download libraries now pass `max_header_size` to `:httpc`
- The comments on the search select and the icon input say what each part does

# Changelog for MishkaGervaz 0.0.2

### Bug fixes:
- The Hex package ships `priv`, so `MishkaGervaz.Gettext` has its templates and translations

# Changelog for MishkaGervaz 0.0.1

Initial release.
