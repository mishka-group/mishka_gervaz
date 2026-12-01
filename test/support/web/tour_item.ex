defmodule MishkaGervaz.Test.Web.TourItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.TourPageLive`'s form: a tour, a `:tabs` form with
  `navigation :free`, `free_next true` and three tabs, Basics (`:title`), Route (`:stops`) and
  Notes (`:note`).
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    form do
      identity do
        name :tour_items
        route "/tours"
      end

      source do
        actions do
          create {:create, :create}
          update {:update, :update}
          read {:read, :read}
        end
      end

      fields do
        field :title, :text, required: true
        field :stops, :text
        field :note, :textarea
      end

      submit do
        cancel label: "Cancel"
      end

      groups do
        group :basics do
          fields [:title]
        end

        group :route do
          fields [:stops]
        end

        group :notes do
          fields [:note]
        end
      end

      layout do
        mode :tabs
        navigation :free
        free_next(true)

        step :basics do
          groups [:basics]
        end

        step :route do
          groups [:route]
        end

        step :notes do
          groups [:notes]
        end
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
    attribute :stops, :string, public?: true
    attribute :note, :string, public?: true
  end
end
