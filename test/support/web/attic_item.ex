# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Web.AtticItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.AtticPageLive`'s table: a numbered list of three rows a
  page, sorted by title, whose archive only a master may open (`restricted true`). Its URL carries
  the filters, the sort, the page and the open view, with the prefix `attic`.

    * `:status` - a `:tabs` filter with no All option, counted by the default aggregate;
    * `:search` - a `:text` filter on the title.

  Its rows can be picked, and its `on_select` hook sends the page `{:attic_picks, count}`.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [AshArchival.Resource, MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  archive do
    exclude_read_actions([:master_archived, :archived, :master_get_archived, :get_archived])
  end

  mishka_gervaz do
    table do
      identity do
        name :attic_items
        route "/attic"
        stream_name :attic_items
      end

      source do
        master_check fn user -> is_nil(user.site_id) end

        archive do
          enabled true
          restricted true
        end
      end

      columns do
        default_sort title: :asc

        column :title do
          sortable true
        end
      end

      filters do
        filter :search, :text do
          fields [:title]
          min_chars 1
        end

        filter :status, :tabs do
          options [{"Open", "open"}, {"Done", "done"}]
          include_all false
        end
      end

      row do
        selectable true
      end

      bulk_actions do
        action :wipe, type: :destroy
      end

      pagination do
        type :numbered
        page_size 3
      end

      realtime do
        enabled false
      end

      url_sync do
        enabled true
        mode :bidirectional
        params [:filters, :sort, :page, :search, :archive_status]
        prefix "attic"
        preserve_params :all
      end

      hooks do
        on_select fn ids, socket ->
          send(self(), {:attic_picks, MapSet.size(ids)})
          socket
        end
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

    for name <- [:master_archived, :archived] do
      read name do
        pagination offset?: true, required?: false, countable: true
        filter expr(not is_nil(archived_at))
      end
    end

    for name <- [:master_get_archived, :get_archived] do
      read name do
        filter expr(not is_nil(archived_at))
      end
    end

    read :master_get
    destroy :master_destroy

    for name <- [:master_unarchive, :unarchive] do
      update name do
        accept []
        change set_attribute(:archived_at, nil)
      end
    end

    destroy :master_permanent_destroy
    destroy :permanent_destroy
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true

    attribute :status, :atom,
      constraints: [one_of: [:open, :done]],
      default: :open,
      public?: true
  end
end
