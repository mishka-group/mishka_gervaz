defmodule MishkaGervaz.Test.Web.Router do
  @moduledoc """
  The pages the LiveView tests open.

    * `/items` — `MishkaGervaz.Test.Web.TablePageLive` with a table that writes its state into the
      URL.
    * `/items/fixed` — the same page with `url_sync={false}`: the table reads the URL and never
      writes it.
    * `/feed` — the same page with a table of `MishkaGervaz.Test.Web.FeedItem`, which keeps no
      count, writing its page into the URL.
    * `/kept` — the same page with a table of `MishkaGervaz.Test.Web.KeptItem`, which keeps the rows
      it has loaded, writing its template and page into the URL.
    * `/offset` — the same page with a table of `MishkaGervaz.Test.Web.OffsetItem`, whose read has no
      keyset pagination, so Load more reads from an offset.
    * `/mixed` — the same page with a table of `MishkaGervaz.Test.Web.MixedItem`, with a filter of
      every type and everything a URL may carry synced to it.
    * `/shelf` — the same page with a table of `MishkaGervaz.Test.Web.ShelfItem`, whose rows open
      a path.
    * `/desk` — the same page with a table of `MishkaGervaz.Test.Web.DeskItem`, whose rows open in
      the table's drawer.
    * `/ledger` — the same page with a multi-tenant table of `MishkaGervaz.Test.Web.LedgerItem`,
      read by a master, or with `?site=<id>` by that site's admin.
    * `/tally` — the same page with a table of `MishkaGervaz.Test.Web.TallyItem`, which follows
      `MishkaGervaz.Test.Web.TallyMark` and `MishkaGervaz.Test.Web.TallyBadge` over realtime.
    * `/queue` — the same page with a table of `MishkaGervaz.Test.Web.QueueItem`, with `:tabs`
      filters that count their options.
    * `/orders` — `MishkaGervaz.Test.Web.ViewsPageLive`, a table and a named view of it on one page.
    * `/wizard` — `MishkaGervaz.Test.Web.FormPageLive`, a page with the wizard form of
      `MishkaGervaz.Test.Web.WizardItem`.
    * `/plans` — `MishkaGervaz.Test.Web.PlanPageLive`, a page with the form of
      `MishkaGervaz.Test.Web.PlanItem`.
    * `/plans/drawer` — the same page with the form in a drawer.
    * `/tours` — `MishkaGervaz.Test.Web.TourPageLive`, a form of free tabs that draw Next.
    * `/tours/window` — the same form in a window, its buttons in a footer bar the page draws.
    * `/hooks` — `MishkaGervaz.Test.Web.HookPageLive`, a form with a top-level `:key_map`.
    * `/steps` — `MishkaGervaz.Test.Web.StepPageLive`, a page with the wizard of
      `MishkaGervaz.Test.Web.StepItem`, whose steps save.
    * `/toasts` — `MishkaGervaz.Test.Web.ToastPageLive`, a page that pushes toasts.
    * `/placed` — `MishkaGervaz.Test.Web.PlacedPageLive`, a page that places the groups of
      `MishkaGervaz.Test.Web.PlacedItem`'s form in its own cards.
    * `/rules` — `MishkaGervaz.Test.Web.RulePageLive`, a page with the form of
      `MishkaGervaz.Test.Web.RuleItem`, whose fields each carry a rule.
    * `/slots` — `MishkaGervaz.Test.Web.SlotPageLive`, a page with the form of
      `MishkaGervaz.Test.Web.SlotItem`, whose fields hold times.
    * `/crates` — `MishkaGervaz.Test.Web.CratePageLive`, a page with the form of
      `MishkaGervaz.Test.Web.CrateItem`, whose upload takes a file of any type.
    * `/crates/drawer` — the same page with the form in a drawer whose close the page decides.
    * `/pins` — `MishkaGervaz.Test.Web.PinPageLive`, a page with a table of
      `MishkaGervaz.Test.Web.PinItem`, which reads its rows in memory in the LiveView's own process.
    * `/trips` — `MishkaGervaz.Test.Web.TripPageLive`, a page with the form of
      `MishkaGervaz.Test.Web.TripItem`, a picker of every kind beside a typed field.
    * `/lines` — `MishkaGervaz.Test.Web.FilterPageLive`, a page that lists
      `MishkaGervaz.Test.Web.LineItem` itself and draws its table's filters with a filter bar.
    * `/lanes` — `MishkaGervaz.Test.Web.LanePageLive`, a page that owns its URL, with a table of
      `MishkaGervaz.Test.Web.LaneItem` whose board loads more of one lane in place.
    * `/attic` — `MishkaGervaz.Test.Web.AtticPageLive`, a page with a table of
      `MishkaGervaz.Test.Web.AtticItem`, which writes its open view into the URL.
    * `/attic/own` — the same page owning its URL, with the tabs drawn as chips.
    * `/folds` — `MishkaGervaz.Test.Web.FoldPageLive`, a page with a table of
      `MishkaGervaz.Test.Web.FoldItem`, whose rows unfold to the row's form.
  """

  use Phoenix.Router

  import Phoenix.LiveView.Router

  pipeline :browser do
    plug :fetch_session
  end

  scope "/" do
    pipe_through :browser

    live "/items", MishkaGervaz.Test.Web.TablePageLive, :writes_url
    live "/items/fixed", MishkaGervaz.Test.Web.TablePageLive, :keeps_url
    live "/items/bare", MishkaGervaz.Test.Web.TablePageLive, :bare
    live "/feed", MishkaGervaz.Test.Web.TablePageLive, :feed
    live "/plain", MishkaGervaz.Test.Web.TablePageLive, :plain
    live "/offset", MishkaGervaz.Test.Web.TablePageLive, :offset
    live "/kept", MishkaGervaz.Test.Web.TablePageLive, :kept
    live "/mixed", MishkaGervaz.Test.Web.TablePageLive, :mixed
    live "/shelf", MishkaGervaz.Test.Web.TablePageLive, :shelf
    live "/desk", MishkaGervaz.Test.Web.TablePageLive, :desk
    live "/ledger", MishkaGervaz.Test.Web.TablePageLive, :ledger
    live "/tally", MishkaGervaz.Test.Web.TablePageLive, :tally
    live "/queue", MishkaGervaz.Test.Web.TablePageLive, :queue
    live "/pick", MishkaGervaz.Test.Web.TablePageLive, :pick
    live "/orders", MishkaGervaz.Test.Web.ViewsPageLive
    live "/wizard", MishkaGervaz.Test.Web.FormPageLive
    live "/plans", MishkaGervaz.Test.Web.PlanPageLive, :page
    live "/plans/drawer", MishkaGervaz.Test.Web.PlanPageLive, :drawer
    live "/tours", MishkaGervaz.Test.Web.TourPageLive, :page
    live "/tours/window", MishkaGervaz.Test.Web.TourPageLive, :window
    live "/hooks", MishkaGervaz.Test.Web.HookPageLive
    live "/steps", MishkaGervaz.Test.Web.StepPageLive
    live "/toasts", MishkaGervaz.Test.Web.ToastPageLive
    live "/placed", MishkaGervaz.Test.Web.PlacedPageLive
    live "/rules", MishkaGervaz.Test.Web.RulePageLive
    live "/slots", MishkaGervaz.Test.Web.SlotPageLive
    live "/crates", MishkaGervaz.Test.Web.CratePageLive, :page
    live "/crates/drawer", MishkaGervaz.Test.Web.CratePageLive, :drawer
    live "/pins", MishkaGervaz.Test.Web.PinPageLive
    live "/trips", MishkaGervaz.Test.Web.TripPageLive
    live "/lines", MishkaGervaz.Test.Web.FilterPageLive
    live "/lanes", MishkaGervaz.Test.Web.LanePageLive
    live "/attic", MishkaGervaz.Test.Web.AtticPageLive, :writes_url
    live "/attic/own", MishkaGervaz.Test.Web.AtticPageLive, :owns_url
    live "/folds", MishkaGervaz.Test.Web.FoldPageLive
  end
end
