defmodule PortfolioWeb.LogbookLive do
  @moduledoc "/:locale/diario: todos os carimbos, agrupados por dia em Recife."
  use PortfolioWeb, :live_view

  import PortfolioWeb.Components.Stamps

  alias Portfolio.Logbook
  alias PortfolioWeb.Presence

  @per_page 50

  @impl true
  def mount(_params, session, socket) do
    if connected?(socket) do
      Presence.join(session["visitor_id"])
      Phoenix.PubSub.subscribe(Portfolio.PubSub, "logbook")
    end

    {:ok,
     assign(socket,
       page_title: gettext("Logbook"),
       presence_count: Presence.count()
     )}
  end

  @impl true
  def handle_params(params, uri, socket) do
    {:noreply,
     socket
     |> assign(:current_path, URI.parse(uri).path)
     |> load_page(parse_page(params["page"]))}
  end

  @impl true
  def handle_info({:new_stamp, _stamp}, socket) do
    # Só a primeira página mostra os mais recentes; recarrega para reagrupar.
    if socket.assigns.page == 1,
      do: {:noreply, load_page(socket, 1)},
      else: {:noreply, socket}
  end

  def handle_info(%{event: "presence_diff"}, socket) do
    {:noreply, assign(socket, :presence_count, Presence.count())}
  end

  defp load_page(socket, page) do
    days = Logbook.by_day(page, @per_page)
    count = days |> Enum.map(fn {_, stamps} -> length(stamps) end) |> Enum.sum()
    assign(socket, page: page, days: days, more?: count == @per_page)
  end

  defp parse_page(nil), do: 1

  defp parse_page(page) do
    case Integer.parse(page) do
      {n, ""} when n >= 1 -> n
      _ -> 1
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app
      flash={@flash}
      locale={@locale}
      current_path={@current_path}
      presence_count={@presence_count}
    >
      <section id="diario" class="logbook-section">
        <header class="section-head">
          <h1>{gettext("Logbook")}</h1>
          <p class="section-sub">
            {gettext("every stamp left by visitors, day by day (Recife time)")}
          </p>
        </header>

        <p :if={@days == []} class="stamps-empty">{gettext("No stamps yet. Be the first!")}</p>

        <article :for={{day, stamps} <- @days} class="logbook-day" data-day={Date.to_iso8601(day)}>
          <h2><time datetime={Date.to_iso8601(day)}>{Date.to_iso8601(day)}</time></h2>
          <div class="stamp-grid">
            <.stamp :for={s <- stamps} stamp={s} />
          </div>
        </article>

        <nav class="logbook-pages" aria-label={gettext("Pages")}>
          <.link :if={@page > 1} patch={page_path(@locale, @page - 1)}>
            ← {gettext("newer")}
          </.link>
          <.link :if={@more?} patch={page_path(@locale, @page + 1)}>
            {gettext("older")} →
          </.link>
          <.link navigate={"/#{@locale}#diario"}>{gettext("back to the home page")}</.link>
        </nav>
      </section>
    </Layouts.app>
    """
  end

  defp page_path(locale, 1), do: "/#{locale}/diario"
  defp page_path(locale, page), do: "/#{locale}/diario?page=#{page}"
end
