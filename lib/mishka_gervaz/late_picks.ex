# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.LatePicks do
  @moduledoc """
  Tells which picks of a form the browser had not drawn when it posted the form.

  A pick in a searched list or a calendar is an event of its own: the server holds it, and the page's
  hidden input has it once the answer is drawn. A person who types in the next field sooner than that
  posts the whole form with the hidden input as it was, and the old value would take the pick's place.

  So the state counts its picks, and the template draws the count in a hidden input of its own
  (`mark/1`). Each posted form says with it which picks its page had drawn, and `posted/2` gives the
  ones it had not. No clock and no JavaScript is involved: the count and the inputs are drawn in one
  answer.

  The stock form draws it, and `MishkaGervaz.Table.Templates.Shared.render_filter/1` with each relation
  filter. A form that posts no count, such as one a template of a project's own draws without `mark/1`,
  is taken as it is posted.

  `MishkaGervaz.Form.Web.Events.LatePicks` keeps such picks in a form, and
  `MishkaGervaz.Table.Web.Events.form_values/2` in a table's filters.
  """

  use Phoenix.Component

  @name "_gervaz_picks"

  @typedoc "How many picks were made, and the last pick of each field some page may not have drawn."
  @type t :: %{count: non_neg_integer(), late: %{term() => pos_integer()}}

  @doc "The picks of a form in which none was made."
  @spec none() :: t()
  def none, do: %{count: 0, late: %{}}

  @doc "The name `mark/1` posts the count under."
  @spec name() :: String.t()
  def name, do: @name

  attr :picks, :map, required: true

  @doc """
  The hidden input that posts how many picks the page has drawn. A template of a project's own puts it in
  the form that posts to the component: `<MishkaGervaz.LatePicks.mark picks={@state.picks} />`.
  """
  @spec mark(map()) :: Phoenix.LiveView.Rendered.t()
  def mark(assigns) do
    assigns = assign(assigns, :name, @name)

    ~H"""
    <input type="hidden" hidden name={@name} value={@picks.count} />
    """
  end

  @doc "The picks once `fields` were picked together."
  @spec made(t(), [term()]) :: t()
  def made(picks, []), do: picks

  def made(%{count: count, late: late}, fields),
    do: %{count: count + 1, late: Map.merge(late, Map.new(fields, &{&1, count + 1}))}

  @doc """
  The picks the page that posted `params` had not drawn, and the params without the count.

      iex> picks = MishkaGervaz.LatePicks.none() |> MishkaGervaz.LatePicks.made([:owner])
      iex> MishkaGervaz.LatePicks.posted(%{"_gervaz_picks" => "0", "q" => "disk"}, picks)
      {%{owner: 1}, %{"q" => "disk"}}
      iex> MishkaGervaz.LatePicks.posted(%{"_gervaz_picks" => "1", "q" => "disk"}, picks)
      {%{}, %{"q" => "disk"}}
      iex> MishkaGervaz.LatePicks.posted(%{"q" => "disk"}, picks)
      {%{}, %{"q" => "disk"}}
  """
  @spec posted(map(), t()) :: {%{term() => pos_integer()}, map()}
  def posted(params, %{late: late}) do
    {drawn, params} = Map.pop(params, @name)
    {Map.reject(late, fn {_field, pick} -> drawn?(pick, drawn) end), params}
  end

  defp drawn?(pick, drawn) when is_binary(drawn) do
    case Integer.parse(drawn) do
      {count, ""} -> pick <= count
      _not_a_count -> true
    end
  end

  defp drawn?(_pick, _no_count), do: true
end
