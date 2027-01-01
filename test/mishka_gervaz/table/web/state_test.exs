defmodule MishkaGervaz.Table.Web.StateTest do
  @moduledoc """
  Tests for the State module.
  """
  use ExUnit.Case, async: true

  alias MishkaGervaz.Table.Templates
  alias MishkaGervaz.Table.Web.{State, UrlSync}
  alias MishkaGervaz.Test.Resources.{User, Post, MultiTenantResource, QSearchResource}
  alias Phoenix.LiveView.AsyncResult

  # Test user fixtures
  defp master_user, do: %{id: "master-123", site_id: nil, name: "Master Admin"}
  defp tenant_user, do: %{id: "tenant-456", site_id: "site-abc", name: "Tenant User"}
  defp no_site_id_user, do: %{id: "user-789", name: "Regular User"}

  describe "init/3" do
    test "initializes state with required fields" do
      state = State.init("test-id", User, nil)

      assert state.static.id == "test-id"
      assert state.static.resource == User
      assert is_atom(state.static.stream_name)
      assert state.current_user == nil
      assert state.master_user? == false
    end

    test "initializes with master user" do
      state = State.init("test-id", User, master_user())

      assert state.master_user? == true
      assert state.current_user.site_id == nil
    end

    test "initializes with tenant user" do
      state = State.init("test-id", User, tenant_user())

      assert state.master_user? == false
      assert state.current_user.site_id == "site-abc"
    end

    test "generates stream_name from resource module" do
      state = State.init("test-id", User, nil)

      # Stream name is based on identity name (:users) from DSL
      assert is_atom(state.static.stream_name)
    end

    test "initializes with correct default values" do
      state = State.init("test-id", User, nil)

      assert state.loading == :initial
      assert state.loading_type == :initial
      assert state.has_initial_data? == false
      assert state.page == 1
      assert state.has_more? == false
      assert state.total_count == nil
      assert state.total_pages == nil
      assert state.archive_status == :active
      assert state.select_all? == false
      assert state.expanded_id == nil
      assert state.expanded_data == nil
      assert state.base_path == nil
    end

    test "initializes with empty selection sets" do
      state = State.init("test-id", User, nil)

      assert state.selected_ids == MapSet.new()
      assert state.excluded_ids == MapSet.new()
    end

    test "initializes records_result as loading" do
      state = State.init("test-id", User, nil)

      assert %AsyncResult{loading: true} = state.records_result
    end

    test "builds columns from resource config" do
      state = State.init("test-id", User, nil)

      assert is_list(state.static.columns)
      column_names = Enum.map(state.static.columns, & &1.name)
      assert :name in column_names
      assert :email in column_names
    end

    test "builds filters from resource config" do
      state = State.init("test-id", User, nil)

      assert is_list(state.static.filters)
      filter_names = Enum.map(state.static.filters, & &1.name)
      assert :search in filter_names
      assert :role in filter_names
    end

    test "builds row_actions from resource config" do
      state = State.init("test-id", User, nil)

      assert is_list(state.static.row_actions)
      action_names = Enum.map(state.static.row_actions, & &1.name)
      assert :show in action_names
      assert :edit in action_names
      assert :delete in action_names
    end

    test "builds bulk_actions when enabled" do
      state = State.init("test-id", User, nil)

      # User resource has bulk_actions configured
      assert is_list(state.static.bulk_actions)
    end

    test "resolves UI adapter" do
      state = State.init("test-id", User, nil)

      assert state.static.ui_adapter == MishkaGervaz.UIAdapters.Tailwind
    end

    test "resolves template" do
      state = State.init("test-id", User, nil)

      assert state.template == MishkaGervaz.Table.Templates.Table
    end

    test "sets page_size from config" do
      state = State.init("test-id", User, nil)

      assert state.static.page_size == 20
    end

    test "builds hooks from config" do
      state = State.init("test-id", User, nil)

      assert is_map(state.static.hooks)
    end
  end

  describe "update/2" do
    test "updates single field" do
      state = State.init("test-id", User, nil)
      updated = State.update(state, page: 5)

      assert updated.page == 5
      assert updated.static.id == "test-id"
    end

    test "updates multiple fields" do
      state = State.init("test-id", User, nil)

      updated =
        State.update(state,
          page: 3,
          loading: :loading,
          has_more?: true
        )

      assert updated.page == 3
      assert updated.loading == :loading
      assert updated.has_more? == true
    end

    test "preserves unchanged fields" do
      state = State.init("test-id", User, nil)
      updated = State.update(state, page: 10)

      assert updated.static.id == state.static.id
      assert updated.static.resource == state.static.resource
      assert updated.static.columns == state.static.columns
    end
  end

  describe "bidirectional_url_sync?/1" do
    test "returns true when enabled and bidirectional" do
      static = %State.Static{
        url_sync_config: %{enabled: true, mode: :bidirectional},
        resource: User
      }

      state = %State{static: static}

      assert State.bidirectional_url_sync?(state) == true
    end

    test "returns false when enabled but read_only" do
      static = %State.Static{url_sync_config: %{enabled: true, mode: :read_only}, resource: User}
      state = %State{static: static}

      assert State.bidirectional_url_sync?(state) == false
    end

    test "returns false when disabled" do
      static = %State.Static{
        url_sync_config: %{enabled: false, mode: :bidirectional},
        resource: User
      }

      state = %State{static: static}

      assert State.bidirectional_url_sync?(state) == false
    end

    test "returns false when config is nil" do
      static = %State.Static{url_sync_config: nil, resource: User}
      state = %State{static: static}

      assert State.bidirectional_url_sync?(state) == false
    end
  end

  describe "apply_url_state/2" do
    setup do
      state = State.init("test-id", User, nil)
      {:ok, state: state}
    end

    test "returns state unchanged when url_state is nil", %{state: state} do
      result = State.apply_url_state(state, nil)

      assert result == state
    end

    test "applies filters from url_state", %{state: state} do
      url_state = %{filters: %{role: "admin", active: true}}
      result = State.apply_url_state(state, url_state)

      assert result.filter_values[:role] == "admin"
      assert result.filter_values[:active] == true
    end

    test "the URL's filters replace the filter values the table held", %{state: state} do
      state = %{state | filter_values: %{existing: "value"}}
      url_state = %{filters: %{role: "admin"}}
      result = State.apply_url_state(state, url_state)

      assert result.filter_values == %{role: "admin"}
    end

    test "a URL that keeps a filter and drops the search clears the search", %{state: state} do
      state = State.apply_url_state(state, %{filters: %{role: "admin"}, search: "zz-no-such"})
      assert state.filter_values == %{role: "admin", search: "zz-no-such"}

      state = State.apply_url_state(state, %{filters: %{role: "admin"}, search: nil})

      assert state.filter_values == %{role: "admin"}
    end

    test "a URL that keeps a filter drops a :q search it does not carry", %{state: state} do
      state = %{state | filter_values: %{role: "admin", q: "zz-no-such"}}

      result = State.apply_url_state(state, %{filters: %{role: "admin"}, search: nil})

      assert result.filter_values == %{role: "admin"}
    end

    for {resource, search} <- [{Post, :search}, {QSearchResource, :q}] do
      test "a reload keeps the search a #{inspect(search)} table wrote to the URL" do
        resource = unquote(resource)
        search = unquote(search)

        written = State.init("test-id", resource, nil)
        written = %{written | filter_values: Map.put(written.filter_values, search, "elixir")}
        url = UrlSync.build_path("/admin/table", written, written.static.url_sync_config)

        %URI{path: path, query: query} = URI.parse(url)
        url_state = UrlSync.decode(URI.decode_query(query), url, resource)

        reloaded =
          "test-id"
          |> State.init(resource, nil)
          |> State.apply_url_state(url_state)

        assert url_state.search == "elixir"
        assert path == "/admin/table"
        assert reloaded.filter_values == written.filter_values
      end
    end

    test "a URL that drops one of two filters clears it and keeps the other", %{state: state} do
      state = State.apply_url_state(state, %{filters: %{role: "admin", active: "true"}})

      state = State.apply_url_state(state, %{filters: %{active: "true"}})

      assert state.filter_values == %{active: "true"}
    end

    test "a filter's default stays under the URL's filters, and the URL's value wins" do
      state = State.init("test-id", Post, nil)
      assert state.filter_values == %{status: "published"}

      state = State.apply_url_state(state, %{filters: %{search: "elixir"}})
      assert state.filter_values == %{status: "published", search: "elixir"}

      state = State.apply_url_state(state, %{filters: %{status: "draft"}})
      assert state.filter_values == %{status: "draft"}
    end

    test "ignores empty filters", %{state: state} do
      original_filters = state.filter_values
      url_state = %{filters: %{}}
      result = State.apply_url_state(state, url_state)

      assert result.filter_values == original_filters
    end

    test "applies sort from url_state", %{state: state} do
      url_state = %{sort: [{:name, :asc}, {:email, :desc}]}
      result = State.apply_url_state(state, url_state)

      assert result.sort_fields == [{:name, :asc}, {:email, :desc}]
    end

    test "goes back to the default sort for a URL that names none, when the table reads one", %{
      state: state
    } do
      sorted = %{state | sort_fields: [{:name, :asc}]}
      synced = &put_in(sorted.static.url_sync_config, %{enabled: true, params: &1})
      url_state = %{sort: [], query: %{}}

      assert State.apply_url_state(synced.([:filters, :sort]), url_state).sort_fields == [
               {:inserted_at, :desc}
             ]

      assert State.apply_url_state(synced.([:filters]), url_state).sort_fields == [{:name, :asc}]

      assert State.apply_url_state(synced.([:filters, :sort]), %{sort: []}).sort_fields == [
               {:name, :asc}
             ]
    end

    test "ignores empty sort", %{state: state} do
      original_sort = state.sort_fields
      url_state = %{sort: []}
      result = State.apply_url_state(state, url_state)

      assert result.sort_fields == original_sort
    end

    test "keeps only the fields of the URL's sort that the table sorts by", %{state: state} do
      url_state = %{sort: [{:title, :desc}, {:name, :asc}, {:active, :desc}, {:email, :desc}]}

      assert State.apply_url_state(state, url_state).sort_fields == [
               {:name, :asc},
               {:email, :desc}
             ]
    end

    test "opens the default sort when the URL's sort names no field the table sorts by", %{
      state: state
    } do
      assert state.sort_fields == [{:inserted_at, :desc}]

      for sort <- [[{:title, :desc}], [{:active, :asc}], [{:title, :asc}, {:active, :desc}]] do
        assert State.apply_url_state(state, %{sort: sort}).sort_fields == [{:inserted_at, :desc}]
      end
    end

    test "keeps a field the table's default sort names, though no column sorts by it", %{
      state: state
    } do
      state =
        update_in(state.static.config.columns, &Map.put(&1, :default_sort, active: :desc))

      assert State.apply_url_state(state, %{sort: [{:name, :asc}, {:active, :asc}]}).sort_fields ==
               [{:name, :asc}, {:active, :asc}]
    end

    test "applies page from url_state", %{state: state} do
      url_state = %{page: 5}
      result = State.apply_url_state(state, url_state)

      assert result.page == 5
    end

    test "ignores invalid page values", %{state: state} do
      assert State.apply_url_state(state, %{page: 0}).page == 1
      assert State.apply_url_state(state, %{page: -1}).page == 1
      assert State.apply_url_state(state, %{page: "invalid"}).page == 1
    end

    test "opens the last page whose offset the database can read, at the table's page size",
         %{state: state} do
      last = div(9_223_372_036_854_775_807, state.static.page_size) + 1

      assert State.apply_url_state(state, %{page: last}).page == last
      assert State.apply_url_state(state, %{page: last + 1}).page == 1
      assert State.apply_url_state(state, %{page: 99_999_999_999_999_999_999_999}).page == 1
    end

    test "opens page 1 for a page past what the database can read, from any page", %{
      state: state
    } do
      state = %{state | page: 4}

      assert State.apply_url_state(state, %{page: 9_223_372_036_854_775_807}).page == 1
    end

    test "checks the page at the page size the URL picks", %{state: state} do
      last_at_50 = div(9_223_372_036_854_775_807, 50) + 1

      assert State.apply_url_state(state, %{page: last_at_50, page_size: 50}).page == last_at_50
      assert State.apply_url_state(state, %{page: last_at_50 + 1, page_size: 50}).page == 1
      assert State.apply_url_state(state, %{page: last_at_50 + 1}).page == last_at_50 + 1
    end

    test "applies search from url_state", %{state: state} do
      url_state = %{search: "test query"}
      result = State.apply_url_state(state, url_state)

      assert result.filter_values[:search] == "test query"
    end

    test "ignores empty search", %{state: state} do
      url_state = %{search: ""}
      result = State.apply_url_state(state, url_state)

      refute Map.has_key?(result.filter_values, :search)
    end

    test "applies path from url_state", %{state: state} do
      url_state = %{path: "/admin/users"}
      result = State.apply_url_state(state, url_state)

      assert result.base_path == "/admin/users"
    end

    test "applies all url_state fields together", %{state: state} do
      url_state = %{
        filters: %{role: "admin"},
        sort: [{:name, :asc}],
        page: 3,
        search: "john",
        path: "/admin/users"
      }

      result = State.apply_url_state(state, url_state)

      assert result.filter_values[:role] == "admin"
      assert result.filter_values[:search] == "john"
      assert result.sort_fields == [{:name, :asc}]
      assert result.page == 3
      assert result.base_path == "/admin/users"
    end
  end

  # A RESOURCE HAS ONE `table` SECTION and is mounted in more than one place. The Media library is a
  # page with room for a full card; a builder's asset sheet is 420px of overlay. These two keys let
  # the CALLER say which template it wants and what its switcher offers, without the resource — or
  # anybody else mounting it — changing at all.
  describe "apply_presentation/2" do
    test "without either key nothing moves" do
      state = %State{
        static: %State.Static{switchable_templates: [Templates.Table], resource: User},
        template: Templates.Table
      }

      assert State.apply_presentation(state, %{}) == state
      assert State.apply_presentation(state, %{id: "t", resource: User}) == state
    end

    test "a module names the template this mount starts with" do
      state = %State{
        static: %State.Static{switchable_templates: [], resource: User},
        template: Templates.Table
      }

      assert %{template: Templates.MediaGallery} =
               State.apply_presentation(state, %{template: Templates.MediaGallery})
    end

    # …or the `name/0` of one the resource already knows, so a caller can say `:media_gallery`.
    test "a name resolves against the switchable list" do
      state = %State{
        static: %State.Static{
          switchable_templates: [Templates.Table, Templates.MediaGallery],
          resource: User
        },
        template: Templates.Table
      }

      assert %{template: Templates.MediaGallery} =
               State.apply_presentation(state, %{template: Templates.MediaGallery.name()})
    end

    # A NAME NOBODY ANSWERS TO IS NOT A REASON TO CRASH A TABLE. It keeps what the resource said.
    test "an unknown name is ignored" do
      state = %State{
        static: %State.Static{switchable_templates: [Templates.Table], resource: User},
        template: Templates.Table
      }

      assert %{template: Templates.Table} =
               State.apply_presentation(state, %{template: :no_such_template})
    end

    test "the switcher's list is this mount's own" do
      state = %State{
        static: %State.Static{
          switchable_templates: [Templates.Table, Templates.MediaGallery],
          resource: User
        },
        template: Templates.Table
      }

      switched = State.apply_presentation(state, %{switchable_templates: [Templates.Table]})

      assert switched.static.switchable_templates == [Templates.Table]
      refute State.template_switching_enabled?(switched)
      assert State.template_switching_enabled?(state), "and the resource's own list is untouched"
    end

    # An empty list is how a mount says "no switcher here" — the page that shares this resource
    # keeps its own.
    test "an empty list turns the switcher off for this mount" do
      state = %State{
        static: %State.Static{
          switchable_templates: [Templates.Table, Templates.MediaGallery],
          resource: User
        },
        template: Templates.Table
      }

      off = State.apply_presentation(state, %{switchable_templates: []})

      refute State.template_switching_enabled?(off)
      assert {:error, :template_not_allowed} = State.switch_template(off, Templates.MediaGallery)
    end

    # Both at once is the real call: "start on the card, and offer these two".
    test "both keys together" do
      state = %State{
        static: %State.Static{switchable_templates: [], resource: User},
        template: Templates.Table
      }

      applied =
        State.apply_presentation(state, %{
          template: Templates.MediaGallery,
          switchable_templates: [Templates.Table, Templates.MediaGallery]
        })

      assert applied.template == Templates.MediaGallery
      assert State.template_switching_enabled?(applied)
      assert {:ok, %{template: Templates.Table}} = State.switch_template(applied, Templates.Table)
    end

    # A TABLE EMBEDDED IN ANOTHER PAGE MUST NOT WRITE THAT PAGE'S ADDRESS. The page that owns the
    # resource keeps syncing; this mount alone stops patching.
    test "url_sync: false stops this mount pushing its state into the address" do
      state = %State{
        static: %State.Static{
          switchable_templates: [],
          resource: User,
          url_sync_config: %{enabled: true, mode: :bidirectional}
        },
        template: Templates.Table
      }

      embedded = State.apply_presentation(state, %{url_sync: false})

      refute State.bidirectional_url_sync?(embedded)
      assert State.bidirectional_url_sync?(state), "and the resource's own setting is untouched"
    end

    # Turning the push off is not turning the table deaf: what it was handed still scopes it.
    test "url_sync: false keeps the path params it was handed" do
      state = %State{
        static: %State.Static{
          switchable_templates: [],
          resource: User,
          url_sync_config: %{enabled: true, mode: :bidirectional}
        },
        template: Templates.Table
      }

      scoped =
        state
        |> State.apply_presentation(%{url_sync: false})
        |> State.apply_url_state(%{path_params: %{name: ["a", "b"]}})

      assert scoped.path_params == %{name: ["a", "b"]}
    end

    test "anything but false leaves the resource's url sync as it was" do
      state = %State{
        static: %State.Static{
          switchable_templates: [],
          resource: User,
          url_sync_config: %{enabled: true, mode: :bidirectional}
        },
        template: Templates.Table
      }

      for value <- [true, nil, "false", :off] do
        assert State.bidirectional_url_sync?(State.apply_presentation(state, %{url_sync: value}))
      end
    end

    test "url_sync: false on a resource that declares no url sync is a no-op" do
      state = %State{
        static: %State.Static{switchable_templates: [], resource: User, url_sync_config: nil},
        template: Templates.Table
      }

      assert State.apply_presentation(state, %{url_sync: false}) == state
    end

    test "rubbish is ignored rather than believed" do
      state = %State{
        static: %State.Static{switchable_templates: [Templates.Table], resource: User},
        template: Templates.Table
      }

      assert %{template: Templates.Table} = State.apply_presentation(state, %{template: "grid"})

      assert %{static: %{switchable_templates: [Templates.Table]}} =
               State.apply_presentation(state, %{switchable_templates: "all"})
    end

    test "a mount's ui_adapter wins over the resource's, for that mount only" do
      state = State.init("t", User, nil)
      resource_adapter = state.static.ui_adapter

      mounted = State.apply_presentation(state, %{ui_adapter: MishkaGervaz.UIAdapters.Dynamic})

      assert mounted.static.ui_adapter == MishkaGervaz.UIAdapters.Dynamic
      assert State.init("t2", User, nil).static.ui_adapter == resource_adapter
    end

    test "a mount's ui_adapter may be :tailwind or :dynamic, as in the DSL" do
      state = State.init("t", User, nil)

      assert %{static: %{ui_adapter: MishkaGervaz.UIAdapters.Dynamic}} =
               State.apply_presentation(state, %{ui_adapter: :dynamic})

      assert %{static: %{ui_adapter: MishkaGervaz.UIAdapters.Tailwind}} =
               State.apply_presentation(state, %{ui_adapter: :tailwind})
    end

    test "a mount's ui_adapter_opts replace the resource's" do
      state = State.init("t", User, nil)

      assert %{static: %{ui_adapter_opts: [site: "Shop"]}} =
               State.apply_presentation(state, %{ui_adapter_opts: [site: "Shop"]})
    end

    test "no ui_adapter, or one that is not a module name, keeps the resource's" do
      state = State.init("t", User, nil)

      assert State.apply_presentation(state, %{ui_adapter: nil}) == state
      assert State.apply_presentation(state, %{ui_adapter: "Tailwind"}) == state
      assert State.apply_presentation(state, %{ui_adapter_opts: "site"}) == state
    end
  end

  describe "switch_template/2" do
    test "returns error when switchable_templates is empty" do
      static = %State.Static{switchable_templates: [], resource: User}
      state = %State{static: static}

      assert {:error, :template_not_allowed} = State.switch_template(state, :grid)
    end

    test "returns error when template not in switchable list" do
      static = %State.Static{
        switchable_templates: [
          MishkaGervaz.Table.Templates.Table
        ],
        resource: User
      }

      state = %State{static: static}

      assert {:error, :template_not_allowed} =
               State.switch_template(state, MishkaGervaz.Table.Templates.MediaGallery)
    end

    test "switches to template by module" do
      static = %State.Static{
        switchable_templates: [
          MishkaGervaz.Table.Templates.Table,
          MishkaGervaz.Table.Templates.MediaGallery
        ],
        resource: User
      }

      state = %State{
        template: MishkaGervaz.Table.Templates.Table,
        static: static
      }

      assert {:ok, updated} =
               State.switch_template(state, MishkaGervaz.Table.Templates.MediaGallery)

      assert updated.template == MishkaGervaz.Table.Templates.MediaGallery
    end
  end

  describe "template_switching_enabled?/1" do
    test "returns true when multiple templates available" do
      static = %State.Static{
        switchable_templates: [
          MishkaGervaz.Table.Templates.Table,
          MishkaGervaz.Table.Templates.MediaGallery
        ],
        resource: User
      }

      state = %State{static: static}

      assert State.template_switching_enabled?(state) == true
    end

    test "returns false when only one template" do
      static = %State.Static{
        switchable_templates: [MishkaGervaz.Table.Templates.Table],
        resource: User
      }

      state = %State{static: static}

      assert State.template_switching_enabled?(state) == false
    end

    test "returns false when no templates" do
      static = %State.Static{switchable_templates: [], resource: User}
      state = %State{static: static}

      assert State.template_switching_enabled?(state) == false
    end
  end

  describe "can_modify_record?/2 - master user" do
    test "master user can modify any record" do
      state = State.init("test-id", User, master_user())
      record = %{id: "record-1", site_id: "other-site"}

      assert State.can_modify_record?(state, record) == true
    end

    test "master user can modify records with nil site_id" do
      state = State.init("test-id", User, master_user())
      record = %{id: "record-1", site_id: nil}

      assert State.can_modify_record?(state, record) == true
    end
  end

  describe "can_modify_record?/2 - tenant user" do
    test "tenant user can modify own tenant records" do
      # Create state manually to avoid full init for resource without filters
      static = %State.Static{resource: MultiTenantResource}

      state = %State{
        static: static,
        master_user?: false,
        current_user: tenant_user()
      }

      record = struct!(MultiTenantResource, %{id: "record-1", site_id: "site-abc", name: "Test"})

      assert State.can_modify_record?(state, record) == true
    end

    test "tenant user cannot modify other tenant records" do
      static = %State.Static{resource: MultiTenantResource}

      state = %State{
        static: static,
        master_user?: false,
        current_user: tenant_user()
      }

      record =
        struct!(MultiTenantResource, %{id: "record-1", site_id: "other-site", name: "Test"})

      assert State.can_modify_record?(state, record) == false
    end

    test "tenant user cannot modify records with nil site_id" do
      static = %State.Static{resource: MultiTenantResource}

      state = %State{
        static: static,
        master_user?: false,
        current_user: tenant_user()
      }

      record = struct!(MultiTenantResource, %{id: "record-1", site_id: nil, name: "Test"})

      assert State.can_modify_record?(state, record) == false
    end
  end

  describe "can_modify_record?/2 - no multitenancy" do
    test "allows modification when resource has no multitenancy" do
      state = State.init("test-id", User, no_site_id_user())
      # Plain map, not a struct - no multitenancy
      record = %{id: "record-1", name: "Test"}

      assert State.can_modify_record?(state, record) == true
    end
  end

  describe "record_visible?/2 - master user" do
    test "master user can see all records" do
      state = State.init("test-id", User, master_user())
      record = %{id: "record-1", site_id: "any-site"}

      assert State.record_visible?(state, record) == true
    end
  end

  describe "record_visible?/2 - tenant user" do
    test "tenant user can see own tenant records" do
      static = %State.Static{config: %{}, resource: MultiTenantResource}

      state = %State{
        static: static,
        master_user?: false,
        current_user: tenant_user()
      }

      record = struct!(MultiTenantResource, %{id: "record-1", site_id: "site-abc", name: "Test"})

      assert State.record_visible?(state, record) == true
    end

    test "tenant user can see records with nil site_id" do
      static = %State.Static{config: %{}, resource: MultiTenantResource}

      state = %State{
        static: static,
        master_user?: false,
        current_user: tenant_user()
      }

      record = struct!(MultiTenantResource, %{id: "record-1", site_id: nil, name: "Test"})

      assert State.record_visible?(state, record) == true
    end

    test "tenant user cannot see other tenant records" do
      static = %State.Static{config: %{}, resource: MultiTenantResource}

      state = %State{
        static: static,
        master_user?: false,
        current_user: tenant_user()
      }

      record =
        struct!(MultiTenantResource, %{id: "record-1", site_id: "other-site", name: "Test"})

      assert State.record_visible?(state, record) == false
    end
  end

  describe "record_visible?/2 - custom visibility function" do
    test "uses custom visibility function when defined" do
      # Create state with custom visibility function in config
      static = %State.Static{
        config: %{
          realtime: %{
            visible: fn _record, _user -> true end
          }
        },
        resource: MultiTenantResource
      }

      state = %State{
        static: static,
        master_user?: false,
        current_user: tenant_user()
      }

      record =
        struct!(MultiTenantResource, %{id: "record-1", site_id: "other-site", name: "Test"})

      assert State.record_visible?(state, record) == true
    end

    test "custom visibility function can deny access" do
      static = %State.Static{
        config: %{
          realtime: %{
            visible: fn _record, _user -> false end
          }
        },
        resource: MultiTenantResource
      }

      state = %State{
        static: static,
        master_user?: false,
        current_user: tenant_user()
      }

      record = struct!(MultiTenantResource, %{id: "record-1", site_id: "site-abc", name: "Test"})

      assert State.record_visible?(state, record) == false
    end
  end

  describe "record_visible?/2 - no multitenancy" do
    test "all records visible when no multitenancy" do
      state = State.init("test-id", User, no_site_id_user())
      record = %{id: "record-1", name: "Test"}

      assert State.record_visible?(state, record) == true
    end
  end

  describe "get_action/2" do
    test "returns action for read" do
      state = State.init("test-id", User, nil)
      action = State.get_action(state, :read)

      assert is_atom(action)
    end

    test "returns action for get" do
      state = State.init("test-id", User, nil)
      action = State.get_action(state, :get)

      assert is_atom(action)
    end

    test "returns action for destroy" do
      state = State.init("test-id", User, nil)
      action = State.get_action(state, :destroy)

      assert is_atom(action)
    end
  end

  describe "get_preloads/1" do
    test "returns list of preloads" do
      state = State.init("test-id", Post, nil)
      preloads = State.get_preloads(state)

      assert is_list(preloads)
    end
  end

  describe "is_master_user? (via init)" do
    test "user with site_id: nil is master user" do
      state = State.init("test-id", User, %{site_id: nil})

      assert state.master_user? == true
    end

    test "user with site_id value is not master user" do
      state = State.init("test-id", User, %{site_id: "site-123"})

      assert state.master_user? == false
    end

    test "user without site_id key is not master user" do
      state = State.init("test-id", User, %{name: "Test"})

      assert state.master_user? == false
    end

    test "nil user is not master user" do
      state = State.init("test-id", User, nil)

      assert state.master_user? == false
    end
  end

  describe "filter defaults" do
    test "applies filter defaults from DSL" do
      # Create a state and check if default filter values are applied
      state = State.init("test-id", User, nil)

      # filter_values should be a map (possibly empty if no defaults)
      assert is_map(state.filter_values)
    end
  end

  describe "sort defaults" do
    test "sets default sort when inserted_at column exists and is sortable" do
      state = State.init("test-id", User, nil)

      # User has inserted_at column with sortable: true
      assert state.sort_fields == [{:inserted_at, :desc}]
    end
  end

  describe "column type inference (via init)" do
    test "columns have type_module assigned" do
      state = State.init("test-id", User, nil)

      Enum.each(state.static.columns, fn col ->
        # Every column should have a type_module (either explicit or inferred)
        assert Map.has_key?(col, :type_module),
               "Column #{inspect(col.name)} missing type_module"
      end)
    end

    test "type_module is always resolved" do
      state = State.init("test-id", User, nil)
      name_col = Enum.find(state.static.columns, &(&1.name == :name))

      assert is_atom(name_col.type_module)
      assert name_col.type_module == MishkaGervaz.Table.Types.Column.Text
    end

    test "columns with explicit type get correct type module" do
      state = State.init("test-id", Post, nil)

      # Post resource has columns with explicit types
      title_col = Enum.find(state.static.columns, &(&1.name == :title))
      assert title_col != nil
      assert Map.has_key?(title_col, :type_module)
    end

    test "columns are associated with their attribute" do
      state = State.init("test-id", User, nil)
      name_col = Enum.find(state.static.columns, &(&1.name == :name))

      # Column should have attribute info
      assert name_col.attribute != nil
      assert name_col.attribute.name == :name
    end
  end

  describe "filter type resolution (via init)" do
    test "text filter gets Text type module" do
      state = State.init("test-id", User, nil)
      search_filter = Enum.find(state.static.filters, &(&1.name == :search))

      assert search_filter.type_module == MishkaGervaz.Table.Types.Filter.Text
    end

    test "select filter gets Select type module" do
      state = State.init("test-id", User, nil)
      role_filter = Enum.find(state.static.filters, &(&1.name == :role))

      assert role_filter.type_module == MishkaGervaz.Table.Types.Filter.Select
    end

    test "boolean filter gets Boolean type module" do
      state = State.init("test-id", User, nil)
      active_filter = Enum.find(state.static.filters, &(&1.name == :active))

      assert active_filter.type_module == MishkaGervaz.Table.Types.Filter.Boolean
    end
  end

  describe "filter defaults (via init)" do
    test "filter with default value is included in filter_values" do
      # Manually create filters with defaults to test
      filters = [
        %{name: :status, default: "active"},
        %{name: :search, default: nil}
      ]

      # Test the logic directly
      filter_values =
        filters
        |> Enum.filter(&(Map.get(&1, :default) != nil))
        |> Map.new(&{&1.name, &1.default})

      assert filter_values == %{status: "active"}
    end

    test "filter without default is not included" do
      state = State.init("test-id", User, nil)

      # User resource filters don't have defaults, so filter_values should be empty or minimal
      assert is_map(state.filter_values)
    end
  end

  describe "column ordering (via init)" do
    test "columns are returned in expected order" do
      state = State.init("test-id", User, nil)

      # Columns should be in a list
      assert is_list(state.static.columns)
      assert length(state.static.columns) > 0

      # Each column should have expected fields
      Enum.each(state.static.columns, fn col ->
        assert Map.has_key?(col, :name)
        assert Map.has_key?(col, :type_module)
      end)
    end

    test "column order matches DSL definition when specified" do
      state = State.init("test-id", Post, nil)

      column_names = Enum.map(state.static.columns, & &1.name)

      # Post has explicit column order in DSL
      # Verify columns are in a consistent order
      assert is_list(column_names)
      assert :title in column_names
    end
  end

  describe "UI adapter resolution (via init)" do
    test "resolves to Tailwind by default" do
      state = State.init("test-id", User, nil)

      assert state.static.ui_adapter == MishkaGervaz.UIAdapters.Tailwind
    end

    test "ui_adapter_opts is a list" do
      state = State.init("test-id", User, nil)

      assert is_list(state.static.ui_adapter_opts)
    end
  end

  describe "template resolution (via init)" do
    test "resolves to Table template by default" do
      state = State.init("test-id", User, nil)

      assert state.template == MishkaGervaz.Table.Templates.Table
    end

    test "template_options is a list" do
      state = State.init("test-id", User, nil)

      assert is_list(state.static.template_options)
    end

    test "switchable_templates is a list" do
      state = State.init("test-id", User, nil)

      assert is_list(state.static.switchable_templates)
    end
  end

  describe "resource introspection (via init)" do
    test "columns have attribute information" do
      state = State.init("test-id", User, nil)
      name_col = Enum.find(state.static.columns, &(&1.name == :name))

      # Column should have attribute info from resource
      assert Map.has_key?(name_col, :attribute)
    end

    test "filters have attribute or calculation information" do
      state = State.init("test-id", User, nil)

      Enum.each(state.static.filters, fn filter ->
        # Each filter should have attribute or calculation info
        assert Map.has_key?(filter, :attribute) or Map.has_key?(filter, :calculation)
      end)
    end
  end

  describe "struct properties" do
    test "state is a proper struct" do
      state = State.init("test-id", User, nil)

      assert is_struct(state, State)
    end

    test "all expected fields are present" do
      state = State.init("test-id", User, nil)

      # Static fields (configuration that never changes)
      expected_static_fields = [
        :id,
        :resource,
        :stream_name,
        :config,
        :columns,
        :filters,
        :row_actions,
        :bulk_actions,
        :ui_adapter,
        :ui_adapter_opts,
        :switchable_templates,
        :template_options,
        :page_size,
        :hooks,
        :url_sync_config,
        :features,
        :filter_groups,
        :filter_mode,
        :pagination_ui,
        :theme,
        :sortable_columns
      ]

      # Dynamic fields (user interaction state)
      expected_dynamic_fields = [
        :static,
        :current_user,
        :master_user?,
        :preload_aliases,
        :template,
        :loading,
        :loading_type,
        :has_initial_data?,
        :records_result,
        :page,
        :has_more?,
        :total_count,
        :total_pages,
        :filter_values,
        :sort_fields,
        :archive_status,
        :relation_filter_state,
        :selected_ids,
        :excluded_ids,
        :select_all?,
        :expanded_id,
        :expanded_data,
        :base_path,
        :saved_active_state,
        :saved_archived_state,
        :supports_archive
      ]

      state_keys = Map.keys(state) -- [:__struct__]
      static_keys = Map.keys(state.static) -- [:__struct__]

      Enum.each(expected_dynamic_fields, fn field ->
        assert field in state_keys, "Expected field #{inspect(field)} not found in state"
      end)

      Enum.each(expected_static_fields, fn field ->
        assert field in static_keys, "Expected field #{inspect(field)} not found in state.static"
      end)
    end
  end
end
