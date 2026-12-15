defmodule PortfolioWeb.RelativeTimeTest do
  use ExUnit.Case, async: true

  alias PortfolioWeb.RelativeTime

  @now ~U[2026-12-15 12:00:00Z]

  defp ago(locale, seconds) do
    Gettext.with_locale(PortfolioWeb.Gettext, locale, fn ->
      RelativeTime.ago(DateTime.add(@now, -seconds), @now)
    end)
  end

  @cases [
    {59, "agora há pouco", "just now"},
    {60, "há 1 min", "1 min ago"},
    {59 * 60, "há 59 min", "59 min ago"},
    {60 * 60, "há 1 h", "1 h ago"},
    {23 * 3600, "há 23 h", "23 h ago"},
    {24 * 3600, "há 1 dia", "1 day ago"},
    {2 * 86_400, "há 2 dias", "2 days ago"}
  ]

  for {seconds, pt, en} <- @cases do
    test "#{seconds} s" do
      assert ago("pt", unquote(seconds)) == unquote(pt)
      assert ago("en", unquote(seconds)) == unquote(en)
    end
  end

  test "um pouco menos de 2 dias ainda é 1 dia" do
    assert ago("pt", 2 * 86_400 - 1) == "há 1 dia"
  end

  test "horário no futuro (relógio adiantado) vira agora há pouco" do
    assert ago("pt", -30) == "agora há pouco"
  end
end
