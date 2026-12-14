defmodule PortfolioWeb.Plugs.Visitor do
  @moduledoc """
  Identifica o visitante e grava na session: `"visitor_id"` (cookie assinado
  `vid`, 1 ano), `"ip"`, `"city"` e `"country"`.

  O IP vive só na session em memória do processo: nunca é logado nem
  colocado em metadata do Logger.
  """
  import Plug.Conn

  @cookie "vid"
  @max_age 60 * 60 * 24 * 365

  def init(opts), do: opts

  def call(conn, _opts) do
    conn = fetch_cookies(conn, signed: [@cookie])

    {visitor_id, conn} =
      case conn.cookies[@cookie] do
        id when is_binary(id) and id != "" ->
          {id, conn}

        _ ->
          id = 32 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)

          {id,
           put_resp_cookie(conn, @cookie, id,
             sign: true,
             max_age: @max_age,
             http_only: true,
             same_site: "Lax"
           )}
      end

    conn
    |> put_session("visitor_id", visitor_id)
    |> put_session("ip", ip(conn))
    |> put_session("city", header(conn, "cf-ipcity"))
    |> put_session("country", country(conn))
  end

  defp ip(conn), do: header(conn, "cf-connecting-ip") || ip_to_string(conn.remote_ip)

  defp ip_to_string(ip), do: ip |> :inet.ntoa() |> to_string()

  defp country(conn) do
    case header(conn, "cf-ipcountry") do
      c when c in ["XX", "T1"] -> nil
      c -> c
    end
  end

  defp header(conn, name) do
    case get_req_header(conn, name) do
      [v | _] when v != "" -> v
      _ -> nil
    end
  end
end
