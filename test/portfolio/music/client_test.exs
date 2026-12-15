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

  describe "recent_listens/2" do
    test "devolve as últimas escutas, na ordem, com o horário" do
      stub(fn conn ->
        assert conn.request_path == "/1/user/ArthurEstevaum/listens"
        assert conn.query_string == "count=5"

        Req.Test.json(conn, %{
          "payload" => %{
            "listens" => [
              listen(@meta, %{"listened_at" => 1_765_800_000}),
              listen(%{"artist_name" => "Björk", "track_name" => "Jóga"}, %{
                "listened_at" => 1_765_799_000
              }),
              listen(%{"artist_name" => "Chico Buarque", "track_name" => "Construção"}, %{
                "listened_at" => 1_765_798_000
              })
            ]
          }
        })
      end)

      assert {:ok, [first, second, third]} = Client.recent_listens(@user, 5)
      assert first.track.title == "Feeling Good"
      assert first.track.album == "I Put a Spell on You"
      assert first.listened_at == DateTime.from_unix!(1_765_800_000)

      assert second == %{
               track: %{artist: "Björk", title: "Jóga", album: nil},
               listened_at: DateTime.from_unix!(1_765_799_000)
             }

      assert third.track.artist == "Chico Buarque"
    end

    test "sem escutas vira lista vazia" do
      stub(fn conn -> Req.Test.json(conn, %{"payload" => %{"listens" => []}}) end)
      assert Client.recent_listens(@user, 5) == {:ok, []}
    end

    test "itens malformados são ignorados" do
      stub(fn conn ->
        Req.Test.json(conn, %{
          "payload" => %{
            "listens" => [
              listen(@meta, %{"listened_at" => "ontem"}),
              listen(%{"release_name" => "Só álbum"}, %{"listened_at" => 1_765_799_500}),
              "nope",
              %{"listened_at" => 1_765_799_400},
              listen(@meta, %{"listened_at" => 1_765_799_000})
            ]
          }
        })
      end)

      assert {:ok, [only]} = Client.recent_listens(@user, 5)
      assert only.listened_at == DateTime.from_unix!(1_765_799_000)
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
      assert Client.recent_listens(@user, 5) == {:error, {:status, 500}}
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

  describe "connect_options/1" do
    @tag :tmp_dir
    test "usa o bundle de CAs de SSL_CERT_FILE quando o arquivo existe", %{tmp_dir: dir} do
      path = Path.join(dir, "ca-bundle.crt")
      File.write!(path, "")
      opts = Client.connect_options(path)
      assert opts[:transport_opts] == [cacertfile: path]
      assert opts[:timeout] == 5_000
    end

    test "sem SSL_CERT_FILE, ou com caminho inexistente, fica no padrão do OTP" do
      refute Keyword.has_key?(Client.connect_options(nil), :transport_opts)
      refute Keyword.has_key?(Client.connect_options(""), :transport_opts)
      refute Keyword.has_key?(Client.connect_options("/nao/existe.crt"), :transport_opts)
    end
  end
end
