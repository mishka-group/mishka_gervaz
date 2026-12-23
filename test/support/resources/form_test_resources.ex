defmodule MishkaGervaz.Test.Resources.TestEmbed do
  @moduledoc false
  use Ash.Resource, data_layer: :embedded

  attributes do
    attribute :name, :string, allow_nil?: false, public?: true
    attribute :value, :string, public?: true
    attribute :count, :integer, public?: true
    attribute :active, :boolean, public?: true
  end
end

defmodule MishkaGervaz.Test.Resources.SingleEmbed do
  @moduledoc false
  use Ash.Resource, data_layer: :embedded

  attributes do
    attribute :street, :string, allow_nil?: false, public?: true
    attribute :city, :string, allow_nil?: false, public?: true
    attribute :zip, :string, public?: true
  end
end

defmodule MishkaGervaz.Test.Resources.NestedForm do
  @moduledoc """
  Test resource for nested/embedded form fields — auto-infer + map-based nested_fields.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :nested_form_table
        route "/admin/nested"
      end

      columns do
        column :title
      end
    end

    form do
      identity do
        name :nested_form
        route "/admin/nested"
      end

      source do
        master_check fn user -> user && user.role == :admin end

        actions do
          create {:master_create, :create}
          update {:master_update, :update}
          read {:master_get, :read}
        end
      end

      fields do
        field :title, :text do
          required true
        end

        # Auto-infer all sub-fields from TestEmbed, add_label in ui do
        field :items, :nested do
          ui do
            label "Items"
            add_label "+ Add Item"
            remove_label "Remove"
          end
        end

        # Auto-infer from SingleEmbed (single, not array)
        field :address do
        end

        # Explicit map-based nested_fields (backward compat)
        field :tags, :nested do
          nested_fields [
            %{name: :name, type: :text, label: "Tag Name"},
            %{name: :value, type: :textarea, label: "Tag Value"}
          ]

          add_label "+ Add Tag"
        end
      end

      groups do
        group :main do
          fields [:title, :items, :address, :tags]

          ui do
            label "Main"
          end
        end
      end

      submit do
        create label: "Create"
      end
    end
  end

  actions do
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      prepare build(sort: [inserted_at: :desc])
    end

    read :tenant_read do
      prepare build(sort: [inserted_at: :desc])
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string do
      allow_nil? false
      public? true
    end

    attribute :items, {:array, MishkaGervaz.Test.Resources.TestEmbed} do
      default []
      public? true
    end

    attribute :address, MishkaGervaz.Test.Resources.SingleEmbed do
      public? true
    end

    attribute :tags, {:array, MishkaGervaz.Test.Resources.TestEmbed} do
      default []
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end
end

defmodule MishkaGervaz.Test.Resources.NestedDslForm do
  @moduledoc """
  Test resource for nested_field DSL entity — explicit overrides with ui do blocks.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :nested_dsl_form_table
        route "/admin/nested-dsl"
      end

      columns do
        column :title
      end
    end

    form do
      identity do
        name :nested_dsl_form
        route "/admin/nested-dsl"
      end

      source do
        master_check fn user -> user && user.role == :admin end

        actions do
          create {:master_create, :create}
          update {:master_update, :update}
          read {:master_get, :read}
        end
      end

      fields do
        field :title, :text, required: true

        # nested_field DSL entities with overrides
        field :items, :nested do
          ui do
            label "Custom Items"
            add_label "+ Add Custom Item"
            remove_label "Remove Item"
          end

          # Override :name — custom label and placeholder
          nested_field :name do
            ui do
              label "Item Name"
              placeholder "e.g. Widget"
            end
          end

          # Override :count — type auto-detected as :number
          nested_field :count do
            required true

            ui do
              label "Quantity"
              placeholder "0"
            end
          end

          # Override :active — hidden from form
          nested_field :active do
            visible false
          end

          # :value not listed — auto-inferred from embed
        end

        # Single embed with nested_field overrides
        field :address, :nested do
          ui do
            label "Address"
          end

          nested_field :street do
            ui do
              label "Street Address"
              placeholder "123 Main St"
              span 2
            end
          end

          nested_field :zip do
            ui do
              placeholder "e.g. 90210"
            end
          end

          # :city not listed — auto-inferred
        end

        # nested_field with type override (text -> textarea)
        field :notes, :nested do
          ui do
            label "Notes"
            add_label "+ Add Note"
          end

          nested_field :name, :text do
            required true

            ui do
              label "Note Title"
              placeholder "Title..."
            end
          end

          nested_field :value, :textarea do
            ui do
              label "Note Content"
              placeholder "Write your note..."
              rows 6
              class "font-mono text-sm"
            end
          end
        end
      end

      groups do
        group :main do
          fields [:title, :items, :address, :notes]

          ui do
            label "Main"
          end
        end
      end

      submit do
        create label: "Create"
      end
    end
  end

  actions do
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      prepare build(sort: [inserted_at: :desc])
    end

    read :tenant_read do
      prepare build(sort: [inserted_at: :desc])
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string, allow_nil?: false, public?: true

    attribute :items, {:array, MishkaGervaz.Test.Resources.TestEmbed} do
      default []
      public? true
    end

    attribute :address, MishkaGervaz.Test.Resources.SingleEmbed, public?: true

    attribute :notes, {:array, MishkaGervaz.Test.Resources.TestEmbed} do
      default []
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end
end

