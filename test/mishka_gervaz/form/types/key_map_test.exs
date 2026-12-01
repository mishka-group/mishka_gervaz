defmodule MishkaGervaz.Form.Types.KeyMapTest do
  @moduledoc """
  A map whose keys are known, and the coercion that makes a nested sub-field's value the type it was
  declared as.

  `:json` stays the right field for a shape nobody can predict. This is for the many constrained-map
  columns whose keys are declared and few — and for the bug that came with them: a browser sends
  every input as a string, a top-level field is cast by Ash, and a nested field on a bare `:map`
  column is cast by nothing at all. A `:checkbox` sub-field stored `"true"`, and every reader that
  asked `== true` — as anything reading a boolean should — said no.
  """
  use ExUnit.Case, async: true

  alias MishkaGervaz.Form.Types.Field.KeyMap
  alias MishkaGervaz.Form.Types.Field.Nested

  defp declared do
    [
      [name: :required, type: :toggle, label: "Required"],
      [name: :default, type: :text],
      [name: :doc, type: :text]
    ]
  end

  describe "keys/1" do
    test "reads the declaration off options, where a select already keeps its list" do
      assert [%{name: :required, type: :toggle}, %{name: :default}, %{name: :doc}] =
               KeyMap.keys(%{options: declared()})
    end

    test "defaults a key with no type to text, and drops one with no name" do
      assert [%{name: :doc, type: :text}] = KeyMap.keys(%{options: [[name: :doc], [label: "x"]]})
    end

    test "and says nothing when nothing is declared" do
      assert KeyMap.keys(%{}) == []
      assert KeyMap.keys(nil) == []
    end
  end

  # Empty means absent. A constrained map is read by asking whether a key is there — Phoenix's own
  # `attr` treats `default: nil` and no default as different things — so writing every declared key
  # on every save would turn "not set" into "set to nothing" for every reader downstream.
  describe "parse_params/2" do
    # Keyed either way. Form params arrive with string keys, but a value that has been through a cast
    # — Ash hands the declared fields of a constrained map back as atoms — arrives with atom ones,
    # and taking only the strings emptied it.
    test "reads an atom-keyed value too, and stores string keys either way" do
      assert KeyMap.parse_params(%{required: true, doc: "hi"}, %{options: declared()}) == %{
               "required" => true,
               "doc" => "hi"
             }
    end

    test "keeps only the declared keys" do
      value = %{"required" => "true", "doc" => "hi", "smuggled" => "x"}

      assert KeyMap.parse_params(value, %{options: declared()}) == %{
               "required" => true,
               "doc" => "hi"
             }
    end

    test "casts a number key to an integer or a float, and a toggle or checkbox to a boolean" do
      keys = %{
        options: [
          [name: :port, type: :number],
          [name: :ratio, type: :number],
          [name: :secure, type: :toggle],
          [name: :listed, type: :checkbox],
          [name: :note, type: :number]
        ]
      }

      assert KeyMap.parse_params(
               %{
                 "port" => "8080",
                 "ratio" => "0.5",
                 "secure" => "true",
                 "listed" => "on",
                 "note" => "many"
               },
               keys
             ) == %{
               "port" => 8080,
               "ratio" => 0.5,
               "secure" => true,
               "listed" => true,
               "note" => "many"
             }
    end

    test "drops a toggle left off, and keeps a value already of its type" do
      keys = %{options: [[name: :secure, type: :toggle], [name: :port, type: :number]]}

      assert KeyMap.parse_params(%{"secure" => "false", "port" => 80}, keys) == %{"port" => 80}
    end

    test "keeps a json key that reads false" do
      assert KeyMap.parse_params(%{"default" => "false"}, json_keys()) == %{"default" => false}
    end

    # Coerced first, pruned second, and that order is the point: a toggle left off arrives as the
    # string "false" from its hidden companion, and is only recognisable as "nothing to store" once
    # it is a boolean. `Nested.parse_params/2` runs the pair, which is what production does.
    test "drops a key left blank rather than writing an empty string" do
      value = %{"required" => false, "default" => "  ", "doc" => "hi"}

      assert KeyMap.parse_params(value, %{options: declared()}) == %{"doc" => "hi"}
    end

    test "and the pair together turn an untouched form row into nothing at all" do
      row = %{"opts" => %{"required" => "false", "default" => "", "doc" => ""}}
      subs = [%{name: :opts, type: :key_map, options: declared()}]

      assert [%{"opts" => %{}}] = Nested.parse_params([row], %{nested_fields: subs})
    end
  end

  # A Phoenix attribute's `default` is "medium" on one attribute and `%{}` on another. Under `:text`
  # the map could not be drawn and would be saved back as the string "%{}"; a `:json` key reads its
  # text as the `:json` field type does.
  describe "a :json key" do
    defp json_keys, do: %{options: [[name: :default, type: :json]]}

    test "reads a JSON object or array back as the map or list it spells" do
      assert KeyMap.parse_params(%{"default" => "{}"}, json_keys()) == %{"default" => %{}}

      assert KeyMap.parse_params(%{"default" => ~s({"a": 1})}, json_keys()) == %{
               "default" => %{"a" => 1}
             }

      assert KeyMap.parse_params(%{"default" => ~s(["x"])}, json_keys()) == %{"default" => ["x"]}
    end

    test "keeps text that is not JSON as text" do
      assert KeyMap.parse_params(%{"default" => "medium"}, json_keys()) == %{
               "default" => "medium"
             }

      assert KeyMap.parse_params(%{"default" => "{broken"}, json_keys()) == %{
               "default" => "{broken"
             }
    end

    test "and a value that is already a map or a list passes through" do
      assert KeyMap.parse_params(%{"default" => %{}}, json_keys()) == %{"default" => %{}}
      assert KeyMap.parse_params(%{"default" => []}, json_keys()) == %{"default" => []}
    end

    test "is dropped when left blank, but an empty map is a value, not a blank" do
      assert KeyMap.parse_params(%{"default" => ""}, json_keys()) == %{}
      assert KeyMap.parse_params(%{"default" => "{}"}, json_keys()) == %{"default" => %{}}
    end

    test "inside a nested row too, which is where an attribute's options live" do
      subs = [%{name: :opts, type: :key_map, options: [[name: :default, type: :json]]}]

      assert [%{"opts" => %{"default" => %{}}}] =
               Nested.parse_params([%{"opts" => %{"default" => "{}"}}], %{nested_fields: subs})
    end
  end

  # The other half: what the row is worth once it has been parsed.
  describe "a nested row's values are the types they were declared as" do
    defp rows(value), do: Nested.parse_params(value, %{nested_fields: subs()})

    defp subs do
      [
        %{name: :name, type: :text},
        %{name: :count, type: :number},
        %{name: :live, type: :checkbox},
        %{name: :opts, type: :key_map, options: declared()}
      ]
    end

    test "a checkbox becomes a boolean, not the string the browser sent" do
      assert [%{"live" => true}] = rows([%{"live" => "true"}])
      assert [%{"live" => false}] = rows([%{"live" => "false"}])
    end

    test "a number becomes a number" do
      assert [%{"count" => 3}] = rows([%{"count" => "3"}])
      assert [%{"count" => 1.5}] = rows([%{"count" => "1.5"}])
    end

    test "and a key map's own keys are coerced the same way" do
      assert [%{"opts" => %{"required" => true}}] = rows([%{"opts" => %{"required" => "true"}}])
    end

    test "text is left exactly as it came" do
      assert [%{"name" => " spaced "}] = rows([%{"name" => " spaced "}])
    end

    test "anything it cannot make sense of passes through untouched" do
      assert [%{"count" => "later"}] = rows([%{"count" => "later"}])
      assert [%{"live" => "maybe"}] = rows([%{"live" => "maybe"}])
    end

    test "a value already of the right type is not touched" do
      assert [%{"live" => true, "count" => 2}] = rows([%{"live" => true, "count" => 2}])
    end

    # A form posts its rows index-keyed rather than as a list.
    test "and the index-keyed shape a form posts is handled too" do
      assert %{"0" => %{"live" => true}} = rows(%{"0" => %{"live" => "true"}})
    end

    test "a field declaring no sub-fields is left alone entirely" do
      assert Nested.parse_params([%{"live" => "true"}], %{}) == [%{"live" => "true"}]
    end

    test "and a key the row does not carry is not invented" do
      assert [row] = rows([%{"name" => "x"}])
      refute Map.has_key?(row, "live")
    end
  end
end
