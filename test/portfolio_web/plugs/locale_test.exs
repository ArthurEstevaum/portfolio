defmodule PortfolioWeb.Plugs.LocaleTest do
  use PortfolioWeb.ConnCase, async: true

  alias PortfolioWeb.Plugs.Locale

  test "/ sem cookie usa Accept-Language", %{conn: conn} do
    conn = conn |> put_req_header("accept-language", "et-EE,et;q=0.9") |> get("/")
    assert redirected_to(conn) == "/et"
  end

  test "Accept-Language respeita q-values e ignora idiomas não suportados", %{conn: conn} do
    conn = conn |> put_req_header("accept-language", "fr;q=0.9,en;q=0.5,pt;q=0.8") |> get("/")
    assert redirected_to(conn) == "/pt"
  end

  test "/ com cookie vence o header" do
    conn =
      build_conn()
      |> put_req_cookie("locale", "pt")
      |> put_req_header("accept-language", "en")
      |> get("/")

    assert redirected_to(conn) == "/pt"
  end

  test "cookie inválido é ignorado" do
    conn = build_conn() |> put_req_cookie("locale", "xx") |> get("/")
    assert redirected_to(conn) == "/en"
  end

  test "/ sem nada cai em en", do: assert(redirected_to(get(build_conn(), "/")) == "/en")

  test "locale desconhecido redireciona mantendo o caminho" do
    assert redirected_to(get(build_conn(), "/fr/diario")) == "/en/diario"
    assert redirected_to(get(build_conn(), "/xx")) == "/en"
  end

  test "locale desconhecido mantém query string e usa o locale resolvido" do
    conn =
      build_conn()
      |> put_req_header("accept-language", "et")
      |> get("/fr/diario?a=1&b=2")

    assert redirected_to(conn) == "/et/diario?a=1&b=2"
  end

  test "visitar /pt grava cookie locale=pt" do
    conn = get(build_conn(), "/pt")
    assert conn.resp_cookies["locale"].value == "pt"
    assert conn.resp_cookies["locale"].max_age == 31_536_000
    assert conn.resp_cookies["locale"].path == "/"
    assert conn.assigns.locale == "pt"
    assert get_session(conn, "locale") == "pt"
    assert html_response(conn, 200) =~ "<main"
  end

  test "/:locale/diario renderiza" do
    assert html_response(get(build_conn(), "/et/diario"), 200) =~ "<main"
  end

  test "on_mount define o locale do Gettext" do
    {:cont, _} =
      Locale.on_mount(:put_locale, %{}, %{"locale" => "et"}, %Phoenix.LiveView.Socket{})

    assert Gettext.get_locale(PortfolioWeb.Gettext) == "et"
  end

  test "locales/0" do
    assert Locale.locales() == ~w(pt en et)
  end

  test "on_mount prefere params[\"locale\"] à session" do
    socket = %Phoenix.LiveView.Socket{}
    {:cont, s} = Locale.on_mount(:put_locale, %{"locale" => "en"}, %{"locale" => "pt"}, socket)
    assert s.assigns.locale == "en"
    {:cont, s} = Locale.on_mount(:put_locale, %{"locale" => "xx"}, %{"locale" => "pt"}, socket)
    assert s.assigns.locale == "pt"
    {:cont, s} = Locale.on_mount(:put_locale, %{}, %{}, socket)
    assert s.assigns.locale == "en"
  end
end
