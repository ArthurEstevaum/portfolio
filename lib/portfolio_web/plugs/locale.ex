defmodule PortfolioWeb.Plugs.Locale do
  @moduledoc """
  Resolução e validação de locale.

  Como plug (no escopo `/:locale`): valida `params["locale"]`; se inválido,
  redireciona para o mesmo caminho no locale resolvido. Se válido, grava
  assign, session e cookie. Como `on_mount`, aplica o locale ao Gettext.
  """
  import Plug.Conn

  @locales ~w(pt en et)
  @default "en"
  @cookie "locale"
  @cookie_max_age 60 * 60 * 24 * 365

  def locales, do: @locales

  def init(opts), do: opts

  def call(%Plug.Conn{params: %{"locale" => locale}} = conn, _opts) when locale in @locales do
    Gettext.put_locale(PortfolioWeb.Gettext, locale)

    conn
    |> assign(:locale, locale)
    |> put_session_if_changed("locale", locale)
    |> put_resp_cookie(@cookie, locale, max_age: @cookie_max_age, path: "/", same_site: "Lax")
  end

  def call(%Plug.Conn{path_info: [_unknown | rest]} = conn, _opts) do
    query = if conn.query_string in [nil, ""], do: "", else: "?" <> conn.query_string
    path = "/" <> Enum.join([resolve(conn) | rest], "/")

    conn
    |> Phoenix.Controller.redirect(to: path <> query)
    |> halt()
  end

  defp put_session_if_changed(conn, key, value) do
    if get_session(conn, key) == value, do: conn, else: put_session(conn, key, value)
  end

  @doc "Cookie válido, depois Accept-Language (com q-values), depois `en`."
  def resolve(conn) do
    cookie_locale(conn) || header_locale(conn) || @default
  end

  defp cookie_locale(conn) do
    conn = fetch_cookies(conn)

    case conn.cookies[@cookie] do
      locale when locale in @locales -> locale
      _ -> nil
    end
  end

  defp header_locale(conn) do
    conn
    |> get_req_header("accept-language")
    |> Enum.flat_map(&String.split(&1, ","))
    |> Enum.with_index()
    |> Enum.map(fn {part, idx} -> parse_part(part, idx) end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(fn {q, idx, _} -> {-q, idx} end)
    |> Enum.find_value(fn {q, _, lang} -> if q > 0 and lang in @locales, do: lang end)
  end

  defp parse_part(part, idx) do
    [tag | params] = part |> String.trim() |> String.split(";")

    q =
      Enum.find_value(params, 1.0, fn p ->
        case String.split(String.trim(p), "=") do
          ["q", v] ->
            case Float.parse(v) do
              {f, _} -> f
              :error -> 0.0
            end

          _ ->
            nil
        end
      end)

    case tag |> String.trim() |> String.downcase() |> String.split("-") do
      [""] -> nil
      [lang | _] -> {q, idx, lang}
    end
  end

  def on_mount(:put_locale, params, session, socket) do
    locale =
      cond do
        params["locale"] in @locales -> params["locale"]
        session["locale"] in @locales -> session["locale"]
        true -> @default
      end

    Gettext.put_locale(PortfolioWeb.Gettext, locale)
    {:cont, Phoenix.Component.assign(socket, :locale, locale)}
  end
end
