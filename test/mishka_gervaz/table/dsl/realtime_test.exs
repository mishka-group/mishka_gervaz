defmodule MishkaGervaz.DSL.RealtimeTest do
  @moduledoc """
  Tests for the realtime section of the MishkaGervaz DSL.
  """
  use ExUnit.Case, async: true

  alias MishkaGervaz.ResourceInfo
  alias MishkaGervaz.Test.Resources.Post

  describe "realtime configuration" do
    test "realtime config is present" do
      config = ResourceInfo.table_config(Post)
      assert config.realtime != nil
    end

    test "realtime has enabled key" do
      config = ResourceInfo.table_config(Post)
      assert Map.has_key?(config.realtime, :enabled)
    end

    test "realtime config structure" do
      config = ResourceInfo.table_config(Post)
      # Realtime should be a map with expected keys
      assert is_map(config.realtime)
    end
  end

  describe "also" do
    test "keeps each followed resource with its rows function and prefix" do
      config = ResourceInfo.table_config(MishkaGervaz.Test.Web.TallyItem)

      assert [%{resource: MishkaGervaz.Test.Web.TallyMark, rows: rows, prefix: nil}] =
               config.realtime.also

      assert rows.(%{data: %{item_id: "item-1"}}) == "item-1"
    end

    test "is empty for a table that follows no other resource" do
      assert ResourceInfo.table_config(Post).realtime.also == []
    end
  end
end
