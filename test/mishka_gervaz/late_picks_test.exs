# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.LatePicksTest do
  @moduledoc """
  The count of a form's picks: which of them a posted form says its page had not drawn.
  """
  use ExUnit.Case, async: true

  alias MishkaGervaz.LatePicks

  doctest LatePicks

  test "the last pick of a field counts, and fields picked together share one" do
    picks =
      LatePicks.none()
      |> LatePicks.made([:owner])
      |> LatePicks.made([])
      |> LatePicks.made([:owner, :item])
      |> LatePicks.made([:day])

    late = fn drawn ->
      picks |> then(&LatePicks.posted(%{LatePicks.name() => drawn}, &1)) |> elem(0)
    end

    assert late.("0") == %{owner: 2, item: 2, day: 3}
    assert late.("2") == %{day: 3}
    assert late.("3") == %{}
  end

  test "a count that is no number says that everything was drawn" do
    picks = LatePicks.made(LatePicks.none(), [:owner])

    for odd <- ["", "1x", ["0"], %{"a" => "0"}],
        do: assert(LatePicks.posted(%{LatePicks.name() => odd}, picks) == {%{}, %{}})
  end
end
