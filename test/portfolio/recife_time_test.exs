defmodule Portfolio.RecifeTimeTest do
  use ExUnit.Case, async: true

  alias Portfolio.RecifeTime

  test "RecifeTime.to_local subtrai 3h" do
    assert RecifeTime.to_local(~U[2026-12-14 02:59:00Z]) == ~N[2026-12-13 23:59:00]
  end

  test "virada do dia em Recife acontece às 03:00 UTC" do
    assert RecifeTime.to_local(~U[2026-12-14 03:00:00Z]) == ~N[2026-12-14 00:00:00]
  end

  test "now/0 e today/0 seguem o fuso UTC-3" do
    expected = DateTime.utc_now() |> DateTime.add(-3 * 3600) |> DateTime.to_naive()
    assert NaiveDateTime.diff(RecifeTime.now(), expected) in -1..1
    assert RecifeTime.today() == NaiveDateTime.to_date(RecifeTime.now())
  end
end
