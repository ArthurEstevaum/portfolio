defmodule PortfolioWeb.HomeLive do
  use PortfolioWeb, :live_view

  import PortfolioWeb.Components.{Bookshelf, Site, Stamps}

  alias Portfolio.{Content, Logbook, Music, RecifeTime}
  alias Portfolio.Logbook.Kinds
  alias PortfolioWeb.Presence

  # Gravura opcional por projeto (o card do artboard só tem figura no primeiro).
  @project_figures %{"beholder" => "neuville-vinte-mil-leguas-nemo-no-leme-1871-limpa"}

  @recent_stamps 4

  # Quantas escutas recentes o painel "Trilha" mostra.
  @recent_listens 5

  @impl true
  def mount(_params, session, socket) do
    locale = socket.assigns.locale

    if connected?(socket) do
      schedule_tick()
      Presence.join(session["visitor_id"])
      Phoenix.PubSub.subscribe(Portfolio.PubSub, "logbook")
      Music.subscribe()
    end

    recent = Logbook.recent(@recent_stamps)

    socket =
      socket
      |> assign(visitor: visitor(session), stamped?: false, kinds: Kinds.all())
      |> assign(:any_stamps?, recent != [])
      |> stream(:stamps, recent)

    {:ok,
     assign(socket,
       page_title: gettext("Backend developer in Elixir"),
       projects: Content.projects(locale),
       now: Content.now(locale),
       clock: clock(),
       utc_now: DateTime.utc_now(),
       music: Music.current(),
       presence_count: Presence.count(),
       cv_path: cv_path(locale),
       project_figures: @project_figures,
       books: Content.books(locale),
       picked: nil
     )}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    {:noreply, assign(socket, :current_path, URI.parse(uri).path)}
  end

  @impl true
  def handle_event("stamp", %{"kind" => kind}, socket) do
    case Logbook.stamp(socket.assigns.visitor, kind) do
      # O próprio carimbo chega pelo broadcast, como para os outros visitantes.
      {:ok, _stamp} -> {:noreply, assign(socket, :stamped?, true)}
      {:error, :already_stamped_today} -> {:noreply, assign(socket, :stamped?, true)}
      {:error, %Ecto.Changeset{}} -> {:noreply, socket}
    end
  end

  def handle_event("pick_book", %{"id" => id}, socket) do
    %{books: books, picked: picked} = socket.assigns

    picked =
      cond do
        id == picked -> nil
        Enum.any?(books, &(&1.id == id)) -> id
        true -> picked
      end

    {:noreply, assign(socket, :picked, picked)}
  end

  @impl true
  def handle_info({:new_stamp, stamp}, socket) do
    {:noreply,
     socket
     |> assign(:any_stamps?, true)
     |> stream_insert(:stamps, stamp, at: 0, limit: @recent_stamps)}
  end

  def handle_info(%{event: "presence_diff"}, socket) do
    {:noreply, assign(socket, :presence_count, Presence.count())}
  end

  def handle_info({:music, music}, socket) do
    {:noreply, assign(socket, music: music, utc_now: DateTime.utc_now())}
  end

  # O "há quanto tempo" das últimas músicas é recalculado com o mesmo relógio.
  def handle_info(:tick, socket) do
    schedule_tick()
    {:noreply, assign(socket, clock: clock(), utc_now: DateTime.utc_now())}
  end

  # O IP fica só na memória do processo (assigns), nunca é renderizado.
  defp visitor(session) do
    %{
      id: session["visitor_id"],
      ip: session["ip"],
      city: session["city"],
      country: session["country"]
    }
  end

  # Relógio de Recife atualizado a cada minuto, alinhado à virada do minuto.
  defp schedule_tick do
    %NaiveDateTime{second: s, microsecond: {us, _}} = RecifeTime.now()
    Process.send_after(self(), :tick, 60_000 - s * 1000 - div(us, 1000))
  end

  defp clock, do: Calendar.strftime(RecifeTime.now(), "%H:%M")

  # Painel "Trilha", ao lado da estante: tocando agora, ouvidas recentemente,
  # mais ouvidos no mês e o link do perfil. aria-live no contêiner inteiro.
  attr :music, :map, required: true
  attr :utc_now, DateTime, required: true

  defp music_panel(assigns) do
    assigns = assign(assigns, :recent, recent_listens(assigns.music))

    ~H"""
    <div id="musica" class="music" aria-live="polite">
      <h3 class="music-head">{gettext("Soundtrack")}</h3>
      <div :if={@music.now_playing} id="musica-now" class="music-entry">
        <p class="music-label">
          <span class="eq" aria-hidden="true"><span></span><span></span><span></span></span>
          {gettext("playing now")}
        </p>
        <.music_track track={@music.now_playing} />
      </div>
      <div :if={@recent != []} id="musica-recent" class="music-entry">
        <p class="music-label" id="musica-recent-label">{gettext("recently played")}</p>
        <ol class="music-recent" aria-labelledby="musica-recent-label">
          <li :for={listen <- @recent} class="music-listen">
            <.music_track track={listen.track} />
            <time class="music-when" datetime={DateTime.to_iso8601(listen.listened_at)}>
              {PortfolioWeb.RelativeTime.ago(listen.listened_at, @utc_now)}
            </time>
          </li>
        </ol>
      </div>
      <div :if={@music.top_artists != []} id="musica-top" class="music-entry">
        <p class="music-label">{gettext("most played this month")}</p>
        <ol class="music-top">
          <li :for={artist <- @music.top_artists}>{artist.name}</li>
        </ol>
      </div>
      <a
        id="musica-link"
        class="music-link"
        href={@music.profile_url}
        target="_blank"
        rel="noopener noreferrer"
      >
        {gettext("see on ListenBrainz")} ↗
      </a>
    </div>
    """
  end

  # Até @recent_listens escutas. Se a mais recente for a faixa tocando agora,
  # ela já aparece em cima: sai da lista antes do corte (o Poller busca uma a
  # mais justamente para isso).
  defp recent_listens(%{now_playing: playing, recent: recent}) do
    recent =
      case recent do
        [%{track: track} | rest] when not is_nil(playing) ->
          if same_track?(track, playing), do: rest, else: recent

        _ ->
          recent
      end

    Enum.take(recent, @recent_listens)
  end

  defp same_track?(a, b), do: a.artist == b.artist and a.title == b.title

  @doc """
  Mostra o álbum só quando ele acrescenta algo: existe e é diferente do título
  e do artista (ignorando maiúsculas e espaços nas pontas). Singles costumam
  vir com o álbum igual ao nome da música.
  """
  @spec show_album?(map()) :: boolean()
  def show_album?(%{album: album} = track) when is_binary(album) do
    album = normalize(album)
    album != "" and album != normalize(track.title) and album != normalize(track.artist)
  end

  def show_album?(_track), do: false

  defp normalize(text) when is_binary(text), do: text |> String.trim() |> String.downcase()
  defp normalize(_), do: nil

  # "Artista — Música" e, menor, o álbum. Texto da API, sempre escapado.
  attr :track, :map, required: true

  defp music_track(assigns) do
    ~H"""
    <p class="music-track">
      <span :if={@track.artist} class="music-artist">{@track.artist}</span>
      <span :if={@track.artist && @track.title}> — </span>
      <cite :if={@track.title} class="music-title">{@track.title}</cite>
    </p>
    <p :if={show_album?(@track)} class="music-album">{@track.album}</p>
    """
  end
end
