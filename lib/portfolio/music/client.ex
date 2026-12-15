defmodule Portfolio.Music.Client do
  @moduledoc """
  Cliente HTTP da API pública do ListenBrainz (sem token).

  Só faz a requisição e transforma a resposta; não guarda estado. Todo texto
  vindo da API passa por `sanitize/1`. Cada função devolve `{:ok, valor}` ou
  `{:error, motivo}` e nunca levanta exceção por erro esperado (rede, status,
  JSON inválido, formato inesperado).
  """

  @base_url "https://api.listenbrainz.org"
  @timeout 5_000
  @max_graphemes 120

  @type track :: %{artist: String.t() | nil, title: String.t() | nil, album: String.t() | nil}
  @type listen :: %{track: track(), listened_at: DateTime.t()}
  @type artist :: %{name: String.t(), count: non_neg_integer()}

  @doc "Faixa tocando agora, ou `nil`."
  @spec playing_now(String.t(), keyword()) :: {:ok, track() | nil} | {:error, term()}
  def playing_now(user, opts \\ []) do
    with {:ok, body} <- get("/1/user/#{encode(user)}/playing-now", [], opts),
         {:ok, listens} <- listens(body) do
      {:ok, listens |> List.first() |> track_of()}
    end
  end

  @doc """
  Últimas `count` escutas registradas, da mais recente para a mais antiga.
  Itens malformados (sem horário válido, sem artista nem título) são ignorados.
  """
  @spec recent_listens(String.t(), pos_integer(), keyword()) ::
          {:ok, [listen()]} | {:error, term()}
  def recent_listens(user, count, opts \\ []) do
    with {:ok, body} <- get("/1/user/#{encode(user)}/listens", [count: count], opts),
         {:ok, listens} <- listens(body) do
      {:ok, listens |> Enum.flat_map(&listen_of/1) |> Enum.take(count)}
    end
  end

  @doc "Até 3 artistas mais ouvidos no mês. 204 (ainda sem estatísticas) vira `[]`."
  @spec top_artists(String.t(), keyword()) :: {:ok, [artist()]} | {:error, term()}
  def top_artists(user, opts \\ []) do
    case get("/1/stats/user/#{encode(user)}/artists", [range: "this_month", count: 3], opts) do
      {:ok, :no_content} -> {:ok, []}
      {:ok, %{"payload" => %{"artists" => artists}}} when is_list(artists) -> artists_of(artists)
      {:ok, _} -> {:error, :unexpected_format}
      error -> error
    end
  end

  @doc """
  Limpa um texto vindo da API: descarta bytes UTF-8 inválidos, caracteres de
  controle e de formatação bidirecional, apara e corta em #{@max_graphemes}
  graphemes. Vazio ou não-string vira `nil`.
  """
  @spec sanitize(term()) :: String.t() | nil
  def sanitize(value) when is_binary(value) do
    value
    |> String.replace_invalid("")
    |> String.replace(~r/[\p{Cc}\x{200E}\x{200F}\x{202A}-\x{202E}\x{2066}-\x{2069}]/u, "")
    |> String.trim()
    |> String.slice(0, @max_graphemes)
    |> case do
      "" -> nil
      clean -> clean
    end
  end

  def sanitize(_), do: nil

  @doc """
  Opções de conexão. Na imagem do Nix os certificados ficam em
  `SSL_CERT_FILE`, fora dos caminhos que o OTP procura sozinho, então o
  bundle é passado explicitamente quando o arquivo existe.
  """
  @spec connect_options(String.t() | nil) :: keyword()
  def connect_options(cert_file) do
    if is_binary(cert_file) and cert_file != "" and File.regular?(cert_file),
      do: [timeout: @timeout, transport_opts: [cacertfile: cert_file]],
      else: [timeout: @timeout]
  end

  defp get(path, params, opts) do
    req_options =
      :portfolio
      |> Application.get_env(Portfolio.Music, [])
      |> Keyword.get(:req_options, [])
      |> Keyword.merge(opts)

    [
      base_url: @base_url,
      url: path,
      params: params,
      retry: false,
      decode_body: false,
      receive_timeout: @timeout,
      connect_options: connect_options(System.get_env("SSL_CERT_FILE"))
    ]
    |> Keyword.merge(req_options)
    |> Req.get()
    |> case do
      {:ok, %Req.Response{status: 204}} -> {:ok, :no_content}
      {:ok, %Req.Response{status: 200, body: body}} -> decode(body)
      {:ok, %Req.Response{status: status}} -> {:error, {:status, status}}
      {:error, exception} -> {:error, exception}
    end
  end

  defp decode(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, %{} = map} -> {:ok, map}
      {:ok, _} -> {:error, :unexpected_format}
      {:error, error} -> {:error, error}
    end
  end

  defp decode(_), do: {:error, :unexpected_format}

  defp listens(%{"payload" => %{"listens" => listens}}) when is_list(listens), do: {:ok, listens}
  defp listens(_), do: {:error, :unexpected_format}

  defp track_of(%{"track_metadata" => %{} = meta}) do
    track = %{
      artist: sanitize(meta["artist_name"]),
      title: sanitize(meta["track_name"]),
      album: sanitize(meta["release_name"])
    }

    if track.artist || track.title, do: track
  end

  defp track_of(_), do: nil

  defp listen_of(%{"listened_at" => ts} = listen) when is_integer(ts) do
    with {:ok, at} <- DateTime.from_unix(ts),
         %{} = track <- track_of(listen) do
      [%{track: track, listened_at: at}]
    else
      _ -> []
    end
  end

  defp listen_of(_), do: []

  defp artists_of(artists) do
    artists
    |> Enum.flat_map(fn
      %{"artist_name" => name, "listen_count" => count} when is_integer(count) and count >= 0 ->
        case sanitize(name) do
          nil -> []
          name -> [%{name: name, count: count}]
        end

      _ ->
        []
    end)
    |> Enum.take(3)
    |> then(&{:ok, &1})
  end

  defp encode(user), do: URI.encode(user, &URI.char_unreserved?/1)
end