defmodule MishkaGervaz.Test.Resources.FormPost do
  @moduledoc """
  Test resource for the form DSL — standard form with full DSL coverage.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :form_post_table
        route "/admin/posts"
      end

      columns do
        column :title
      end
    end

    form do
      identity do
        name :form_post
        route "/admin/posts"
      end

      source do
        actor_key :current_user
        master_check fn user -> user && user.role == :admin end

        actions do
          create {:master_create, :create}
          update {:master_update, :update}
          read {:master_get, :read}
        end

        preload do
          always [:user]
          master [:comments, master_category: :category]
          tenant tenant_category: :category
        end
      end

      fields do
        field :title, :text do
          required true
          position :first

          ui do
            label "Post Title"
            placeholder "Enter title..."
            description "Main title"
            icon "hero-document-text"
            class "font-bold"
            span 2
            debounce 300
          end
        end

        field :content, :textarea do
          ui do
            label "Content"
            rows 10
          end
        end

        field :status, :select do
          required true
          default :draft
          options [{:draft, "Draft"}, {:published, "Published"}, {:archived, "Archived"}]
          include_nil "-- Select --"

          ui do
            label "Status"
          end
        end

        field :language, :combobox do
          options [{"English", "en"}, {"Hebrew", "he"}, {"Arabic", "ar"}]

          ui do
            label "Language"
            placeholder "Type or select language..."
          end
        end

        field :priority, :number do
          min 0
          max 100
          default 0

          ui do
            label "Priority"
            step 1
          end
        end

        field :featured, :toggle do
          default false

          ui do
            label "Featured"
          end
        end

        field :metadata, :json do
          empty(%{})

          ui do
            label "Metadata"
            rows 5
          end
        end

        field :user_id, :relation do
          load_action {:master_read, :tenant_read}
          mode :search
          display_field :email
          search_field :email

          ui do
            label "User"
          end
        end
      end

      groups do
        group :general do
          fields [:title, :content, :status, :language]
          position :first

          ui do
            label "General"
            icon "hero-pencil"
            description "Core fields"
            class "border p-4"
            header_class "text-lg font-bold"
            extra %{custom: true}
          end
        end

        group :settings do
          fields [:priority, :featured, :metadata, :user_id]
          collapsible true
          collapsed true

          ui do
            label "Settings"
          end
        end
      end

      layout do
        columns 2
        mode :standard
        responsive true
      end

      uploads do
        upload :cover do
          accept "image/*"
          max_entries 1
          max_file_size 5_000_000
          show_preview true
          auto_upload true
          dropzone_text "Drop image here"

          ui do
            label "Cover Image"
            icon "hero-photo"
            class "border-dashed"
            preview_class "w-32 h-32"
            extra %{rounded: true}
          end
        end
      end

      presentation do
        features :all

        theme do
          form_class "max-w-4xl"
          field_class "rounded-md"
          label_class "text-sm font-medium"
          error_class "text-red-600"
          extra %{variant: :default}
        end
      end

      hooks do
        on_init fn form, _state -> form end
        before_save fn params, _state -> params end
        after_save fn _result, state -> state end
        on_error fn _form, state -> state end
        on_cancel fn state -> state end
        on_validate fn params, _state -> params end
        on_change fn _field, _value, state -> state end

        js do
          on_init fn -> Phoenix.LiveView.JS.dispatch("form:init") end
          after_save fn _id -> Phoenix.LiveView.JS.dispatch("form:saved") end
          on_cancel fn _id -> Phoenix.LiveView.JS.dispatch("form:cancelled") end
          on_error fn _id -> Phoenix.LiveView.JS.dispatch("form:error") end
        end
      end

      submit do
        create label: "Create Post"
        update label: "Save Post"
        cancel label: "Discard"
        position :bottom

        ui do
          submit_class "bg-blue-600 text-white"
          cancel_class "bg-gray-200"
          wrapper_class "flex gap-4"
          extra %{rounded: true}
        end
      end
    end
  end

  actions do
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      prepare build(sort: [inserted_at: :desc])
    end

    read :tenant_read do
      prepare build(sort: [inserted_at: :desc])
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string do
      allow_nil? false
      public? true
    end

    attribute :content, :string do
      public? true
    end

    attribute :status, :atom do
      constraints one_of: [:draft, :published, :archived]
      default :draft
      public? true
    end

    attribute :priority, :integer do
      default 0
      public? true
    end

    attribute :featured, :boolean do
      default false
      public? true
    end

    attribute :metadata, :map do
      public? true
    end

    attribute :language, :string do
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :user, MishkaGervaz.Test.Resources.User do
      allow_nil? false
      public? true
    end
  end
end

defmodule MishkaGervaz.Test.Resources.WizardForm do
  @moduledoc """
  Test resource for the form DSL — wizard mode with steps.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :wizard_form_table
        route "/admin/wizard"
      end

      columns do
        column :title
      end
    end

    form do
      identity do
        name :wizard_form
        route "/admin/wizard"
      end

      source do
        master_check fn user -> user && user.role == :admin end

        actions do
          create {:master_create, :create}
          update {:master_update, :update}
          read {:master_get, :read}
        end
      end

      fields do
        field :title, :text, required: true
        field :content, :textarea

        field :status, :select do
          options [{:draft, "Draft"}, {:published, "Published"}]
        end

        field :priority, :number, min: 0, max: 100
        field :featured, :toggle, default: false
      end

      groups do
        group :basic do
          fields [:title, :content]
        end

        group :meta do
          fields [:status, :priority]
        end

        group :flags do
          fields [:featured]
        end
      end

      layout do
        mode :wizard
        columns 2
        navigation :sequential
        persistence :ets

        step :details do
          groups [:basic]
          action :validate_details

          on_enter fn state -> state end
          before_leave fn state -> state end
          after_leave fn state -> state end

          ui do
            label "Details"
            icon "hero-information-circle"
            description "Enter basic info"
            class "step-details"
            header_class "font-bold"
            extra %{order: 1}
          end
        end

        step :settings do
          groups [:meta]

          ui do
            label "Settings"
            icon "hero-cog"
          end
        end

        step :review do
          groups [:flags]
          summary true

          ui do
            label "Review"
            icon "hero-check-circle"
          end
        end
      end

      submit do
        create label: "Finish"
      end
    end
  end

  actions do
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      prepare build(sort: [inserted_at: :desc])
    end

    read :tenant_read do
      prepare build(sort: [inserted_at: :desc])
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string do
      allow_nil? false
      public? true
    end

    attribute :content, :string do
      public? true
    end

    attribute :status, :atom do
      constraints one_of: [:draft, :published, :archived]
      default :draft
      public? true
    end

    attribute :priority, :integer do
      default 0
      public? true
    end

    attribute :featured, :boolean do
      default false
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :user, MishkaGervaz.Test.Resources.User do
      allow_nil? false
      public? true
    end
  end
