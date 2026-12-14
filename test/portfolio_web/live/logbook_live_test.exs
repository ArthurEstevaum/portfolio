defmodule PortfolioWeb.LogbookLiveTest do
  use PortfolioWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Portfolio.Logbook
  alias Portfolio.Logbook.{RateLimiter, Stamp}
  alias Portfolio.Repo

  setup do
    RateLimiter.reset()
    on_exit(&RateLimiter.reset/0)
  end

  # O plug Visitor reescreve a session a partir dos cabeçalhos da Cloudflare,
  # então o visitante de teste é montado pelos cabeçalhos, não pela session.
  defp visitor_conn(ip, headers \\ []) do
    Enum.reduce([{"cf-connecting-ip", ip} | headers], build_conn(), fn {k, v}, conn ->
      put_req_header(conn, k, v)
    end)
  end

  defp insert_stamp!(attrs) do
    Repo.insert!(
      struct!(
        %Stamp{kind: "anchor", rotation: 0.0, offset_x: 0, offset_y: 0},
        Map.merge(%{inserted_at: DateTime.utc_now(:second)}, attrs)
      )
    )
  end

  defp count_stamps(html), do: length(Regex.scan(~r/data-stamp-id=/, html))

  test "carimbar mostra o carimbo pra outro visitante na hora" do
    conn = visitor_conn("1.2.3.4", [{"cf-ipcity", "Tallinn"}, {"cf-ipcountry", "EE"}])
    {:ok, a, _} = live(conn, "/pt")
    {:ok, b, _} = live(build_conn(), "/pt")
    refute render(b) =~ "Tallinn"

    a |> element(~s(#diario button[phx-value-kind="anchor"])) |> render_click()

    assert render(b) =~ "um viajante de Tallinn passou por aqui às"
    assert has_element?(b, ~s(#diario img[src="/images/stamps/anchor.svg"]))
  end

  test "depois de carimbar, o seletor fica desabilitado e mostra mensagem" do
    {:ok, a, _} = live(visitor_conn("1.2.3.5"), "/pt")
    refute has_element?(a, ~s(#diario [data-stamped="true"]))

    html = a |> element(~s(#diario button[phx-value-kind="compass"])) |> render_click()

    assert html =~ ~s(data-stamped="true")
    assert html =~ "Carimbo registrado. Volte amanhã!"
    assert has_element?(a, ~s(#diario button[phx-value-kind="anchor"][disabled]))
  end

  test "quem já carimbou hoje (outra aba) vê o seletor desabilitado ao tentar de novo" do
    {:ok, _} =
      Logbook.stamp(%{id: "outra-aba", ip: "1.2.3.6", city: nil, country: nil}, :anchor)

    {:ok, a, _} = live(visitor_conn("1.2.3.6"), "/pt")
    html = a |> element(~s(#diario button[phx-value-kind="balloon"])) |> render_click()

    assert html =~ ~s(data-stamped="true")
    assert count_stamps(html) == 1
  end

  test "seletor tem um botão por tipo com rótulo acessível" do
    {:ok, view, _} = live(build_conn(), "/pt")

    for kind <- Portfolio.Logbook.Kinds.all() do
      assert has_element?(view, ~s(#diario button[phx-value-kind="#{kind}"][aria-label]))
    end

    assert has_element?(view, ~s(#diario button[aria-label="Âncora"]))
  end

  test "home mostra no máximo 4 carimbos recentes" do
    for i <- 1..5, do: insert_stamp!(%{city: "Cidade #{i}"})
    {:ok, view, html} = live(build_conn(), "/pt")
    assert count_stamps(html) == 4
    assert has_element?(view, ~s(#diario a[href="/pt/diario"]), "ver diário completo")

    {:ok, _} = Logbook.stamp(%{id: "novo", ip: "9.9.9.9", city: "Tartu", country: "EE"}, :octopus)
    html = render(view)
    assert count_stamps(html) == 4
    assert html =~ "Tartu"
  end

  test "/pt/diario agrupa por dia em Recife" do
    # 02:30 UTC de 13/12 ainda é 12/12 em Recife; 03:30 UTC já é 13/12.
    late = insert_stamp!(%{city: "Olinda", inserted_at: ~U[2026-12-13 02:30:00Z]})
    early = insert_stamp!(%{city: "Tallinn", inserted_at: ~U[2026-12-13 03:30:00Z]})

    {:ok, view, html} = live(build_conn(), "/pt/diario")
    assert has_element?(view, ~s([data-day="2026-12-12"] [data-stamp-id="#{late.id}"]))
    assert has_element?(view, ~s([data-day="2026-12-13"] [data-stamp-id="#{early.id}"]))
    assert html =~ "às 23:30"
    assert html =~ "às 00:30"
  end

  test "/diario recebe carimbos novos na hora" do
    {:ok, view, _} = live(build_conn(), "/en/diario")
    {:ok, _} = Logbook.stamp(%{id: "z", ip: "8.8.8.8", city: "Recife", country: "BR"}, :nautilus)
    assert render(view) =~ "a traveller from Recife passed by at"
  end

  test "/diario pagina os mais antigos com ?page=N" do
    old = insert_stamp!(%{city: "Antiga", inserted_at: ~U[2026-01-01 12:00:00Z]})
    for _ <- 1..50, do: insert_stamp!(%{city: "Nova"})

    {:ok, view, html} = live(build_conn(), "/pt/diario")
    refute html =~ "Antiga"
    assert has_element?(view, ~s(a[href="/pt/diario?page=2"]), "mais antigos")

    html = view |> element(~s(a[href="/pt/diario?page=2"])) |> render_click()
    assert html =~ "Antiga"
    assert has_element?(view, ~s([data-stamp-id="#{old.id}"]))
    refute has_element?(view, ~s(a[href="/pt/diario?page=3"]))
  end

  test "legenda sem cidade e sem país diz 'algum lugar'; só com país mostra o país" do
    insert_stamp!(%{city: nil, country_code: nil})
    insert_stamp!(%{city: nil, country_code: "EE", kind: "elephant"})
    {:ok, _view, html} = live(build_conn(), "/pt")
    assert html =~ "um viajante de algum lugar…"
    assert html =~ "um viajante de EE passou por aqui às"
  end
end
