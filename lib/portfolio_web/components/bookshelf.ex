defmodule PortfolioWeb.Components.Bookshelf do
  @moduledoc """
  Estante 2D renderizada no servidor ("Fora do expediente"). Funciona sem JS;
  o hook `Bookshelf3D` a enriquece com a cena 3D, desenhada em `#estante-3d`
  (`phx-update="ignore"`, para o canvas sobreviver aos patches).
  """
  use PortfolioWeb, :html

  @scene_keys ~w(id title author color text_color height width)a

  attr :books, :list, required: true, doc: "resultado de Content.books/1"
  attr :picked, :string, default: nil, doc: "id do livro fora da estante, ou nil"

  def bookshelf(assigns) do
    assigns =
      assign(assigns,
        books_json: assigns.books |> Enum.map(&Map.take(&1, @scene_keys)) |> Jason.encode!(),
        book: Enum.find(assigns.books, &(&1.id == assigns.picked))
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

      <div class="shelf-layout">
        <div class="shelf-case">
          <div id="estante-3d" class="shelf-3d" phx-update="ignore"></div>
          <div class="shelf-scroll">
            <div class="shelf-row" data-shelf-2d>
              <button
                :for={b <- @books}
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
                <span class="spine-title">{b.title}</span>
              </button>
            </div>
          </div>
          <div class="shelf-board"></div>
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
    </section>
    """
  end
end
