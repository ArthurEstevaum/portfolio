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
             secure: Application.get_env(:portfolio, :secure_cookies, false),
             same_site: "Lax"
           )}
      end

    conn
    |> put_new_value("visitor_id", visitor_id)
    |> put_new_value("ip", ip(conn))
    |> put_new_value("city", city(conn))
    |> put_new_value("country", country(conn))
  end

  # Só escreve quando muda, para não reenviar o Set-Cookie da session à toa.
  defp put_new_value(conn, key, value) do
    if get_session(conn, key) == value, do: conn, else: put_session(conn, key, value)
  end

  defp ip(conn), do: header(conn, "cf-connecting-ip") || ip_to_string(conn.remote_ip)

  defp ip_to_string(ip), do: ip |> :inet.ntoa() |> to_string()

  # Os cabeçalhos cf-* só são confiáveis atrás da Cloudflare; se o container
  # for alcançado direto, qualquer um os forja. Por isso sanitizamos.
  defp country(conn) do
    case header(conn, "cf-ipcountry") do
      c when c in ["XX", "T1"] -> nil
      c when is_binary(c) -> if Regex.match?(~r/\A[A-Z]{2}\z/, c), do: c
      _ -> nil
    end
  end

  defp city(conn) do
    with c when is_binary(c) <- header(conn, "cf-ipcity"),
         true <- String.valid?(c) do
      c
      |> String.replace(~r/[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/u, "")
      |> String.trim()
      |> String.slice(0, 64)
      |> case do
        "" -> nil
        c -> c
      end
    else
      _ -> nil
    end
  end

  defp header(conn, name) do
    case get_req_header(conn, name) do
      [v | _] when v != "" -> v
      _ -> nil
    end
  end
end