end

defmodule MishkaGervaz.Test.Resources.TabsForm do
  @moduledoc """
  Test resource for the form DSL — tabs mode with free navigation.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :tabs_form_table
        route "/admin/tabs"
      end

      columns do
        column :title
      end
    end

    form do
      identity do
        name :tabs_form
        route "/admin/tabs"
      end

      source do
        master_check fn user -> user && user.role == :admin end

        actions do
          create :create
          update :update
          read :read
        end
      end

      fields do
        field :title, :text, required: true
        field :content, :textarea

        field :status, :select do
          options [{:draft, "Draft"}, {:published, "Published"}]
        end

        field :priority, :number
        field :featured, :toggle
      end

      groups do
        group :content_group do
          fields [:title, :content]
        end

        group :settings_group do
          fields [:status, :priority, :featured]
        end
      end

      layout do
        mode :tabs
        columns 1
        navigation :free
        persistence :client_token

        step :content_tab do
          groups [:content_group]

          ui do
            label "Content"
            icon "hero-document"
          end
        end

        step :settings_tab do
          groups [:settings_group]

          ui do
            label "Settings"
          end
        end
      end
    end
  end

  actions do
    read :master_get

    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      prepare build(sort: [inserted_at: :desc])
    end

    read :tenant_read do
      prepare build(sort: [inserted_at: :desc])
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string do
      allow_nil? false
      public? true
    end

    attribute :content, :string do
      public? true
    end

    attribute :status, :atom do
      constraints one_of: [:draft, :published, :archived]
      default :draft
      public? true
    end

    attribute :priority, :integer do
      default 0
      public? true
    end

    attribute :featured, :boolean do
      default false
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :user, MishkaGervaz.Test.Resources.User do
      allow_nil? false
      public? true
    end
  end
end

defmodule MishkaGervaz.Test.Resources.MinimalForm do
  @moduledoc """
  Test resource for the form DSL — bare minimum (no groups, steps, hooks, or uploads).
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :minimal_form_table
        route "/admin/minimal-form"
      end

      columns do
        column :title
      end
    end

    form do
      fields do
        field :title, :text, required: true
      end
    end
  end

  actions do
    read :master_read
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string do
      allow_nil? false
      public? true
    end

    create_timestamp :inserted_at
  end
end

defmodule MishkaGervaz.Test.Resources.NoMasterCheckForm do
  @moduledoc """
  Test resource for the form DSL — no explicit master_check, tests default fallback.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :no_master_check_form_table
        route "/admin/no-master-check-form"
      end

      columns do
        column :title
      end
    end

    form do
      source do
        actions do
          create {:master_create, :create}
          update {:master_update, :update}
          read {:master_get, :read}
        end
      end

      fields do
        field :title, :text, required: true
      end
    end
  end

  actions do
    read :master_read
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string do
      allow_nil? false
      public? true
    end

    attribute :status, :atom do
      constraints one_of: [:draft, :published, :archived]
      default :draft
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end
end

defmodule MishkaGervaz.Test.Resources.AutoFieldsForm do
  @moduledoc """
  Test resource for auto_fields DSL — diverse attributes for auto-discovery testing.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :auto_fields_form_table
        route "/admin/auto-fields"
      end

      columns do
        column :name
      end
    end

    form do
      identity do
        name :auto_fields_form
        route "/admin/auto-fields"
      end

      fields do
        field :name, :text, required: true

        auto_fields do
          except [:id, :internal_only]
          position :end

          defaults required: false, visible: true, readonly: false

          ui_defaults boolean_widget: :checkbox,
                      textarea_threshold: 255,
                      number_step: 1,
                      select_prompt: "Select...",
                      datetime_format: :medium

          override :age, type: :range, required: true

          override :bio do
            ui do
              label "Biography"
              rows 8
            end
          end
        end
      end
    end
  end

  actions do
    read :master_read
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]
  end

  attributes do
    uuid_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? true
    end

    attribute :age, :integer do
      public? true
    end

    attribute :active, :boolean do
      default false
      public? true
    end

    attribute :bio, :string do
      public? true
    end

    attribute :settings, :map do
      public? true
    end

    attribute :birthday, :date do
      public? true
    end

    attribute :status, :atom do
      constraints one_of: [:active, :inactive]
      public? true
    end

    attribute :internal_only, :string do
      public? false
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end
end

