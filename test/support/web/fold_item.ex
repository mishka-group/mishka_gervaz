# SPDX-FileCopyrightText: 2027 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Web.FoldItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.FoldPageLive`: a table whose rows unfold (`:accordion`), and
  the form of one text field, `:title`, that an unfolded row holds.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :fold_items
        route "/folds"
        stream_name :fold_items
      end

      columns do
        column :title
      end

      row_actions do
        action :details, type: :accordion
      end

      realtime do
        enabled false
      end
    end

    form do
      identity do
        name :fold_items
        route "/folds"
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
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]

    for name <- [:master_read, :tenant_read] do
      read name do
        pagination offset?: true, required?: false, countable: true
      end
    end

    read :master_get
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
  end
end
