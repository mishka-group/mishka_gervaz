# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Web.SlotItem.Window do
  @moduledoc "A row of `MishkaGervaz.Test.Web.SlotItem`'s windows, with a time of its own."

  use Ash.Resource, data_layer: :embedded

  attributes do
    attribute :label, :string, public?: true
    attribute :opens_at, :utc_datetime_usec, public?: true
  end
end

defmodule MishkaGervaz.Test.Web.SlotItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.SlotPageLive`'s form, whose fields hold times: `:starts_at`,
  a `:datetime`, `:day`, a `:date`, and `:windows`, a nested list whose rows have a `:datetime` of
  their own. `:kind`, a choice, is no change (`marks_dirty false`). A start before 2026 or after 2027 is refused.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  alias MishkaGervaz.Test.Web.SlotItem.Window

  mishka_gervaz do
    form do
      identity do
        name :slot_items
        route "/slots"
      end

      source do
        actions do
          create {:create, :create}
          update {:update, :update}
          read {:read, :read}
        end
      end

      fields do
        field :name, :text do
          ui do
            label "Name"
          end
        end

        field :kind, :segmented do
          marks_dirty(false)
          options [{"One time", "once"}, {"Every week", "weekly"}]

          ui do
            label "Kind"
          end
        end

        field :starts_at, :datetime do
          min ~D[2026-01-01]
          max ~D[2027-12-31]

          ui do
            label "Starts"
          end
        end

        field :day, :date do
          ui do
            label "Day"
          end
        end

        field :windows, :nested do
          nested_field :label, :text
          nested_field :opens_at, :datetime

          ui do
            label "Windows"
          end
        end
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]
  end

  attributes do
    uuid_primary_key :id
    attribute :name, :string, public?: true
    attribute :kind, :string, default: "once", public?: true
    attribute :starts_at, :utc_datetime_usec, public?: true
    attribute :day, :date, public?: true
    attribute :windows, {:array, Window}, default: [], public?: true
  end

  calculations do
    calculate :ends_at, :utc_datetime_usec, expr(datetime_add(starts_at, 1, :hour)), public?: true
  end
end