defmodule MishkaGervaz.Test.Resources.StringListForm do
  @moduledoc """
  Test resource for string_list field type and auto-type detection.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :string_list_form_table
        route "/admin/string-list"
      end

      columns do
        column :title
      end
    end

    form do
      identity do
        name :string_list_form
        route "/admin/string-list"
      end

      source do
        master_check fn user -> user && user.role == :admin end

        actions do
          create {:master_create, :create}
          update {:master_update, :update}
          read {:master_get, :read}
        end
      end

      fields do
        field :title, :text, required: true

        field :tags, :string_list do
          add_label "+ Add Tag"
          remove_label "Remove"

          ui do
            label "Tags"
            placeholder "Enter a tag"
          end
        end

        field :origins do
          add_label fn -> "Add Origin" end

          ui do
            label "Origins"
            placeholder "https://example.com"
          end
        end
      end

      groups do
        group :main do
          fields [:title, :tags, :origins]

          ui do
            label "Main"
          end
        end
      end

      submit do
        create label: "Create"
      end
    end
  end

  actions do
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      prepare build(sort: [inserted_at: :desc])
    end

    read :tenant_read do
      prepare build(sort: [inserted_at: :desc])
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string do
      allow_nil? false
      public? true
    end

    attribute :tags, {:array, :string} do
      default []
      public? true
    end

    attribute :origins, {:array, :string} do
      default []
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end
end

defmodule MishkaGervaz.Test.Resources.UploadFieldForm do
  @moduledoc """
  Test resource for the upload field type — inline upload positioning.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :upload_field_form_table
        route "/admin/upload-field"
      end

      columns do
        column :title
      end
    end

    form do
      identity do
        name :upload_field_form
        route "/admin/upload-field"
      end

      source do
        master_check fn user -> user && user.role == :admin end

        actions do
          create {:master_create, :create}
          update {:master_update, :update}
          read {:master_get, :read}
        end
      end

      fields do
        field :title, :text, required: true
        field :cover, :upload
        field :content, :textarea
      end

      groups do
        group :main do
          fields [:title, :cover, :content]

          ui do
            label "Main"
          end
        end
      end

      uploads do
        upload :cover do
          accept "image/*"
          max_entries 1
          max_file_size 5_000_000
        end
      end

      submit do
        create label: "Create"
      end
    end
  end

  actions do
    read :master_read
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string do
      allow_nil? false
      public? true
    end

    attribute :content, :string do
      public? true
    end

    create_timestamp :inserted_at
  end
end

defmodule MishkaGervaz.Test.Resources.ConstrainedMapForm do
  @moduledoc false
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :constrained_map_form_table
        route "/admin/constrained-map"
      end

      columns do
        column :title
      end
    end

    form do
      identity do
        name :constrained_map_form
        route "/admin/constrained-map"
      end

      source do
        master_check fn user -> user && user.role == :admin end

        actions do
          create {:master_create, :create}
          update {:master_update, :update}
          read {:master_get, :read}
        end
      end

      fields do
        field :title, :text, required: true

        field :slots, :nested do
          ui do
            label "Slots"
            add_label "+ Add Slot"
            remove_label "Remove"
          end

          nested_field :name do
            required true

            ui do
              label "Name"
              placeholder "Slot name"
            end
          end

          nested_field :opts, :json do
            ui do
              label "Options"
              placeholder ~s({"key": "value"})
            end
          end
        end

        # A list of maps with declared keys as a field in its own right, rather than as a sub-field
        # of a nested row.
        field :links, :key_list do
          options [
            [name: :platform, type: :text, placeholder: "e.g. github"],
            [name: :url, type: :text, placeholder: "https://…"]
          ]

          row_label :platform

          ui do
            label "Links"
            add_label "+ Add Link"
            remove_label "Drop"
          end
        end

        # DECLARED NOWHERE, so every sub-field below comes from the column's constraint and from
        # nothing else — which is the only way to test what the inference does with each type.
        field :readings do
          ui do
            label "Readings"
          end
        end

        # And a single map with declared keys, the same way.
        field :settings, :key_map do
          options [
            [name: :theme, type: :text, label: "Theme"],
            [name: :compact, type: :toggle, label: "Compact"],
            [name: :defaults, type: :json, label: "Defaults", placeholder: ~s({"size": "md"})]
          ]

          ui do
            label "Settings"
          end
        end
      end

      groups do
        group :main do
          fields [:title, :slots, :links, :settings, :readings]

          ui do
            label "Main"
          end
        end
      end

      submit do
        create label: "Create"
      end
    end
  end

  actions do
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      prepare build(sort: [inserted_at: :desc])
    end

    read :tenant_read do
      prepare build(sort: [inserted_at: :desc])
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string do
      allow_nil? false
      public? true
    end

    attribute :slots, {:array, :map} do
      default []
      public? true

      constraints items: [
                    fields: [
                      name: [
                        type: :string,
                        allow_nil?: false
                      ],
                      opts: [
                        type: :map,
                        allow_nil?: true
                      ]
                    ]
                  ]
    end

    attribute :links, {:array, :map} do
      default []
      public? true
    end

    attribute :settings, :map do
      default %{}
      public? true
    end

    attribute :readings, {:array, :map} do
      default []
      public? true

      constraints items: [
                    fields: [
                      label: [type: :string],
                      count: [type: :integer],
                      ratio: [type: :float],
                      active: [type: :boolean],
                      taken_on: [type: :date],
                      extra: [type: :map]
                    ]
                  ]
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end
end

