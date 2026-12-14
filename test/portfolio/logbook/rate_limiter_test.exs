defmodule Portfolio.Logbook.RateLimiterTest do
  use ExUnit.Case, async: false

  alias Portfolio.Logbook.RateLimiter

  setup do
    RateLimiter.reset()
    on_exit(&RateLimiter.reset/0)
  end

  test "limite reinicia à meia-noite de Recife (03:00 UTC)" do
    assert :ok = RateLimiter.claim("d", "4.4.4.4", ~U[2026-12-14 02:59:00Z])
    assert :already = RateLimiter.claim("d", "4.4.4.4", ~U[2026-12-14 02:59:59Z])
    assert :ok = RateLimiter.claim("d", "4.4.4.4", ~U[2026-12-14 03:00:00Z])
  end

  test "mesmo IP com outro id, ou mesmo id com outro IP, é recusado" do
    now = ~U[2026-12-14 12:00:00Z]
    assert :ok = RateLimiter.claim("a", "1.1.1.1", now)
    assert :already = RateLimiter.claim("b", "1.1.1.1", now)
    assert :already = RateLimiter.claim("a", "2.2.2.2", now)
  end

  test "release devolve o direito ao carimbo" do
    now = ~U[2026-12-14 12:00:00Z]
    assert :ok = RateLimiter.claim("a", "1.1.1.1", now)
    RateLimiter.release("a", "1.1.1.1", now)
    assert :ok = RateLimiter.claim("a", "1.1.1.1", now)
  end

  test "a tabela não guarda o IP em claro" do
    RateLimiter.claim("a", "8.8.4.4", ~U[2026-12-14 12:00:00Z])
    dump = inspect(:ets.tab2list(RateLimiter))
    refute dump =~ "8.8.4.4"
  end
end
