defmodule Portfolio.Music.ClientTest do
  use ExUnit.Case, async: true

  alias Portfolio.Music.Client

  @user "ArthurEstevaum"

  defp stub(fun), do: Req.Test.stub(Portfolio.Music, fun)

  defp listen(meta, extra \\ %{}) do
    Map.merge(%{"track_metadata" => meta}, extra)
  end

  @meta %{
    "artist_name" => "Nina Simone",
    "track_name" => "Feeling Good",
    "release_name" => "I Put a Spell on You"
  }

  describe "playing_now/1" do
    test "devolve a faixa tocando agora" do
      stub(fn conn ->
        assert conn.request_path == "/1/user/ArthurEstevaum/playing-now"

        Req.Test.json(conn, %{
          "payload" => %{"count" => 1, "playing_now" => true, "listens" => [listen(@meta)]}
        })
      end)

      assert Client.playing_now(@user) ==
               {:ok,
                %{artist: "Nina Simone", title: "Feeling Good", album: "I Put a Spell on You"}}
    end

    test "nada tocando vira nil" do
      stub(fn conn ->
        Req.Test.json(conn, %{"payload" => %{"count" => 0, "listens" => []}})
      end)

      assert Client.playing_now(@user) == {:ok, nil}
    end

    test "faixa sem artista nem título vira nil" do
      stub(fn conn ->
        Req.Test.json(conn, %{"payload" => %{"listens" => [listen(%{"release_name" => "X"})]}})
      end)

      assert Client.playing_now(@user) == {:ok, nil}
    end
  end

  describe "latest_listen/1" do
    test "devolve a última escuta com o horário" do
      stub(fn conn ->
        assert conn.request_path == "/1/user/ArthurEstevaum/listens"
        assert conn.query_string == "count=1"

        Req.Test.json(conn, %{
          "payload" => %{"listens" => [listen(@meta, %{"listened_at" => 1_765_800_000})]}
        })
      end)

      assert {:ok, %{track: track, listened_at: at}} = Client.latest_listen(@user)
      assert track.title == "Feeling Good"
      assert at == DateTime.from_unix!(1_765_800_000)
    end

    test "sem escutas vira nil" do
      stub(fn conn -> Req.Test.json(conn, %{"payload" => %{"listens" => []}}) end)
      assert Client.latest_listen(@user) == {:ok, nil}
    end
  end

  describe "top_artists/1" do
    test "200 devolve os artistas do mês" do
      stub(fn conn ->
        assert conn.request_path == "/1/stats/user/ArthurEstevaum/artists"
        assert URI.decode_query(conn.query_string) == %{"range" => "this_month", "count" => "3"}

        Req.Test.json(conn, %{
          "payload" => %{
            "artists" => [
              %{"artist_name" => "Nina Simone", "listen_count" => 42},
              %{"artist_name" => "Chico Buarque", "listen_count" => 30},
              %{"artist_name" => "Björk", "listen_count" => 12}
            ]
          }
        })
      end)

      assert Client.top_artists(@user) ==
               {:ok,
                [
                  %{name: "Nina Simone", count: 42},
                  %{name: "Chico Buarque", count: 30},
                  %{name: "Björk", count: 12}
                ]}
    end

    test "204 (estatísticas ainda não calculadas) vira lista vazia" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 204, "") end)
      assert Client.top_artists(@user) == {:ok, []}
    end
  end

  describe "erros" do
    test "JSON inválido" do
      stub(fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, "{not json")
      end)

      assert {:error, _} = Client.playing_now(@user)
    end

    test "status 500" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 500, "boom") end)
      assert Client.latest_listen(@user) == {:error, {:status, 500}}
      assert Client.top_artists(@user) == {:error, {:status, 500}}
    end

    test "formato inesperado" do
      stub(fn conn -> Req.Test.json(conn, %{"payload" => "nope"}) end)
      assert {:error, _} = Client.playing_now(@user)
    end

    test "erro de rede" do
      stub(fn conn -> Req.Test.transport_error(conn, :timeout) end)
      assert {:error, _} = Client.playing_now(@user)
    end
  end

  describe "sanitize/1" do
    test "remove UTF-8 inválido e caracteres de controle e apara" do
      assert Client.sanitize("  Bj\xFFörk\u0000\u0007\n ") == "Björk"
      assert Client.sanitize("A" <> <<0x202E::utf8>> <> "b") == "Ab"
    end

    test "corta em 120 graphemes" do
      long = String.duplicate("é", 200)
      assert Client.sanitize(long) |> String.length() == 120
    end

    test "vazio ou não-string vira nil" do
      assert Client.sanitize("   ") == nil
      assert Client.sanitize(nil) == nil
      assert Client.sanitize(42) == nil
    end
  end
end