defmodule MishkaGervaz.Test.Resources.AutoNestedFieldsForm do
  @moduledoc """
  Test resource for auto_fields option — override specific sub-fields
  while keeping all auto-detected ones.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :auto_fields_table
        route "/admin/auto-nested"
      end

      columns do
        column :title
      end
    end

    form do
      identity do
        name :auto_fields_form
        route "/admin/auto-nested"
      end

      source do
        master_check fn user -> user && user.role == :admin end

        actions do
          create {:master_create, :create}
          update {:master_update, :update}
          read {:master_get, :read}
        end
      end

      fields do
        field :title, :text, required: true

        # auto_fields true: override :name only, keep :value, :count, :active
        field :items, :nested do
          auto_fields(true)

          ui do
            label "Items"
            add_label "+ Add Item"
          end

          nested_field :name do
            ui do
              label "Custom Item Name"
              placeholder "Enter name..."
            end
          end
        end

        # auto_fields true on single embed: override :street only, keep :city and :zip
        field :address, :nested do
          auto_fields(true)

          ui do
            label "Address"
          end

          nested_field :street, :textarea do
            ui do
              label "Full Street Address"
              placeholder "123 Main St, Apt 4"
              rows 3
              span 2
            end
          end
        end

        # auto_fields true with position overrides
        field :positioned_items, :nested do
          auto_fields(true)

          ui do
            label "Positioned Items"
          end

          nested_field :name do
            position :last

            ui do
              label "Name (Last)"
            end
          end

          nested_field :active do
            position :first

            ui do
              label "Active (First)"
            end
          end
        end

        # auto_fields true with integer position
        field :integer_pos_items, :nested do
          auto_fields(true)

          nested_field :count do
            position 0

            ui do
              label "Count (pos 0)"
            end
          end

          nested_field :active do
            position 1

            ui do
              label "Active (pos 1)"
            end
          end
        end

        # auto_fields true with {:before, :field} and {:after, :field}
        field :relative_pos_items, :nested do
          auto_fields(true)

          nested_field :active do
            position {:before, :value}

            ui do
              label "Active (before value)"
            end
          end

          nested_field :count do
            position {:after, :name}

            ui do
              label "Count (after name)"
            end
          end
        end

        # auto_fields false (default): override :name only, others excluded
        field :notes, :nested do
          ui do
            label "Notes"
            add_label "+ Add Note"
          end

          nested_field :name do
            ui do
              label "Note Title"
            end
          end
        end
      end

      groups do
        group :main do
          fields [
            :title,
            :items,
            :address,
            :positioned_items,
            :integer_pos_items,
            :relative_pos_items,
            :notes
          ]

          ui do
            label "Main"
          end
        end
      end

      submit do
        create label: "Create"
      end
    end
  end

  actions do
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      prepare build(sort: [inserted_at: :desc])
    end

    read :tenant_read do
      prepare build(sort: [inserted_at: :desc])
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string, allow_nil?: false, public?: true

    attribute :items, {:array, MishkaGervaz.Test.Resources.TestEmbed} do
      default []
      public? true
    end

    attribute :address, MishkaGervaz.Test.Resources.SingleEmbed, public?: true

    attribute :positioned_items, {:array, MishkaGervaz.Test.Resources.TestEmbed} do
      default []
      public? true
    end

    attribute :integer_pos_items, {:array, MishkaGervaz.Test.Resources.TestEmbed} do
      default []
      public? true
    end

    attribute :relative_pos_items, {:array, MishkaGervaz.Test.Resources.TestEmbed} do
      default []
      public? true
    end

    attribute :notes, {:array, MishkaGervaz.Test.Resources.TestEmbed} do
      default []
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end
end

defmodule MishkaGervaz.Test.Resources.SubmitOptionsForm do
  @moduledoc """
  Test resource for per-button submit options: disabled, restricted, visible.
  Uses both inline and block syntax.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    form do
      identity do
        name :submit_options_form
        route "/admin/submit-options"
      end

      fields do
        field :title, :text
      end

      groups do
        group :main do
          fields [:title]

          ui do
            label "Main"
          end
        end
      end

      submit do
        create label: "Create Item",
               loading_label: "Creating the item…",
               disabled: false,
               restricted: true

        update do
          label "Save Item"
          loading_label(fn -> "Saving the item…" end)
          disabled fn _state -> false end
          restricted fn _state -> false end
          visible fn _state -> true end
        end

        cancel label: "Go Back", visible: false

        position :top
      end
    end
  end

  actions do
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
    create_timestamp :inserted_at
    update_timestamp :updated_at
  end
end

