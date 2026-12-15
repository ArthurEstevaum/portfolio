defmodule PortfolioWeb.Components.Bookshelf do
  @moduledoc """
  Estante 2D renderizada no servidor ("Fora do expediente"). Funciona sem JS;
  o hook `Bookshelf3D` a enriquece com a cena 3D, desenhada em `#estante-3d`
  (`phx-update="ignore"`, para o canvas sobreviver aos patches). O slot
  `:aside` vira uma coluna ao lado (a estante e o card ficam à esquerda).
  """
  use PortfolioWeb, :html

  alias Portfolio.Content

  @scene_keys ~w(id category title author color text_color height width)a

  attr :books, :list, required: true, doc: "resultado de Content.books/1"
  attr :picked, :string, default: nil, doc: "id do livro fora da estante, ou nil"

  slot :aside,
    doc: "painel ao lado da estante (a música); sem ele a estante ocupa a largura toda"

  def bookshelf(assigns) do
    assigns =
      assign(assigns,
        books_json: assigns.books |> Enum.map(&Map.take(&1, @scene_keys)) |> Jason.encode!(),
        book: Enum.find(assigns.books, &(&1.id == assigns.picked)),
        shelves: Content.group_shelves(assigns.books)
      )

    ~H"""
    <section
      id="estante"
      class="shelf-section"
      phx-hook="Bookshelf3D"
      data-books={@books_json}
      data-picked={@picked || ""}
    >
      <header class="section-head">
        <h2>{gettext("Off the clock")}</h2>
        <p class="section-sub">{gettext("click a book to take it off the shelf")}</p>
      </header>

      <div class={["shelf-layout", @aside != [] && "has-aside"]}>
        <div class="shelf-main">
          <div class="shelf-case">
            <div id="estante-3d" class="shelf-3d" phx-update="ignore"></div>
            <div class="shelf-stack" data-shelf-2d>
              <div
                :for={{category, books} <- @shelves}
                class="shelf-tier"
                role="group"
                aria-label={shelf_label(category)}
                data-shelf={category}
              >
                <div class="shelf-scroll">
                  <div class="shelf-row">
                    <button
                      :for={b <- books}
                      type="button"
                      class="book-spine"
                      data-book-id={b.id}
                      phx-click="pick_book"
                      phx-value-id={b.id}
                      aria-pressed={to_string(b.id == @picked)}
                      aria-label={"#{b.title}, #{b.author}"}
                      style={"height:#{b.height}px;width:#{b.width}px;background:#{b.color};color:#{b.text_color}"}
                    >
                      <span class="spine-band spine-band-top" aria-hidden="true"></span>
                      <span class="spine-band spine-band-bottom" aria-hidden="true"></span>
                      <span class="spine-title" style={"font-size:#{spine_font_px(b)}px"}>
                        {b.title}
                      </span>
                    </button>
                  </div>
                </div>
                <div class="shelf-board">
                  <span class="shelf-label" aria-hidden="true">{shelf_label(category)}</span>
                </div>
              </div>
            </div>
          </div>

          <aside id="fora-da-estante" class="shelf-card" aria-live="polite">
            <svg class="shelf-card-seal" width="22" height="22" viewBox="0 0 22 22" aria-hidden="true">
              <circle cx="11" cy="11" r="8" fill="#B08A3E" />
              <circle cx="8" cy="8" r="3" fill="#E8D29A" />
            </svg>
            <p class="shelf-card-label">{gettext("off the shelf")}</p>
            <%= if @book do %>
              <p class="shelf-card-title">{@book.title}</p>
              <p class="shelf-card-author">{@book.author}</p>
              <p class="shelf-card-status">{@book.status}</p>
            <% else %>
              <p class="shelf-card-hint">{gettext("click a book to take it off the shelf")}</p>
            <% end %>
          </aside>
        </div>

        <div :if={@aside != []} class="shelf-aside">
          {render_slot(@aside)}
        </div>
      </div>
    </section>
    """
  end

  # Títulos longos encolhem para caber em ~66% da lombada (como na cena 3D).
  defp spine_font_px(%{title: title, height: height, width: width}) do
    fit = height * 0.66 / (String.length(title) * 0.5)
    fit |> min(13.0) |> min(width * 0.42) |> max(8.5) |> Float.round(1)
  end

  @doc "Etiqueta traduzida da prateleira."
  def shelf_label(:poetry), do: gettext("Poetry")
  def shelf_label(:prose), do: gettext("Prose")
  def shelf_label(:technical), do: gettext("Technical")
end
