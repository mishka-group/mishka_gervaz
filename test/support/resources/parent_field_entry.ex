# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Resources.ParentFieldEntry do
  @moduledoc """
  A form of parents of each kind that posts its value with the form, and under each one a picker of regions that
  waits for it (`depends_on`) and is named after it: `:kind_region` waits for `:kind`.

  `:kind` is drawn as cards, `:billing` as segments, `:plan` as a select with an empty choice, `:tier` as a
  required select, which shows its first option as picked, `:channels` as boxes to tick, `:listed` as a switch,
  `:code` as a text and `:price` as a number. The attribute of `:billing` has a default.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  alias MishkaGervaz.Test.Resources.PickerRegion

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :parent_field_entry
        route "/admin/parent-field-entries"
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      fields do
        field :title, :text

        field :kind, :choice_cards do
          options [{"North", :north}, {"South", :south}]
        end

        field :kind_region, :relation do
          resource PickerRegion
          display_field :name
          mode :search
          depends_on :kind

          load fn query, state ->
            name = state.field_values |> Map.get(:kind) |> to_string() |> String.capitalize()
            Ash.Query.filter_input(query, %{name: name})
          end
        end

        field :billing, :segmented do
          options [{"Monthly", :monthly}, {"Yearly", :yearly}]
        end

        field :billing_region, :relation do
          resource PickerRegion
          mode :search
          display_field :name
          depends_on :billing
        end

        field :plan, :select do
          options [{"Small", :small}, {"Large", :large}]
        end

        field :plan_region, :relation do
          resource PickerRegion
          display_field :name
          mode :search
          depends_on :plan
        end

        field :tier, :select do
          required true
          options [{"Basic", :basic}, {"Pro", :pro}]
        end

        field :tier_region, :relation do
          resource PickerRegion
          display_field :name
          mode :search
          depends_on :tier
        end

        field :channels, :multi_select do
          options [{"Store", :store}, {"Feed", :feed}]
        end

        field :channels_region, :relation do
          resource PickerRegion
          display_field :name
          mode :search
          depends_on :channels
        end

        field :listed, :toggle

        field :listed_region, :relation do
          resource PickerRegion
          display_field :name
          mode :search
          depends_on :listed
        end

        field :code, :text

        field :code_region, :relation do
          resource PickerRegion
          display_field :name
          mode :search
          depends_on :code
        end

        field :price, :number

        field :price_region, :relation do
          resource PickerRegion
          display_field :name
          mode :search
          depends_on :price
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, public?: true
    attribute :kind, :atom, public?: true, constraints: [one_of: [:north, :south]]
    attribute :kind_region, :uuid, public?: true

    attribute :billing, :atom,
      public?: true,
      default: :monthly,
      constraints: [one_of: [:monthly, :yearly]]

    attribute :billing_region, :uuid, public?: true
    attribute :plan, :atom, public?: true, constraints: [one_of: [:small, :large]]
    attribute :plan_region, :uuid, public?: true
    attribute :tier, :atom, public?: true, constraints: [one_of: [:basic, :pro]]
    attribute :tier_region, :uuid, public?: true

    attribute :channels, {:array, :atom},
      public?: true,
      default: [],
      constraints: [items: [one_of: [:store, :feed]]]

    attribute :channels_region, :uuid, public?: true
    attribute :listed, :boolean, public?: true
    attribute :listed_region, :uuid, public?: true
    attribute :code, :string, public?: true
    attribute :code_region, :uuid, public?: true
    attribute :price, :decimal, public?: true
    attribute :price_region, :uuid, public?: true
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]
  end
end
