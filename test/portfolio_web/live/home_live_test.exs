defmodule PortfolioWeb.HomeLiveTest do
  use PortfolioWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "home em pt mostra seções e projetos", %{conn: conn} do
    {:ok, _v, html} = live(conn, "/pt")
    for id <- ~w(sobre projetos estante agora diario contato), do: assert(html =~ ~s(id="#{id}"))
    assert html =~ "Construo backends em Elixir que aguentam o tranco."
    assert html =~ "deploy com Nix"
  end

  test "projetos em pt aparecem com numeração romana, sem marca de fallback" do
    {:ok, view, _html} = live(build_conn(), "/pt")

    for {id, roman} <- [
          {"beholder", "I."},
          {"hermex", "II."},
          {"jira", "III."}
        ] do
      assert has_element?(view, ~s(article[data-project="#{id}"]), roman)
    end

    refute has_element?(view, ~s([data-fallback="true"]))
  end

  test "home em et mostra aviso de fallback no projeto sem tradução" do
    {:ok, _v, html} = live(build_conn(), "/et")
    assert html =~ ~s(data-fallback="true")
  end

  test "home em en traduz a interface e marca só os projetos sem tradução" do
    {:ok, view, html} = live(build_conn(), "/en")
    assert html =~ "I build backends in Elixir that can take the heat."
    refute has_element?(view, ~s(article[data-project="beholder"][data-fallback="true"]))
    refute has_element?(view, ~s(article[data-fallback="true"]))
  end

  test "cards de projeto levam aos links externos" do
    {:ok, view, _html} = live(build_conn(), "/pt")

    assert has_element?(
             view,
             ~s(article[data-project="beholder"] a[href="https://demo.beholder.app.br"][target="_blank"]),
             "Ver a demo"
           )

    assert has_element?(
             view,
             ~s(article[data-project="jira"] a[href="https://github.com/mxs2/stefanini-challenge"]),
             "Ver no GitHub"
           )

    assert has_element?(
             view,
             ~s(article[data-project="jira"] a[href="https://github.com/mxs2"]),
             "Matheus Xavier"
           )

    assert has_element?(
             view,
             ~s(article[data-project="hermex"] a[href="https://github.com/ArthurEstevaum/hermex"]),
             "Ver no GitHub"
           )

    assert has_element?(view, ~s(article[data-project="jira"]), "Spring AI e OpenFeign")
  end

  test "sobre e contato usam as frases novas, traduzidas em pt" do
    {:ok, pt, _} = live(build_conn(), "/pt")
    assert has_element?(pt, "#sobre", "Sou o Arthur Estevão, dev backend em Recife.")
    assert has_element?(pt, "#contato", "Aberto a vagas de backend.")

    {:ok, en, _} = live(build_conn(), "/en")
    assert has_element?(en, "#contato", "Open to Backend roles.")
  end

  test "hreflang para os três idiomas" do
    html = build_conn() |> get("/en") |> html_response(200)
    for l <- ~w(pt en et), do: assert(html =~ ~s(hreflang="#{l}"))
  end

  test "<html lang> segue o locale" do
    assert build_conn() |> get("/et") |> html_response(200) =~ ~s(<html lang="et")
    assert build_conn() |> get("/pt") |> html_response(200) =~ ~s(<html lang="pt")
  end

  test "seletor de idioma troca o prefixo mantendo o caminho" do
    {:ok, view, _html} = live(build_conn(), "/pt")
    assert has_element?(view, ~s(a[href="/en"][hreflang="en"]))
    assert has_element?(view, ~s(a[href="/et"][hreflang="et"]))
    assert has_element?(view, ~s(a[href="/pt"][aria-current="true"]))
  end

  test "cabeçalho tem contador de presença e não tem atalhos ⌘K" do
    {:ok, view, html} = live(build_conn(), "/pt")
    assert has_element?(view, "[data-presence-count]")
    refute html =~ "⌘K"
  end

  test "hero mostra coordenadas com a hora de Recife" do
    {:ok, _view, html} = live(build_conn(), "/pt")
    assert html =~ ~r/8°03′S · 34°54′O · Recife, \d{2}:\d{2}/
  end

  test "relógio atualiza no tick" do
    {:ok, view, _html} = live(build_conn(), "/en")
    send(view.pid, :tick)
    assert render(view) =~ ~r/8°03′S · 34°54′W · Recife, \d{2}:\d{2}/
  end

  test "saudação usa o hook Greeting" do
    {:ok, view, _html} = live(build_conn(), "/pt")
    assert has_element?(view, ~s([phx-hook="Greeting"]))
  end

  test "agora vem do now.md do idioma, sem a trilha de texto" do
    {:ok, pt, _html} = live(build_conn(), "/pt")
    assert has_element?(pt, "#agora", "Estudando OTP e sistemas distribuídos")
    refute has_element?(pt, "#agora", "Chopin")
    refute has_element?(pt, "#agora", "Trilha de trabalho")

    {:ok, en, _html} = live(build_conn(), "/en")
    assert has_element?(en, "#agora", "Studying OTP and distributed systems")
    refute has_element?(en, "#agora", "Chopin")
    refute has_element?(en, "#agora", "Work soundtrack")
  end

  test "gravuras usam webp com srcset" do
    {:ok, _view, html} = live(build_conn(), "/pt")
    assert html =~ ~r/srcset="[^"]+\.webp 640w, [^"]+-1280\.webp \d+w"/
  end

  test "links de currículo usam o PDF do idioma ou o EN" do
    {:ok, view, _html} = live(build_conn(), "/et")
    assert has_element?(view, ~s(a[href="/cv/cv-en.pdf"]))
  end

  test "contato aponta para o GitHub e o LinkedIn reais" do
    {:ok, view, _html} = live(build_conn(), "/pt")
    assert has_element?(view, ~s(#contato a[href="https://github.com/ArthurEstevaum"]))

    assert has_element?(
             view,
             ~s(#contato a[href="https://www.linkedin.com/in/arthur-estev%C3%A3o"])
           )

    assert has_element?(view, ~s(#contato a[href="/cv/cv-pt.pdf"]))

    assert has_element?(
             view,
             ~s(#contato a[href="mailto:arthur.estevao@beholder.app.br"]),
             "arthur.estevao@beholder.app.br"
           )
  end
end
