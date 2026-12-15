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
        last: nil,
        top_artists: [],
        profile_url: "https://listenbrainz.org/user/ArthurEstevaum/"
      },
      attrs
    )
  end

  test "sem estado de música mostra só a trilha de texto", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")
    assert has_element?(view, "#agora")
    refute has_element?(view, "#musica")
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
    assert has_element?(view, "#musica[aria-live=polite]")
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

  test "última música com tempo relativo, atualizada pelo broadcast", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/pt")

    listened_at = DateTime.add(DateTime.utc_now(), -3 * 60 - 5)
    send(view.pid, {:music, state(%{last: %{track: @track, listened_at: listened_at}})})

    assert has_element?(view, "#musica-last", "última música")
    assert has_element?(view, "#musica-last", "há 3 min")
    assert has_element?(view, "#musica-last .music-track", "Feeling Good")
    refute has_element?(view, "#musica-now")
    refute has_element?(view, "#musica-top")
  end

  test "em inglês o rótulo e o tempo são traduzidos", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/en")

    listened_at = DateTime.add(DateTime.utc_now(), -2 * 86_400 - 60)
    send(view.pid, {:music, state(%{last: %{track: @track, listened_at: listened_at}})})

    assert has_element?(view, "#musica-last", "last track")
    assert has_element?(view, "#musica-last", "2 days ago")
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
