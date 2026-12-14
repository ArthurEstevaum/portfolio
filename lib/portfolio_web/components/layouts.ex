defmodule PortfolioWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use PortfolioWeb, :html

  alias PortfolioWeb.Components.Site

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Moldura da página na direção "Diário de bordo": papel, borda dupla,
  cabeçalho e rodapé do site.

  ## Examples

      <Layouts.app flash={@flash} locale={@locale} current_path={@current_path}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :locale, :string, required: true
  attr :current_path, :string, required: true
  attr :presence_count, :integer, default: 0

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <div class="paper">
      <div class="frame">
        <svg class="seal" width="150" height="150" viewBox="0 0 150 150" aria-hidden="true">
          <circle
            cx="75"
            cy="75"
            r="58"
            fill="none"
            stroke="#6B4A2A"
            stroke-width="9"
            stroke-dasharray="120 6 60 4 200 8"
          />
          <circle cx="75" cy="75" r="50" fill="none" stroke="#6B4A2A" stroke-width="2" />
        </svg>
        <Site.site_header
          locale={@locale}
          presence_count={@presence_count}
          current_path={@current_path}
        />
        <main>
          {render_slot(@inner_block)}
        </main>
        <Site.site_footer />
      </div>
    </div>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end
end