defmodule MishkaGervaz.Test.Resources.NoButtonsForm do
  @moduledoc """
  Test resource with empty submit block — no buttons should render.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    form do
      identity do
        name :no_buttons_form
        route "/admin/no-buttons"
      end

      fields do
        field :title, :text
      end

      groups do
        group :main do
          fields [:title]

          ui do
            label "Main"
          end
        end
      end

      submit do
        position :bottom
      end
    end
  end

  actions do
    read :master_get
    create :master_create, accept: :*
    update :master_update, accept: :*

    defaults [:read, :destroy, create: :*, update: :*]
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
    create_timestamp :inserted_at
    update_timestamp :updated_at
  end
end

defmodule MishkaGervaz.Test.Resources.PasswordForm do
  @moduledoc """
  Test resource for the password field type.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :password_form_table
        route "/admin/password"
      end

      columns do
        column :email
      end
    end

    form do
      identity do
        name :password_form
        route "/admin/password"
      end

      source do
        master_check fn user -> user && user.role == :admin end

        actions do
          create {:master_create, :create}
          update {:master_update, :update}
          read {:master_get, :read}
        end
      end

      fields do
        field :email, :text, required: true

        field :password, :password do
          virtual true

          ui do
            label "Password"
            placeholder "Enter password"
            autocomplete "new-password"
          end
        end

        field :password_confirmation, :password do
          virtual true

          ui do
            label "Confirm Password"
            placeholder "Re-enter password"
            autocomplete "new-password"
          end
        end
      end

      groups do
        group :credentials do
          fields [:email, :password, :password_confirmation]

          ui do
            label "Credentials"
            columns 2
          end
        end
      end

      submit do
        create label: "Create Account"
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      prepare build(sort: [inserted_at: :desc])
    end

    read :master_get do
      get? true
    end

    create :master_create do
      accept [:email]

      argument :password, :string do
        allow_nil? true
        sensitive? true
      end

      argument :password_confirmation, :string do
        allow_nil? true
        sensitive? true
      end
    end

    update :master_update do
      accept [:email]

      argument :password, :string do
        allow_nil? true
        sensitive? true
      end

      argument :password_confirmation, :string do
        allow_nil? true
        sensitive? true
      end
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :email, :string do
      allow_nil? false
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end
end

defmodule MishkaGervaz.Test.Resources.SourceConnection do
  @moduledoc """
  One create form for every source: the page opens it with the source in `defaults`, and the
  `:settings` key map draws that source's keys, which each source supplies as data.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :source_connection
        route "/admin/source-connections"
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      fields do
        field :settings, :key_map do
          options fn state ->
            MishkaGervaz.Test.Resources.SourceConnection.source_keys(state.defaults)
          end
        end
      end
    end
  end

  @doc false
  def source_keys(%{source: "wordpress"}),
    do: [
      [name: :url, type: :text, label: "Site URL", required: true],
      [name: :username, type: :text, label: "Username"],
      [name: :app_password, type: :password, label: "Application password", required: true]
    ]

  def source_keys(%{source: "ghost"}),
    do: [
      [name: :api_url, type: :text, label: "API URL", required: true],
      [name: :admin_api_key, type: :password, label: "Admin API key"]
    ]

  def source_keys(_defaults), do: []

  attributes do
    uuid_primary_key :id
    attribute :source, :string, public?: true
    attribute :settings, :map, default: %{}, public?: true
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:source, :settings]
    end

    update :update do
      primary? true
      accept [:source, :settings]
    end
  end
end

defmodule MishkaGervaz.Test.Resources.HookedEntry do
  @moduledoc """
  A form whose server hooks run on a save: `before_save` returns the params as a bare map, with the
  title in capitals, `after_save` tells the test process which record was saved, and `on_error`
  tells it the save failed and adds a message of its own to the form.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :hooked_entry
        route "/admin/hooked-entries"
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
      end

      hooks do
        before_save fn %{"form" => form} = params, _state ->
          Map.put(params, "form", Map.update(form, "title", nil, &String.upcase/1))
        end

        after_save fn record, state ->
          send(self(), {:after_save_hook, record.title})
          state
        end

        on_error fn form, state ->
          send(self(), {:on_error_hook, form.source.type})
          %{state | form_errors: state.form_errors ++ ["Checked by the hook."]}
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:title]
    end

    update :update do
      primary? true
      accept [:title]
    end
  end
end

defmodule MishkaGervaz.Test.Resources.HaltedEntry do
  @moduledoc """
  A form whose `before_save` refuses some saves: a title starting with "stale" is halted with a
  sentence for the author, a title of "refuse" with a reason that is not one.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :halted_entry
        route "/admin/halted-entries"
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
      end

      hooks do
        before_save fn
          %{"form" => %{"title" => "stale" <> _}}, _state ->
            {:halt, "This entry changed in another tab. Reload to see it."}

          %{"form" => %{"title" => "refuse"}}, _state ->
            {:halt, :refused}

          params, _state ->
            params
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:title]
    end

    update :update do
      primary? true
      accept [:title]
    end
  end
end

defmodule MishkaGervaz.Test.Resources.PricedEntry do
  @moduledoc """
  A form with `:number` fields for `Decimal` values: the `:amount` attribute and the `:fee`
  argument, which the actions save as `:fee_paid`.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :priced_entry
        route "/admin/priced-entries"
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

        field :amount, :number do
          ui do
            label "Amount"
          end
        end

        field :fee, :number do
          virtual true
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
    attribute :amount, :decimal, public?: true
    attribute :fee_paid, :decimal, public?: true
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:title, :amount]
      argument :fee, :decimal, allow_nil?: true
      change set_attribute(:fee_paid, arg(:fee))
    end

    update :update do
      primary? true
      require_atomic? false
      accept [:title, :amount]
      argument :fee, :decimal, allow_nil?: true
      change set_attribute(:fee_paid, arg(:fee))
    end
  end
end

