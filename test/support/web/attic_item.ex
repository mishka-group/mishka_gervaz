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

  Its rows can be picked, and its `on_select` hook sends the page `{:attic_picks, count}`. An archived
  row can be restored or destroyed for good, from its row or in bulk, and the table opens the archive
  once its last active row is archived.

  Its actions differ in who and what they are for: `:close`, `:call`, `:look`, `:details`, `:reopen`
  of the dropdown `:more` and the bulk `:wipe_all` are a master's (`restricted true`), `:hidden` and
  `:drawn_elsewhere` are never drawn, and `:finish_active` belongs to the active view.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [AshArchival.Resource, MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  archive do
    exclude_read_actions([:master_archived, :archived, :master_get_archived, :get_archived])
    exclude_destroy_actions([:master_permanent_destroy, :permanent_destroy])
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

      row_actions do
        action :delete, type: :destroy
        action :finish, type: :update, action: :finish, visible: true
        action :unarchive, type: :unarchive, visible: :archived
        action :permanent_destroy, type: :permanent_destroy, visible: :archived
        action :close, type: :update, action: :finish, visible: true, restricted: true
        action :call, type: :event, event: "call", visible: true, restricted: true
        action :details, type: :accordion, restricted: true

        action :hidden,
          type: :update,
          action: :finish,
          visible: false,
          confirm: [title: "Finish?"]

        action :finish_active, type: :update, action: :finish, visible: :active

        action :drawn_elsewhere,
          type: :update,
          action: :finish,
          visible: fn _record, _state -> false end

        action :look,
          type: :drawer,
          restricted: true,
          open: fn record -> "Look at #{record.title}" end,
          drawer: [title: "Look"]

        dropdown :more do
          ui do
            label "More"
          end

          action :reopen,
            type: :update,
            action: :finish,
            restricted: true,
            confirm: [title: "Reopen?"]
        end
      end

      bulk_actions do
        action :wipe, type: :destroy
        action :bring_back, type: :unarchive, visible: :archived
        action :shred, type: :permanent_destroy, visible: :archived
        action :wipe_all, type: :destroy, restricted: true, confirm: [title: "Wipe all?"]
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
        switch_to_archive_on_empty_active true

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
        atomic_upgrade_with :archived
      end
    end

    for name <- [:master_permanent_destroy, :permanent_destroy] do
      destroy name do
        atomic_upgrade_with :archived
      end
    end

    update :finish do
      accept []
      change set_attribute(:status, :done)
    end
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
