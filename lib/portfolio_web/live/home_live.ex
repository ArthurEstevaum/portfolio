defmodule PortfolioWeb.HomeLive do
  use PortfolioWeb, :live_view

  import PortfolioWeb.Components.{Bookshelf, Site, Stamps}

  alias Portfolio.{Content, Logbook, Music, RecifeTime}
  alias Portfolio.Logbook.Kinds
  alias PortfolioWeb.Presence

  # Gravura opcional por projeto (o card do artboard só tem figura no primeiro).
  @project_figures %{"beholder" => "neuville-vinte-mil-leguas-nemo-no-leme-1871-limpa"}

  @recent_stamps 4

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
       now: split_now(Content.now(locale)),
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

  # O "há quanto tempo" da última música é recalculado com o mesmo relógio.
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

  # now.md: lista do "agora" e, num parágrafo que começa em negrito
  # ("**Trilha de trabalho:** ..."), a trilha. Separa as duas colunas.
  defp split_now(entry) do
    case Regex.run(~r{<p>\s*<strong>(.+?):?\s*</strong>\s*(.*?)</p>}s, entry.body_html,
           return: :index
         ) do
      [{start, len}, {t_start, t_len}, {b_start, b_len}] ->
        html = entry.body_html

        %{
          entry: entry,
          list_html:
            binary_part(html, 0, start) <>
              binary_part(html, start + len, byte_size(html) - start - len),
          trail_title: html |> binary_part(t_start, t_len) |> String.trim_trailing(":"),
          trail_html: binary_part(html, b_start, b_len)
        }

      nil ->
        %{entry: entry, list_html: entry.body_html, trail_title: nil, trail_html: nil}
    end
  end

  # "Artista — Música" e, menor, o álbum. Texto da API, sempre escapado.
  attr :track, :map, required: true

  defp music_track(assigns) do
    ~H"""
    <p class="music-track">
      <span :if={@track.artist} class="music-artist">{@track.artist}</span>
      <span :if={@track.artist && @track.title}> — </span>
      <cite :if={@track.title} class="music-title">{@track.title}</cite>
    </p>
    <p :if={@track.album} class="music-album">{@track.album}</p>
    """
  end
end
