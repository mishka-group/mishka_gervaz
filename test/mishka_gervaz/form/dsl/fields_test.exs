defmodule MishkaGervaz.Form.DSL.FieldsTest do
  @moduledoc """
  Tests for the form fields DSL section.
  """
  use ExUnit.Case, async: true

  alias MishkaGervaz.Resource.Info.Form, as: FormInfo

  alias MishkaGervaz.Test.Resources.{
    FormPost,
    WizardForm,
    MinimalForm
  }

  describe "options a form never reads" do
    test "are not offered on a field or an auto_fields override" do
      unread = [:apply, :format, :render, :options_source, :array_fields]

      field_options = Keyword.keys(MishkaGervaz.Form.Entities.Field.opt_schema())
      override_options = Keyword.keys(MishkaGervaz.Form.Entities.AutoFields.Override.opt_schema())

      assert Enum.filter(unread, &(&1 in field_options)) == []
      assert Enum.filter(unread, &(&1 in override_options)) == []
    end
  end

  describe "field count" do
    test "FormPost has 8 fields" do
      fields = FormInfo.fields(FormPost)
      assert length(fields) == 8
    end

    test "MinimalForm has 1 field" do
      fields = FormInfo.fields(MinimalForm)
      assert length(fields) == 1
    end

    test "WizardForm has 5 fields" do
      fields = FormInfo.fields(WizardForm)
      assert length(fields) == 5
    end
  end

  describe "field lookup by name" do
    test "field/2 returns field map" do
      field = FormInfo.field(FormPost, :title)
      assert field != nil
      assert field.name == :title
    end

    test "field/2 returns nil for non-existent field" do
      assert FormInfo.field(FormPost, :non_existent) == nil
    end
  end

  describe "field types" do
    test "title is :text" do
      field = FormInfo.field(FormPost, :title)
      assert field.type == :text
    end

    test "content is :textarea" do
      field = FormInfo.field(FormPost, :content)
      assert field.type == :textarea
    end

    test "status is :select" do
      field = FormInfo.field(FormPost, :status)
      assert field.type == :select
    end

    test "priority is :number" do
      field = FormInfo.field(FormPost, :priority)
      assert field.type == :number
    end

    test "featured is :toggle" do
      field = FormInfo.field(FormPost, :featured)
      assert field.type == :toggle
    end

    test "metadata is :json" do
      field = FormInfo.field(FormPost, :metadata)
      assert field.type == :json
    end

    test "a :json field keeps the value it draws as a blank box" do
      assert FormInfo.field(FormPost, :metadata).empty == %{}
      assert FormInfo.field(FormPost, :title).empty == nil
    end

    test "language is :combobox" do
      field = FormInfo.field(FormPost, :language)
      assert field.type == :combobox
    end
  end

  describe "combobox field" do
    test "has options list" do
      field = FormInfo.field(FormPost, :language)
      assert field.options == [{"English", "en"}, {"Persian", "fa"}, {"Arabic", "ar"}]
    end

    test "has type_module resolved" do
      field = FormInfo.field(FormPost, :language)
      assert field.type_module == MishkaGervaz.Form.Types.Field.Combobox
    end

    test "has UI label" do
      field = FormInfo.field(FormPost, :language)
      assert field.ui.label == "Language"
    end

    test "has UI placeholder" do
      field = FormInfo.field(FormPost, :language)
      assert field.ui.placeholder == "Type or select language..."
    end
  end

  describe "field options" do
    test "required field" do
      field = FormInfo.field(FormPost, :title)
      assert field.required == true
    end

    test "default value" do
      field = FormInfo.field(FormPost, :status)
      assert field.default == :draft
    end

    test "min and max" do
      field = FormInfo.field(FormPost, :priority)
      assert field.min == 0
      assert field.max == 100
    end

    test "position" do
      field = FormInfo.field(FormPost, :title)
      assert field.position == :first
    end

    test "include_nil" do
      field = FormInfo.field(FormPost, :status)
      assert field.include_nil == "-- Select --"
    end

    test "options list" do
      field = FormInfo.field(FormPost, :status)

      assert field.options == [
               {:draft, "Draft"},
               {:published, "Published"},
               {:archived, "Archived"}
             ]
    end
  end

  describe "field UI" do
    test "label" do
      field = FormInfo.field(FormPost, :title)
      assert field.ui.label == "Post Title"
    end

    test "placeholder" do
      field = FormInfo.field(FormPost, :title)
      assert field.ui.placeholder == "Enter title..."
    end

    test "description" do
      field = FormInfo.field(FormPost, :title)
      assert field.ui.description == "Main title"
    end

    test "icon" do
      field = FormInfo.field(FormPost, :title)
      assert field.ui.icon == "hero-document-text"
    end

    test "class" do
      field = FormInfo.field(FormPost, :title)
      assert field.ui.class == "font-bold"
    end

    test "span" do
      field = FormInfo.field(FormPost, :title)
      assert field.ui.span == 2
    end

    test "debounce" do
      field = FormInfo.field(FormPost, :title)
      assert field.ui.debounce == 300
    end

    test "rows" do
      field = FormInfo.field(FormPost, :content)
      assert field.ui.rows == 10
    end

    test "step (number increment)" do
      field = FormInfo.field(FormPost, :priority)
      assert field.ui.step == 1
    end
  end

  describe "field_order accessor" do
    test "field_order returns list of atom names" do
      order = FormInfo.field_order(FormPost)
      assert is_list(order)
      assert :title in order
      assert :content in order
    end

    test "title appears first due to position: :first" do
      order = FormInfo.field_order(FormPost)
      assert hd(order) == :title
    end
  end

  describe "field default values" do
    test "source defaults to field name" do
      field = FormInfo.field(FormPost, :title)
      assert field.source == :title
    end

    test "visible defaults to true" do
      field = FormInfo.field(FormPost, :content)
      assert field.visible == true
    end

    test "readonly defaults to false" do
      field = FormInfo.field(FormPost, :content)
      assert field.readonly == false
    end

    test "virtual defaults to false" do
      field = FormInfo.field(FormPost, :title)
      assert field.virtual == false
    end

    test "show_on defaults to nil" do
      field = FormInfo.field(FormPost, :title)
      assert field.show_on == nil
    end

    test "depends_on defaults to nil" do
      field = FormInfo.field(FormPost, :title)
      assert field.depends_on == nil
    end

    test "source defaults to name for content field" do
      field = FormInfo.field(FormPost, :content)
      assert field.source == :content
    end
  end

  describe "field UI nil defaults" do
    test "wrapper_class defaults to nil" do
      field = FormInfo.field(FormPost, :title)
      assert field.ui.wrapper_class == nil
    end

    test "autocomplete defaults to nil" do
      field = FormInfo.field(FormPost, :title)
      assert field.ui.autocomplete == nil
    end

    test "extra defaults to empty map" do
      field = FormInfo.field(FormPost, :title)
      assert field.ui.extra == %{}
    end
  end

  describe "relation field with load_action tuple" do
    test "load_action accepts {master, tenant} tuple" do
      field = FormInfo.field(FormPost, :user_id)
      assert field.load_action == {:master_read, :tenant_read}
    end

    test "relation field type is :relation" do
      field = FormInfo.field(FormPost, :user_id)
      assert field.type == :relation
    end

    test "relation field has display_field" do
      field = FormInfo.field(FormPost, :user_id)
      assert field.display_field == :email
    end

    test "relation field has search_field" do
      field = FormInfo.field(FormPost, :user_id)
      assert field.search_field == :email
    end

    test "relation field has mode :search" do
      field = FormInfo.field(FormPost, :user_id)
      assert field.mode == :search
    end

    test "relation field resource auto-resolved from belongs_to" do
      field = FormInfo.field(FormPost, :user_id)
      assert field.resource == MishkaGervaz.Test.Resources.User
    end
  end

  describe "inline shorthand syntax" do
    test "WizardForm fields use inline syntax correctly" do
      field = FormInfo.field(WizardForm, :title)
      assert field.type == :text
      assert field.required == true
    end

    test "WizardForm toggle field has default" do
      field = FormInfo.field(WizardForm, :featured)
      assert field.type == :toggle
      assert field.default == false
    end

    test "WizardForm number field has min/max" do
      field = FormInfo.field(WizardForm, :priority)
      assert field.type == :number
      assert field.min == 0
      assert field.max == 100
    end
  end

  describe "Field.Preload entity (direct API)" do
    alias MishkaGervaz.Form.Entities.Field.Preload

    test "opt_schema declares always / master / tenant keys with default []" do
      schema = Preload.opt_schema()

      for key <- [:always, :master, :tenant] do
        config = Keyword.fetch!(schema, key)
        assert Keyword.get(config, :default) == [], "#{key} default should be []"

        assert Keyword.get(config, :type) == {:list, {:or, [:atom, {:tuple, [:atom, :atom]}]}},
               "#{key} should accept atoms or {source, alias} tuples"
      end
    end

    test "default struct has every list empty" do
      preload = %Preload{}
      assert preload.always == []
      assert preload.master == []
      assert preload.tenant == []
    end

    test "transform/1 returns {:ok, struct} for the struct shape" do
      preload = %Preload{always: [:role], master: [:permissions], tenant: []}
      assert {:ok, ^preload} = Preload.transform(preload)
    end

    test "transform/1 preserves atom and tuple entries verbatim" do
      preload = %Preload{
        always: [:role, {:role_assoc, :role}],
        master: [{:permissions, :perms}]
      }

      assert {:ok, returned} = Preload.transform(preload)
      assert returned.always == [:role, {:role_assoc, :role}]
      assert returned.master == [{:permissions, :perms}]
      assert returned.tenant == []
    end

    test "transform/1 is a passthrough for non-struct inputs" do
      assert Preload.transform(:not_a_preload) == {:ok, :not_a_preload}
      assert Preload.transform(%{always: [:foo]}) == {:ok, %{always: [:foo]}}
    end
  end
end
