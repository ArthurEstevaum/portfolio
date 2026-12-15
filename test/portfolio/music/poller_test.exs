defmodule Portfolio.Music.PollerTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias Portfolio.Music
  alias Portfolio.Music.Poller

  @meta %{"artist_name" => "Nina Simone", "track_name" => "Feeling Good"}

  # Respostas do ListenBrainz controladas pelo teste via Agent.
  defp api(responses) do
    {:ok, agent} = Agent.start_link(fn -> responses end)

    Req.Test.stub(Portfolio.Music, fn conn ->
      case Agent.get(agent, & &1) do
        :error ->
          Plug.Conn.send_resp(conn, 500, "boom")

        :raise ->
          raise "falha inesperada"

        %{playing: playing, artists: artists} ->
          case conn.request_path do
            "/1/user/u/playing-now" ->
              Req.Test.json(conn, %{"payload" => %{"listens" => playing}})

            "/1/user/u/listens" ->
              assert conn.query_string == "count=5"

              Req.Test.json(conn, %{
                "payload" => %{
                  "listens" => [
                    %{"track_metadata" => @meta, "listened_at" => 1_765_800_000},
                    %{
                      "track_metadata" => %{"artist_name" => "Björk", "track_name" => "Jóga"},
                      "listened_at" => 1_765_799_000
                    }
                  ]
                }
              })

            "/1/stats/user/u/artists" ->
              Req.Test.json(conn, %{"payload" => %{"artists" => artists}})
          end
      end
    end)

    agent
  end

  defp start_poller do
    table = :"music_test_#{System.unique_integer([:positive])}"
    topic = "music_test_#{System.unique_integer([:positive])}"
    Phoenix.PubSub.subscribe(Portfolio.PubSub, topic)

    pid =
      start_supervised!(
        {Poller,
         user: "u",
         name: nil,
         table: table,
         topic: topic,
         poll_interval: :manual,
         stats_interval: :manual}
      )

    Req.Test.allow(Portfolio.Music, self(), pid)
    %{pid: pid, table: table}
  end

  test "monta o estado, faz broadcast e só repete o broadcast quando muda" do
    agent =
      api(%{
        playing: [%{"track_metadata" => @meta}],
        artists: [%{"artist_name" => "Nina Simone", "listen_count" => 5}]
      })

    %{pid: pid, table: table} = start_poller()
    assert Music.current(table) == nil

    :ok = Poller.poll_now(pid)
    assert_receive {:music, state}
    assert state.now_playing == %{artist: "Nina Simone", title: "Feeling Good", album: nil}
    assert [first, second] = state.recent
    assert first.track.title == "Feeling Good"
    assert first.listened_at == DateTime.from_unix!(1_765_800_000)
    assert second.track.artist == "Björk"
    refute Map.has_key?(state, :last)
    assert state.top_artists == [%{name: "Nina Simone", count: 5}]
    assert state.profile_url == "https://listenbrainz.org/user/u/"
    assert Music.current(table) == state

    # Mesmo estado: nenhum broadcast novo.
    :ok = Poller.poll_now(pid)
    refute_receive {:music, _}

    # Parou de tocar: muda e avisa.
    Agent.update(agent, &%{&1 | playing: []})
    :ok = Poller.poll_now(pid)
    assert_receive {:music, %{now_playing: nil}}
  end

  test "em erro mantém o último estado bom e registra aviso" do
    agent = api(%{playing: [%{"track_metadata" => @meta}], artists: []})
    %{pid: pid, table: table} = start_poller()

    :ok = Poller.poll_now(pid)
    assert_receive {:music, good}

    Agent.update(agent, fn _ -> :error end)

    log = capture_log(fn -> :ok = Poller.poll_now(pid) end)
    assert log =~ "ListenBrainz"
    refute_receive {:music, _}
    assert Music.current(table) == good
    assert Process.alive?(pid)
  end

  test "exceção inesperada no cliente não derruba o processo" do
    agent = api(%{playing: [%{"track_metadata" => @meta}], artists: []})
    %{pid: pid, table: table} = start_poller()

    :ok = Poller.poll_now(pid)
    assert_receive {:music, good}

    Agent.update(agent, fn _ -> :raise end)

    log = capture_log(fn -> :ok = Poller.poll_now(pid) end)
    assert log =~ "ListenBrainz"
    assert Process.alive?(pid)
    assert Music.current(table) == good
  end

  test "sem nenhuma resposta boa o estado continua nil" do
    api(:error)
    %{pid: pid, table: table} = start_poller()
    capture_log(fn -> :ok = Poller.poll_now(pid) end)
    assert Music.current(table) == nil
    refute_receive {:music, _}
  end
end
