defmodule PortfolioWeb.Components.Stamps do
  @moduledoc """
  Carimbos do diário: `<.stamp>` (gravura em SVG + legenda) e
  `<.stamp_picker>` (um botão por tipo de carimbo).
  """
  use PortfolioWeb, :html

  alias Portfolio.RecifeTime

  attr :stamp, :map, required: true, doc: "um %Portfolio.Logbook.Stamp{}"
  attr :id, :string, default: nil

  @doc "Carimbo levemente torto (rotação e deslocamento sorteados) com legenda."
  def stamp(assigns) do
    s = assigns.stamp

    assigns =
      assign(assigns,
        transform: "rotate(#{s.rotation}deg) translate(#{s.offset_x}px, #{s.offset_y}px)",
        caption: caption(s)
      )

    ~H"""
    <figure id={@id} class="stamp" data-stamp-id={@stamp.id}>
      <img
        src={"/images/stamps/#{@stamp.kind}.svg"}
        alt={kind_name(@stamp.kind)}
        width="120"
        height="120"
        loading="lazy"
        style={"transform: #{@transform}"}
      />
      <figcaption>{@caption}</figcaption>
    </figure>
    """
  end

  attr :kinds, :list, required: true
  attr :disabled, :boolean, default: false

  @doc "Seletor de carimbo: botões `phx-click=\"stamp\"` com `phx-value-kind`."
  def stamp_picker(assigns) do
    ~H"""
    <div class="stamp-picker" data-stamped={@disabled && "true"}>
      <p class="stamp-picker-label">
        {if @disabled,
          do: gettext("Stamp recorded. Come back tomorrow!"),
          else: gettext("Pick a stamp for the logbook:")}
      </p>
      <div class="stamp-picker-buttons">
        <button
          :for={kind <- @kinds}
          type="button"
          phx-click="stamp"
          phx-value-kind={kind}
          aria-label={kind_name(kind)}
          title={kind_name(kind)}
          disabled={@disabled}
        >
          <img src={"/images/stamps/#{kind}.svg"} alt="" width="56" height="56" />
        </button>
      </div>
    </div>
    """
  end

  @doc "Nome traduzido de um tipo de carimbo."
  @spec kind_name(atom | String.t()) :: String.t()
  def kind_name(kind) when is_atom(kind), do: kind_name(Atom.to_string(kind))
  def kind_name("anchor"), do: gettext("Anchor")
  def kind_name("compass"), do: gettext("Compass")
  def kind_name("balloon"), do: gettext("Balloon")
  def kind_name("octopus"), do: gettext("Octopus")
  def kind_name("diving_bell"), do: gettext("Diving bell")
  def kind_name("ice_yacht"), do: gettext("Ice yacht")
  def kind_name("elephant"), do: gettext("Steam elephant")
  def kind_name("nautilus"), do: gettext("Nautilus")

  defp caption(%{city: city, country_code: country} = s) do
    time = s.inserted_at |> RecifeTime.to_local() |> Calendar.strftime("%H:%M")

    case place(city, country) do
      nil -> gettext("a traveller from somewhere…")
      place -> gettext("a traveller from %{city} passed by at %{time}", city: place, time: time)
    end
  end

  defp place(city, _) when city not in [nil, ""], do: city
  defp place(_, country) when country not in [nil, ""], do: country
  defp place(_, _), do: nil
end
