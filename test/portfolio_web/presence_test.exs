defmodule PortfolioWeb.PresenceTest do
  # Presence é global: não pode rodar em paralelo.
  use PortfolioWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  test "duas abas do mesmo visitante contam uma pessoa" do
    conn = build_conn() |> get("/pt")
    {:ok, _a, _} = live(recycle(conn), "/pt")
    {:ok, b, _} = live(recycle(conn), "/pt")
    assert render(b) =~ ~s(data-presence-count="1")
  end

  test "dois visitantes contam dois" do
    {:ok, _a, _} = live(build_conn(), "/pt")
    {:ok, b, _} = live(build_conn(), "/pt")
    assert render(b) =~ ~s(data-presence-count="2")
  end

  test "a primeira aba vê o contador subir quando outro visitante chega" do
    {:ok, a, _} = live(build_conn(), "/pt")
    assert render(a) =~ ~s(data-presence-count="1")
    {:ok, _b, _} = live(build_conn(), "/pt/diario")
    # presence_diff chega assíncrono
    assert eventually(fn -> render(a) =~ ~s(data-presence-count="2") end)
  end

  test "fechar a única aba remove o visitante" do
    {:ok, a, _} = live(build_conn(), "/pt")
    {:ok, b, _} = live(build_conn(), "/pt")
    assert render(b) =~ ~s(data-presence-count="2")
    GenServer.stop(a.pid)
    assert eventually(fn -> render(b) =~ ~s(data-presence-count="1") end)
  end

  defp eventually(fun, tries \\ 40) do
    cond do
      fun.() -> true
      tries == 0 -> false
      true -> Process.sleep(25) && eventually(fun, tries - 1)
    end
  end
end