defmodule MishkaGervaz.Test.Resources.WebhookEntry do
  @moduledoc """
  A form with `:multi_select` fields: `:event_types` for an `{:array, :string}` attribute, `:kinds`
  for an `{:array, :atom}` attribute and `:channels` for an `{:array, :string}` argument, which the
  actions save as `:channels_saved`.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :webhook_entry
        route "/admin/webhook-entries"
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

        field :event_types, :multi_select do
          options [
            {"Order paid", "order.paid"},
            {"Order refunded", "order.refunded"},
            {"Dispute opened", "dispute.opened"}
          ]
        end

        field :kinds, :multi_select do
          options [{"Refund", :refund}, {"Dispute", :dispute}, {"Payout", :payout}]
        end

        field :channels, :multi_select do
          virtual true
          options [{"Email", "email"}, {"Slack", "slack"}, {"SMS", "sms"}]
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
    attribute :event_types, {:array, :string}, public?: true, default: []

    attribute :kinds, {:array, :atom},
      public?: true,
      default: [],
      constraints: [items: [one_of: [:refund, :dispute, :payout]]]

    attribute :channels_saved, {:array, :string}, public?: true, default: []
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:title, :event_types, :kinds]
      argument :channels, {:array, :string}, allow_nil?: true
      change set_attribute(:channels_saved, arg(:channels))
    end

    update :update do
      primary? true
      require_atomic? false
      accept [:title, :event_types, :kinds]
      argument :channels, {:array, :string}, allow_nil?: true
      change set_attribute(:channels_saved, arg(:channels))
    end
  end
end

defmodule MishkaGervaz.Test.Resources.DescriptorEntry do
  @moduledoc """
  A form of two text fields, `:name` and `:statement_descriptor`, for a resource whose `:owner`
  only a mount's `defaults` can give, since the form draws no field for it.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :descriptor_entry
        route "/admin/descriptor-entries"
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      fields do
        field :name, :text
        field :statement_descriptor, :text
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :name, :string, allow_nil?: false, public?: true
    attribute :statement_descriptor, :string, public?: true
    attribute :owner, :string, public?: true
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:name, :statement_descriptor, :owner]
    end

    update :update do
      primary? true
      accept [:name, :statement_descriptor, :owner]
    end
  end
end

defmodule MishkaGervaz.Test.Resources.CountedEntry do
  @moduledoc """
  A form whose update asks for `:units`, an argument it needs and a record does not hold, so the field is
  empty when the form opens.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :counted_entry
        route "/admin/counted-entries"
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      fields do
        field :name, :text

        field :units, :number do
          virtual true
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :name, :string, allow_nil?: false, public?: true
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:name]
    end

    update :update do
      primary? true
      accept [:name]
      argument :units, :integer, allow_nil?: false, constraints: [min: 0]
    end
  end
end

defmodule MishkaGervaz.Test.Resources.DefaultedEntry do
  @moduledoc """
  A form whose `:title` and `:status` fields declare the value a create form starts with.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :defaulted_entry
        route "/admin/defaulted-entries"
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      fields do
        field :title, :text, default: "Untitled"

        field :status, :select do
          options [{"Draft", "draft"}, {"Published", "published"}]
          default "published"
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, public?: true
    attribute :status, :string, public?: true
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:title, :status]
    end

    update :update do
      primary? true
      accept [:title, :status]
    end
  end
end

defmodule MishkaGervaz.Test.Resources.ColoredEntry do
  @moduledoc """
  A form whose `:color` field is a custom field type module.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    form do
      identity do
        name :colored_entry
        route "/admin/colored-entries"
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      fields do
        field :color, MishkaGervaz.Test.ColorFieldType
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :color, :string, public?: true
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]
  end
end

defmodule MishkaGervaz.Test.Resources.RestrictedEntry do
  @moduledoc """
  A form whose `:note` field is `restricted fn state -> … end`: restricted for every user but an
  editor.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :restricted_entry
        route "/admin/restricted-entries"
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

        field :note, :text do
          restricted fn state -> state.current_user[:role] != :editor end
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, public?: true
    attribute :note, :string, public?: true
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:title, :note]
    end

    update :update do
      primary? true
      accept [:title, :note]
    end
  end
end

defmodule MishkaGervaz.Test.Resources.ScheduledEntry do
  @moduledoc """
  A form whose `:publish_at` time may not be in the past, offered every 15 minutes in a calendar
  whose weeks start on Sunday, whose `:due_on` day lies within a fixed ten days, whose
  `:starts_on` may not be before 2024-01-10 on a new record only, and whose `:remind_at` is a time
  of day offered every 30 minutes.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :scheduled_entry
        route "/admin/scheduled-entries"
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

        field :publish_at, :datetime do
          min fn -> DateTime.utc_now() end

          ui do
            step 15
            first_day_of_week(:sunday)
          end
        end

        field :due_on, :date do
          min ~D[2024-01-10]
          max ~D[2024-01-20]
        end

        field :starts_on, :date do
          min fn
            %{mode: :create} -> ~D[2024-01-10]
            _state -> nil
          end
        end

        field :remind_at, :time do
          ui do
            step 30
          end
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, public?: true
    attribute :publish_at, :utc_datetime, public?: true
    attribute :due_on, :date, public?: true
    attribute :starts_on, :date, public?: true
    attribute :remind_at, :time, public?: true
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:title, :publish_at, :due_on, :starts_on, :remind_at]
    end

    update :update do
      primary? true
      accept [:title, :publish_at, :due_on, :starts_on, :remind_at]
    end
  end
end

defmodule MishkaGervaz.Test.Resources.LengthEntry do
  @moduledoc """
  A form whose `:title` takes its attribute's `max_length` as its `maxlength`, whose `:code` names
  its own, and whose `:summary` spans two columns, for the drawn attributes of a field.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :length_entry
        route "/admin/length-entries"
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

        field :code, :text do
          max_length(8)
        end

        field :summary, :textarea do
          ui do
            span 2
          end
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, public?: true, constraints: [max_length: 120]
    attribute :code, :string, public?: true, constraints: [max_length: 24]
    attribute :summary, :string, public?: true
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:title, :code, :summary],
      update: [:title, :code, :summary]
    ]
  end
