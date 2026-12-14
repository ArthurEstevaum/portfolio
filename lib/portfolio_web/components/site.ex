defmodule PortfolioWeb.Components.Site do
  @moduledoc """
  Peças do site na direção "Diário de bordo": cabeçalho, rodapé, saudação
  animada, gravuras em WebP e helpers de idioma/currículo.
  """
  use PortfolioWeb, :html

  alias PortfolioWeb.Plugs.Locale

  # Saudação decorativa: gira no cliente (hook `Greeting`), independe do idioma.
  @greetings ["Olá!", "Hello!", "Tere!", "¡Hola!", "Bonjour !", "Ciao!"]
  @greeting_interval_ms 2600

  # Dimensões nativas das gravuras usadas na página. A variante "-1280.webp" é
  # limitada à largura nativa (todas têm menos de 1280 px), então o srcset usa a
  # largura real; a altura serve para reservar espaço sem layout shift.
  @engravings %{
    "fig1-riou-viagem-ao-centro-da-terra-jangada-1867-limpa" => {875, 1288},
    "neuville-vinte-mil-leguas-nemo-no-leme-1871-limpa" => {892, 1295}
  }

  @doc "Caminho do currículo no idioma; cai no EN se o PDF do idioma não existir."
  @spec cv_path(String.t()) :: String.t()
  def cv_path(locale) do
    if locale in Locale.locales() and File.exists?(cv_file(locale)),
      do: "/cv/cv-#{locale}.pdf",
      else: "/cv/cv-en.pdf"
  end

  defp cv_file(locale),
    do: Application.app_dir(:portfolio, ["priv", "static", "cv", "cv-#{locale}.pdf"])

  @doc "Troca o prefixo de idioma de `path` mantendo o resto do caminho."
  @spec locale_path(String.t(), String.t()) :: String.t()
  def locale_path(path, locale) do
    rest =
      case String.split(path || "/", "/", trim: true) do
        [current | rest] -> if current in Locale.locales(), do: rest, else: [current | rest]
        [] -> []
      end

    "/" <> Enum.join([locale | rest], "/")
  end

  attr :locale, :string, required: true
  attr :presence_count, :integer, default: 0
  attr :current_path, :string, required: true

  def site_header(assigns) do
    assigns = assign(assigns, :locales, Locale.locales())

    ~H"""
    <header class="site-header">
      <a href={"/#{@locale}"} class="monogram" aria-label={gettext("Back to top")}>
        E<span class="accent">.</span>
      </a>
      <nav class="site-nav" aria-label={gettext("Sections")}>
        <a href={"/#{@locale}#projetos"}>{gettext("Projects")}</a>
        <a href={"/#{@locale}#estante"}>{gettext("Off the clock")}</a>
        <a href={"/#{@locale}#diario"}>{pgettext("nav", "Logbook")}</a>
        <a href={"/#{@locale}#contato"}>{gettext("Contact")}</a>
      </nav>
      <div class="header-tools">
        <span class="presence" data-presence-count={@presence_count}>
          {ngettext("%{count} person here now", "%{count} people here now", @presence_count)}
        </span>
        <div role="group" aria-label={gettext("Language")} class="lang-switch">
          <a
            :for={l <- @locales}
            href={locale_path(@current_path, l)}
            hreflang={l}
            lang={l}
            aria-current={l == @locale && "true"}
          >
            {l}
          </a>
        </div>
      </div>
    </header>
    """
  end

  def site_footer(assigns) do
    ~H"""
    <footer class="site-footer">
      <p>
        {gettext("made with Phoenix LiveView · deployed with Nix")} · {gettext(
          "IM Fell, EB Garamond and La Belle Aurore · public domain engravings"
        )}
      </p>
    </footer>
    """
  end

  attr :locale, :string, required: true

  @doc """
  Saudação com capitular. O servidor renderiza a saudação do idioma atual; o
  hook `Greeting` gira entre todas a cada #{@greeting_interval_ms} ms.
  """
  def greeting(assigns) do
    start = Enum.find_index(@greetings, &(&1 == greeting_for(assigns.locale)))
    {initial, rest} = split_initial(Enum.at(@greetings, start))

    assigns =
      assign(assigns,
        greetings: Jason.encode!(@greetings),
        start: start,
        interval: @greeting_interval_ms,
        initial: initial,
        rest: rest
      )

    ~H"""
    <span
      id="greeting"
      class="greeting"
      phx-hook="Greeting"
      phx-update="ignore"
      data-greetings={@greetings}
      data-start={@start}
      data-interval={@interval}
    >
      <span class="dropcap" data-initial>{@initial}</span><span data-rest>{@rest}</span>
    </span>
    """
  end

  defp greeting_for("pt"), do: "Olá!"
  defp greeting_for("et"), do: "Tere!"
  defp greeting_for(_), do: "Hello!"

  # "¡Hola!" vira capitular "¡H"; o resto começa na letra seguinte.
  defp split_initial("¡" <> _ = g), do: String.split_at(g, 2)
  defp split_initial(g), do: String.split_at(g, 1)

  attr :name, :string, required: true, doc: "nome-base da gravura em images/engravings"
  attr :alt, :string, required: true
  attr :sizes, :string, default: "(min-width: 900px) 420px, 100vw"
  attr :class, :string, default: nil
  attr :loading, :string, default: "lazy"

  def engraving(assigns) do
    {native_w, native_h} = Map.fetch!(@engravings, assigns.name)
    base = "/images/engravings/" <> assigns.name

    assigns =
      assign(assigns,
        src: base <> "-640.webp",
        srcset: "#{base}-640.webp 640w, #{base}-1280.webp #{native_w}w",
        height: round(native_h * 640 / native_w)
      )

    ~H"""
    <img
      src={@src}
      srcset={@srcset}
      sizes={@sizes}
      alt={@alt}
      width="640"
      height={@height}
      loading={@loading}
      decoding="async"
      class={@class}
    />
    """
  end

  @doc "Numeral romano (1..3999) seguido de ponto, como nos cards de projeto."
  @spec roman(pos_integer()) :: String.t()
  def roman(n) when n in 1..3999, do: do_roman(n, "") <> "."

  @numerals [
    {1000, "M"},
    {900, "CM"},
    {500, "D"},
    {400, "CD"},
    {100, "C"},
    {90, "XC"},
    {50, "L"},
    {40, "XL"},
    {10, "X"},
    {9, "IX"},
    {5, "V"},
    {4, "IV"},
    {1, "I"}
  ]

  defp do_roman(0, acc), do: acc

  defp do_roman(n, acc) do
    {value, letters} = Enum.find(@numerals, fn {v, _} -> v <= n end)
    do_roman(n - value, acc <> letters)
  end
end
