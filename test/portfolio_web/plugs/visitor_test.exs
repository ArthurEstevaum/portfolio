defmodule PortfolioWeb.Plugs.VisitorTest do
  use PortfolioWeb.ConnCase, async: true

  alias PortfolioWeb.Plugs.Visitor

  defp run(conn) do
    conn
    |> Map.put(:secret_key_base, PortfolioWeb.Endpoint.config(:secret_key_base))
    |> Plug.Test.init_test_session(%{})
    |> Visitor.call([])
  end

  test "sem cabeçalhos da Cloudflare usa remote_ip e não define cidade/país" do
    conn = run(%{build_conn() | remote_ip: {10, 1, 2, 3}})
    assert Plug.Conn.get_session(conn, "ip") == "10.1.2.3"
    assert Plug.Conn.get_session(conn, "city") == nil
    assert Plug.Conn.get_session(conn, "country") == nil
  end

  test "cabeçalhos da Cloudflare têm prioridade; XX e T1 viram nil" do
    conn =
      build_conn()
      |> Plug.Conn.put_req_header("cf-connecting-ip", "203.0.113.9")
      |> Plug.Conn.put_req_header("cf-ipcity", "Recife")
      |> Plug.Conn.put_req_header("cf-ipcountry", "BR")
      |> run()

    assert Plug.Conn.get_session(conn, "ip") == "203.0.113.9"
    assert Plug.Conn.get_session(conn, "city") == "Recife"
    assert Plug.Conn.get_session(conn, "country") == "BR"

    for c <- ["XX", "T1"] do
      conn = build_conn() |> Plug.Conn.put_req_header("cf-ipcountry", c) |> run()
      assert Plug.Conn.get_session(conn, "country") == nil
    end
  end

  test "cabeçalho vazio cai no remote_ip" do
    conn = build_conn() |> Plug.Conn.put_req_header("cf-connecting-ip", "") |> run()
    assert Plug.Conn.get_session(conn, "ip") == "127.0.0.1"
  end

  describe "sanitização dos cabeçalhos cf-*" do
    defp city_for(value) do
      build_conn()
      |> Plug.Conn.put_req_header("cf-ipcity", value)
      |> run()
      |> Plug.Conn.get_session("city")
    end

    defp country_for(value) do
      build_conn()
      |> Plug.Conn.put_req_header("cf-ipcountry", value)
      |> run()
      |> Plug.Conn.get_session("country")
    end

    test "cidade com UTF-8 inválido vira nil" do
      assert city_for(<<"Rec", 0xFF, 0xFE, "ife">>) == nil
    end

    test "cidade longa é truncada em 64 graphemes" do
      assert city_for(String.duplicate("a", 200)) == String.duplicate("a", 64)
    end

    test "caracteres de controle são removidos e o texto aparado" do
      assert city_for("  Re\x00ci\nfe\t ") == "Recife"
      assert city_for("\x01\x02") == nil
    end

    test "país só aceita duas maiúsculas" do
      for bad <- ["br", "BRA", "1A", "B"], do: assert(country_for(bad) == nil)
      assert country_for("EE") == "EE"
    end
  end

  test "gera cookie vid assinado e o reutiliza" do
    conn = build_conn() |> get("/pt")
    cookie = conn.resp_cookies["vid"]
    assert cookie.http_only and cookie.same_site == "Lax" and cookie.max_age == 31_536_000
    id = Plug.Conn.get_session(conn, "visitor_id")
    assert byte_size(id) == 43

    again = conn |> recycle() |> get("/pt")
    assert Plug.Conn.get_session(again, "visitor_id") == id
    refute again.resp_cookies["vid"]
  end

  test "cookie de session não expõe o IP em texto legível" do
    conn =
      build_conn()
      |> Plug.Conn.put_req_header("cf-connecting-ip", "9.9.9.9")
      |> get("/pt")

    raw = conn.resp_cookies["_portfolio_key"].value
    refute raw =~ "9.9.9.9"
    refute raw =~ Base.url_encode64("9.9.9.9", padding: false)
    refute raw =~ Base.encode64("9.9.9.9")
    # Nem decodificando o payload do cookie
    decoded = raw |> String.split(".") |> Enum.map(&Base.url_decode64(&1, padding: false))

    refute Enum.any?(decoded, fn
             {:ok, b} -> b =~ "9.9.9.9"
             _ -> false
           end)
  end

  test "segunda requisição com os mesmos cabeçalhos não reenvia o cookie da session" do
    conn = build_conn() |> Plug.Conn.put_req_header("cf-connecting-ip", "9.9.9.9") |> get("/pt")
    assert conn.resp_cookies["_portfolio_key"]

    again =
      conn
      |> recycle()
      |> Plug.Conn.put_req_header("cf-connecting-ip", "9.9.9.9")
      |> get("/pt")

    refute again.resp_cookies["_portfolio_key"]
  end
end
