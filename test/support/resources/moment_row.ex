# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Resources.MomentRow.NaiveUsec do
  @moduledoc "A naive date and time kept to the microsecond, which Ash has no type of its own for."

  use Ash.Type

  @impl true
  def storage_type(_constraints), do: :naive_datetime_usec

  @impl true
  def cast_input(value, _constraints), do: Ecto.Type.cast(:naive_datetime_usec, value)

  @impl true
  def cast_stored(value, _constraints), do: Ecto.Type.load(:naive_datetime_usec, value)

  @impl true
  def dump_to_native(value, _constraints), do: Ecto.Type.dump(:naive_datetime_usec, value)
end

defmodule MishkaGervaz.Test.Resources.MomentRow do
  @moduledoc """
  One moment kept in every type a resource can keep it in, with the day it falls on in UTC as `:day`:
  what the `:date` and `:date_range` filters of a table are tried on.
  """

  use Ash.Resource, domain: MishkaGervaz.Test.Domain, data_layer: Ash.DataLayer.Ets

  actions do
    defaults [:read, :destroy, create: :*]
  end

  attributes do
    uuid_primary_key :id
    attribute :name, :string, public?: true
    attribute :day, :date, public?: true
    attribute :utc_datetime, :utc_datetime, public?: true
    attribute :utc_datetime_usec, :utc_datetime_usec, public?: true
    attribute :datetime, :datetime, public?: true
    attribute :naive_datetime, :naive_datetime, public?: true
    attribute :naive_datetime_usec, __MODULE__.NaiveUsec, public?: true
  end

  calculations do
    calculate :calculated, :utc_datetime_usec, expr(utc_datetime_usec), public?: true
  end
end
