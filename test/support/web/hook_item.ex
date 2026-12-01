defmodule MishkaGervaz.Test.Web.HookItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.HookPageLive`'s form: a web hook whose `:settings` is a
  top-level `:key_map` with a `:url` (text, required), a `:port` (number), a `:ratio` (number) and
  a `:secure` (toggle). Its create refuses a url that does not start with `http`, as Ash words an
  error inside a map: on the key, with the map as its path (`field: :url, path: [:settings]`).
  `settings` live-validates, so the refusal shows while typing.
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
      end
    end
  end

  actions do
    defaults [:read, :destroy, update: :*]

    create :create do
      primary? true
      accept [:title, :settings]

      change fn changeset, _context ->
        case Ash.Changeset.get_attribute(changeset, :settings) do
          %{"url" => "http" <> _rest} ->
            changeset

          %{"url" => _other} ->
            Ash.Changeset.add_error(
              changeset,
              Ash.Error.Changes.InvalidAttribute.exception(
                field: :url,
                path: [:settings],
                message: "must start with http"
              )
            )

          _none ->
            changeset
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
    attribute :settings, :map, default: %{}, public?: true
  end
end
