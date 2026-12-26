# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Web.TripItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.TripPageLive`'s form: a trip with a picker of every kind beside
  a typed `:title`, for what a pick is worth when a change of another field was posted before the pick
  was drawn.

    * `:project` — a `:select` with a search box; `:guide_id` — a relation with one; `:tag_ids` — a
      relation of several;
    * `:language` — a combobox, which takes a typed text too; `:tag_id`, a relation, and
      `:room`, a searched select, wait for it (`depends_on`);
    * `:day` — a calendar;
    * `:setup`, a key map, and `:legs`, a key list, each with a searched `:account` beside a typed
      `:note`.

  Its `on_validate` hook sends the page `{:trip_heard, params}`.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  alias MishkaGervaz.Test.Web.CrateTag

  mishka_gervaz do
    form do
      identity do
        name :trip_items
        route "/trips"
      end

      source do
        actions do
          create {:create, :create}
          update {:update, :update}
          read {:read, :read}
        end
      end

      fields do
        field :title, :text

        field :project, :select do
          mode :search
          options [{"Shop", "shop"}, {"Blog", "blog"}]
          default "shop"
        end

        field :guide_id, :relation do
          resource CrateTag
          display_field :name
          mode :search
        end

        field :tag_ids, :relation do
          resource CrateTag
          display_field :name
          mode :search_multi
        end

        field :language, :combobox do
          options [{"English", "en"}, {"Arabic", "ar"}]
        end

        field :tag_id, :relation do
          resource CrateTag
          display_field :name
          mode :search
          depends_on :language
        end

        field :room, :select do
          mode :search
          options [{"Attic", "attic"}, {"Cellar", "cellar"}]
          depends_on :language
        end

        field :day, :date

        field :setup, :key_map do
          options [
            [name: :account, type: :select, mode: :search, options: ["main", "spare"]],
            [name: :note, type: :text]
          ]
        end

        field :legs, :key_list do
          options [
            [name: :account, type: :select, mode: :search, options: ["main", "spare"]],
            [name: :note, type: :text]
          ]
        end
      end

      hooks do
        on_validate &MishkaGervaz.Test.Web.TripItem.heard/2
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, public?: true
    attribute :project, :string, public?: true
    attribute :guide_id, :uuid, public?: true
    attribute :tag_ids, {:array, :uuid}, default: [], public?: true
    attribute :language, :string, public?: true
    attribute :tag_id, :uuid, public?: true
    attribute :room, :string, public?: true
    attribute :day, :date, public?: true
    attribute :setup, :map, default: %{}, public?: true
    attribute :legs, {:array, :map}, default: [], public?: true
  end

  @doc "The form's `on_validate` hook: the page hears what the form posted."
  def heard(params, _state) do
    send(self(), {:trip_heard, params})
    params
  end
end
