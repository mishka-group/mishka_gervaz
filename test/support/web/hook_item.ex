defmodule MishkaGervaz.Test.Web.HookItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.HookPageLive`'s form: a web hook whose `:settings` is a
  top-level `:key_map` with a `:url` (text, required), a `:port` (number), a `:ratio` (number) and
  a `:secure` (toggle). Its create refuses a url that does not start with `http`, as Ash words an
  error inside a map: on the key, with the map as its path (`field: :url, path: [:settings]`).
  It refuses a `:ratio` over 1 on the key named by a string (`field: "ratio"`), and a `:headers`
  token of `"bad"`: `:headers` is drawn by `MishkaGervaz.Test.Web.KeyRows`, a field type of its own
  that draws each key's errors. `settings` live-validates, so the refusal shows while typing.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    form do
      identity do
        name :hook_items
        route "/hooks"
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

        field :settings, :key_map do
          live_errors true

          options [
            [name: :url, type: :text, label: "Address", required: true],
            [name: :port, type: :number, label: "Port"],
            [name: :ratio, type: :number, label: "Ratio"],
            [name: :secure, type: :toggle, label: "Secure"]
          ]
        end

        field :headers, MishkaGervaz.Test.Web.KeyRows do
          options [[name: :token, label: "Token"]]
        end
      end
    end
  end

  actions do
    defaults [:read, :destroy, update: :*]

    create :create do
      primary? true
      accept [:title, :settings, :headers]

      change fn changeset, _context ->
        settings = Ash.Changeset.get_attribute(changeset, :settings) || %{}
        headers = Ash.Changeset.get_attribute(changeset, :headers) || %{}

        [
          {match?(%{"url" => url} when not is_binary(url), settings) or
             match?(%{"url" => "http" <> _rest}, settings) or not Map.has_key?(settings, "url"),
           :url, :settings, "must start with http"},
          {not match?(%{"ratio" => ratio} when ratio > 1, settings), "ratio", :settings,
           "must be at most 1"},
          {not match?(%{"token" => "bad"}, headers), :token, :headers, "is not a token"}
        ]
        |> Enum.reject(&elem(&1, 0))
        |> Enum.reduce(changeset, fn {_ok, key, map, message}, acc ->
          Ash.Changeset.add_error(
            acc,
            Ash.Error.Changes.InvalidAttribute.exception(
              field: key,
              path: [map],
              message: message
            )
          )
        end)
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
    attribute :settings, :map, default: %{}, public?: true
    attribute :headers, :map, default: %{}, public?: true
  end
end