end

defmodule MishkaGervaz.Test.Resources.WideEntry do
  @moduledoc """
  A two-column form whose `:summary` spans both columns, beside `LengthEntry`'s one column, for
  the span a field takes in the grid it is drawn in.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :wide_entry
        route "/admin/wide-entries"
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

        field :summary, :textarea do
          ui do
            span 2
          end
        end
      end

      layout do
        columns 2
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, public?: true
    attribute :summary, :string, public?: true
  end

  actions do
    defaults [:read, :destroy, create: [:title, :summary], update: [:title, :summary]]
  end
end

defmodule MishkaGervaz.Test.Resources.LiveCheckEntry do
  @moduledoc """
  A form whose `:code` shows its own error as it is typed (`live_errors true`) while `:title`,
  required, waits for the first save, for the errors a create form shows before it is saved.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :live_check_entry
        route "/admin/live-check-entries"
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      fields do
        field :title, :text do
          required true
        end

        field :code, :text do
          live_errors true
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, public?: true, allow_nil?: false
    attribute :code, :string, public?: true, constraints: [match: ~r/\A[A-Z]{3}\z/]
  end

  actions do
    defaults [:read, :destroy, create: [:title, :code], update: [:title, :code]]
  end
end

defmodule MishkaGervaz.Test.Resources.ChangedBackEntry do
  @moduledoc """
  A form for a change put back: `:title`, a text field, `:plan`, a required select over an atom
  that draws no empty choice, so a create form shows its first option, Basic, while it holds
  nothing, and `:tags`, a `:multi_select` over `{:array, :atom}`.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :changed_back_entry
        route "/admin/changed-back-entries"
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

        field :plan, :select do
          required true
          options [{"Basic", :basic}, {"Pro", :pro}]
        end

        field :tags, :multi_select do
          options [{"New", :new}, {"Sale", :sale}]
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, public?: true
    attribute :plan, :atom, public?: true, constraints: [one_of: [:basic, :pro]]

    attribute :tags, {:array, :atom},
      public?: true,
      default: [],
      constraints: [items: [one_of: [:new, :sale]]]
  end

  actions do
    defaults [:read, :destroy, create: [:title, :plan, :tags], update: [:title, :plan, :tags]]
  end
end

defmodule MishkaGervaz.Test.Resources.SearchSelectEntry do
  @moduledoc """
  A form of two `:select` fields in `:search` mode over their own options: `:country`, 43
  `{name, code}` options from a function of the mount's `defaults`, not required, and the required
  `:currency`, bare codes in a list with `page_size 5`, and `:amounts`, a key list whose
  `:currency` key is a search picker of the same codes, 4 a page, `:settings`, a key map whose
  `:region` key is a search picker, and `:market`, four bare regions led by an `include_nil`
  choice.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  @countries for n <- 1..40,
                 do: {"Country #{String.pad_leading(to_string(n), 2, "0")}", "C#{n}"}

  @doc "The 43 `{name, code}` options a mount hands the Country field in its `defaults`."
  def countries, do: [{"Germany", "DE"}, {"Sweden", "SE"}, {"Iceland", "IS"} | @countries]

  mishka_gervaz do
    form do
      identity do
        name :search_select_entry
        route "/admin/search-select-entries"
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      fields do
        field :name, :text

        field :country, :select do
          mode :search
          options fn state -> Map.get(state.defaults || %{}, :countries, []) end

          ui do
            empty_text "No country matches that"
          end
        end

        field :currency, :select do
          mode :search
          required true
          page_size 5
          options ~w(USD EUR GBP JPY CHF SEK NOK DKK)
        end

        field :amounts, :key_list do
          options [
            [
              name: :currency,
              type: :select,
              mode: :search,
              page_size: 4,
              options: ~w(USD EUR GBP JPY CHF SEK NOK DKK)
            ],
            [name: :amount, type: :number]
          ]
        end

        field :settings, :key_map do
          options [[name: :region, type: :select, mode: :search, options: ~w(North South East)]]
        end

        field :market, :select do
          mode :search
          include_nil "Every market"
          options ~w(North South East West)
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :name, :string, public?: true
    attribute :country, :string, public?: true
    attribute :currency, :string, public?: true
    attribute :amounts, {:array, :map}, public?: true, default: []
    attribute :settings, :map, public?: true
    attribute :market, :string, public?: true
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:name, :country, :currency, :amounts, :settings, :market],
      update: [:name, :country, :currency, :amounts, :settings, :market]
    ]
  end
end

defmodule MishkaGervaz.Test.Resources.RuleRowsEntry do
  @moduledoc """
  A form whose `:rules` rows each pick an `op` and, when the op takes one, a required `value`: the
  `value` sub-field is drawn only in a row whose `op` is not "empty".
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    form do
      identity do
        name :rule_rows_entry
        route "/admin/rule-rows-entries"
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      fields do
        field :rules, :nested do
          nested_field :op, :select do
            options [{"is equal to", "eq"}, {"is empty", "empty"}]

            ui do
              label "Is"
            end
          end

          nested_field :value, :text do
            required true
            visible fn row -> row["op"] != "empty" end

            ui do
              label "Compared with"
            end
          end
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :rules, {:array, :map}, public?: true, default: []
  end

  actions do
    defaults [:read, :destroy, create: [:rules], update: [:rules]]
  end
end
