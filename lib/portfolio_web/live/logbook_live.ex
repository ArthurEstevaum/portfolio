defmodule PortfolioWeb.LogbookLive do
  use PortfolioWeb, :live_view

  alias PortfolioWeb.Presence

  @impl true
  def mount(_params, session, socket) do
    if connected?(socket), do: Presence.join(session["visitor_id"])
    {:ok, assign(socket, presence_count: Presence.count())}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    {:noreply, assign(socket, :current_path, URI.parse(uri).path)}
  end

  @impl true
  def handle_info(%{event: "presence_diff"}, socket) do
    {:noreply, assign(socket, :presence_count, Presence.count())}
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
    </Layouts.app>
    """
  end
end
