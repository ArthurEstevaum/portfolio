defmodule PortfolioWeb.HomeLiveMusicTest do
  # Usa a tabela e o tópico padrão de Portfolio.Music: não pode rodar em paralelo.
  use PortfolioWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Portfolio.Music.Poller

  @track %{artist: "Nina Simone", title: "Feeling Good", album: "I Put a Spell on You"}

  defp state(attrs) do
    Map.merge(
      %{
        now_playing: nil,
        recent: [],
        top_artists: [],
        profile_url: "https://listenbrainz.org/user/ArthurEstevaum/"
      },
      attrs
    )
  end

  defp listen(track, minutes_ago) do
    %{track: track, listened_at: DateTime.add(DateTime.utc_now(), -minutes_ago * 60 - 5)}
  end

  defp track(n), do: %{artist: "Artista #{n}", title: "Música #{n}", album: nil}

  test "sem estado de música não há painel e a estante segue inteira", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")
    assert has_element?(view, "#estante")
    assert has_element?(view, "#agora")
    refute has_element?(view, "#musica")
    refute has_element?(view, "#estante .shelf-layout.has-aside")
  end

  test "o painel de música fica dentro da estante, não no agora", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")
    send(view.pid, {:music, state(%{now_playing: @track})})

    assert has_element?(view, "#estante #musica[aria-live=polite]")
    assert has_element?(view, "#estante .shelf-layout.has-aside")
    assert has_element?(view, "#musica h3", "Trilha")
    refute has_element?(view, "#agora #musica")
  end

  test "tocando agora vem do Poller na montagem", %{conn: conn} do
    Req.Test.stub(Portfolio.Music, fn conn ->
      case conn.request_path do
        "/1/user/ArthurEstevaum/playing-now" ->
          Req.Test.json(conn, %{
            "payload" => %{
              "listens" => [
                %{
                  "track_metadata" => %{
                    "artist_name" => "Nina Simone",
                    "track_name" => "Feeling <b>Good</b>",
                    "release_name" => "I Put a Spell on You"
                  }
                }
              ]
            }
          })

        "/1/user/ArthurEstevaum/listens" ->
          Req.Test.json(conn, %{"payload" => %{"listens" => []}})

        "/1/stats/user/ArthurEstevaum/artists" ->
          Plug.Conn.send_resp(conn, 204, "")
      end
    end)

    pid =
      start_supervised!(
        {Poller, user: "ArthurEstevaum", poll_interval: :manual, stats_interval: :manual}
      )

    Req.Test.allow(Portfolio.Music, self(), pid)
    :ok = Poller.poll_now(pid)

    {:ok, view, html} = live(conn, "/pt")
    assert has_element?(view, "#estante #musica[aria-live=polite]")
    assert has_element?(view, "#musica-now", "tocando agora")
    assert has_element?(view, "#musica-now .eq[aria-hidden=true]")
    assert has_element?(view, "#musica-now .music-track", "Nina Simone")
    assert has_element?(view, "#musica-now .music-album", "I Put a Spell on You")
    # Texto da API nunca vira HTML.
    assert html =~ "Feeling &lt;b&gt;Good&lt;/b&gt;"
    refute has_element?(view, "#musica-top")

    assert has_element?(
             view,
             ~s(#musica-link[href="https://listenbrainz.org/user/ArthurEstevaum/"][target="_blank"][rel~=noopener])
           )
  end

  test "ouvidas recentemente: até 5 itens com tempo relativo, via broadcast", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")

    recent = [{@track, 3} | Enum.map(1..4, &{track(&1), &1 * 10})]
    send(view.pid, {:music, state(%{recent: Enum.map(recent, fn {t, m} -> listen(t, m) end)})})

    assert has_element?(view, "#musica-recent", "ouvidas recentemente")
    assert has_element?(view, "#musica-recent ol li:nth-child(5)")
    refute has_element?(view, "#musica-recent ol li:nth-child(6)")
    assert has_element?(view, "#musica-recent li:first-child .music-track", "Feeling Good")

    assert has_element?(
             view,
             "#musica-recent li:first-child .music-album",
             "I Put a Spell on You"
           )

    assert has_element?(view, "#musica-recent li:first-child", "há 3 min")
    assert has_element?(view, "#musica-recent li:nth-child(2)", "Artista 1")
    assert has_element?(view, "#musica-recent li:nth-child(2) time", "há 10 min")
    refute has_element?(view, "#musica-now")
    refute has_element?(view, "#musica-top")
  end

  test "mostra no máximo 5 escutas mesmo se vierem mais", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")
    send(view.pid, {:music, state(%{recent: Enum.map(1..7, &listen(track(&1), &1))})})

    assert has_element?(view, "#musica-recent li:nth-child(5)", "Artista 5")
    refute has_element?(view, "#musica-recent li:nth-child(6)")
  end

  test "a faixa tocando agora não se repete na lista", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")

    recent = [listen(@track, 1), listen(track(1), 5), listen(track(2), 9)]
    send(view.pid, {:music, state(%{now_playing: @track, recent: recent})})

    assert has_element?(view, "#musica-now .music-track", "Feeling Good")
    refute has_element?(view, "#musica-recent", "Feeling Good")
    assert has_element?(view, "#musica-recent li:first-child", "Artista 1")
    assert has_element?(view, "#musica-recent li:nth-child(2)", "Artista 2")
    refute has_element?(view, "#musica-recent li:nth-child(3)")
  end

  test "com 6 escutas e a primeira tocando agora, mostra 5 sem repeti-la", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")

    recent = [listen(@track, 1) | Enum.map(1..5, &listen(track(&1), &1 * 4))]
    send(view.pid, {:music, state(%{now_playing: @track, recent: recent})})

    assert has_element?(view, "#musica-recent li:nth-child(5)", "Artista 5")
    refute has_element?(view, "#musica-recent li:nth-child(6)")
    refute has_element?(view, "#musica-recent", "Feeling Good")
  end

  test "com 6 escutas sem a faixa tocando, mostra as 5 primeiras", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")

    recent = Enum.map(1..6, &listen(track(&1), &1 * 4))
    send(view.pid, {:music, state(%{now_playing: @track, recent: recent})})

    assert has_element?(view, "#musica-recent li:first-child", "Artista 1")
    assert has_element?(view, "#musica-recent li:nth-child(5)", "Artista 5")
    refute has_element?(view, "#musica-recent li:nth-child(6)")
    refute has_element?(view, "#musica-recent", "Artista 6")
  end

  test "o álbum igual ao título não é repetido", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")

    same = %{artist: "Overgrown", title: "Waiting Room", album: "Waiting Room"}
    send(view.pid, {:music, state(%{recent: [listen(same, 3), listen(@track, 5)]})})

    refute has_element?(view, "#musica-recent li:first-child .music-album")

    assert has_element?(
             view,
             "#musica-recent li:nth-child(2) .music-album",
             "I Put a Spell on You"
           )
  end

  test "sem escutas recentes não há lista", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")
    send(view.pid, {:music, state(%{now_playing: @track, recent: [listen(@track, 1)]})})

    assert has_element?(view, "#musica-now")
    refute has_element?(view, "#musica-recent")
    assert has_element?(view, "#musica-link")
  end

  test "em inglês os rótulos e o tempo são traduzidos", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/en")

    send(view.pid, {:music, state(%{recent: [listen(@track, 2 * 24 * 60 + 1)]})})

    assert has_element?(view, "#musica h3", "Soundtrack")
    assert has_element?(view, "#musica-recent", "recently played")
    assert has_element?(view, "#musica-recent li", "2 days ago")
  end

  test "mais ouvidos no mês aparecem só quando existem", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")

    artists = [
      %{name: "Nina Simone", count: 42},
      %{name: "Chico Buarque", count: 30},
      %{name: "Björk", count: 12}
    ]

    send(view.pid, {:music, state(%{now_playing: @track, top_artists: artists})})

    assert has_element?(view, "#musica-top", "mais ouvidos no mês")

    for name <- ["Nina Simone", "Chico Buarque", "Björk"] do
      assert has_element?(view, "#musica-top li", name)
    end

    send(view.pid, {:music, state(%{now_playing: @track})})
    refute has_element?(view, "#musica-top")
  end
end
