defmodule PortfolioWeb.HomeLive do
  use PortfolioWeb, :live_view

  import PortfolioWeb.Components.Site

  alias Portfolio.{Content, RecifeTime}
  alias PortfolioWeb.Presence

  # Gravura opcional por projeto (o card do artboard só tem figura no primeiro).
  @project_figures %{"beholder" => "neuville-vinte-mil-leguas-nemo-no-leme-1871-limpa"}

  @impl true
  def mount(_params, session, socket) do
    locale = socket.assigns.locale

    if connected?(socket) do
      schedule_tick()
      Presence.join(session["visitor_id"])
    end

    {:ok,
     assign(socket,
       page_title: gettext("Backend developer in Elixir"),
       projects: Content.projects(locale),
       now: split_now(Content.now(locale)),
       clock: clock(),
       presence_count: Presence.count(),
       cv_path: cv_path(locale),
       project_figures: @project_figures
     )}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    {:noreply, assign(socket, :current_path, URI.parse(uri).path)}
  end

  @impl true
  def handle_info(%{event: "presence_diff"}, socket) do
    {:noreply, assign(socket, :presence_count, Presence.count())}
  end

  def handle_info(:tick, socket) do
    schedule_tick()
    {:noreply, assign(socket, :clock, clock())}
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
end
