defmodule PortfolioWeb.BookshelfTest do
  use PortfolioWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "clicar num livro mostra título, autor e status" do
    {:ok, v, _} = live(build_conn(), "/pt")
    html = v |> element(~s(button[data-book-id="verne"])) |> render_click()
    assert html =~ "Voyage au centre de la Terre" and html =~ "Júlio Verne"
    assert has_element?(v, ~s(#fora-da-estante), "Júlio Verne")
    assert has_element?(v, ~s(button[data-book-id="verne"][aria-pressed="true"]))
    assert html =~ ~s(data-picked="verne")
  end

  test "clicar de novo devolve o livro" do
    {:ok, v, _} = live(build_conn(), "/pt")
    v |> element(~s(button[data-book-id="verne"])) |> render_click()
    html = v |> element(~s(button[data-book-id="verne"])) |> render_click()
    refute html =~ ~s(aria-pressed="true")
    assert html =~ ~s(data-picked="")
  end

  test "clicar em outro livro troca o escolhido" do
    {:ok, v, _} = live(build_conn(), "/pt")
    v |> element(~s(button[data-book-id="verne"])) |> render_click()
    html = v |> element(~s(button[data-book-id="mosq"])) |> render_click()
    assert html =~ "Alexandre Dumas"
    refute has_element?(v, ~s(button[data-book-id="verne"][aria-pressed="true"]))
  end

  test "id inexistente é ignorado sem quebrar" do
    {:ok, v, _} = live(build_conn(), "/pt")
    assert render_hook(v, "pick_book", %{"id" => "nope"}) =~ ~s(id="estante")
    assert has_element?(v, "#fora-da-estante", "clique num livro")
  end

  test "data-books é JSON com os campos da cena 3D" do
    {:ok, _v, html} = live(build_conn(), "/pt")
    [_, escaped] = Regex.run(~r/data-books="([^"]*)"/, html)
    [book | _] = escaped |> unescape() |> Jason.decode!()

    assert Map.keys(book) |> Enum.sort() ==
             ~w(author category color height id text_color title width)

    assert book["category"] in ~w(poetry prose technical)
  end

  test "três prateleiras na ordem poesia, prosa, técnicos, com etiquetas" do
    {:ok, _v, html} = live(build_conn(), "/pt")
    doc = LazyHTML.from_fragment(html)
    groups = LazyHTML.query(doc, ~s(#estante [role="group"][data-shelf]))

    assert groups |> Enum.map(&(LazyHTML.attribute(&1, "data-shelf") |> hd())) ==
             ~w(poetry prose technical)

    assert groups |> Enum.map(&(LazyHTML.attribute(&1, "aria-label") |> hd())) ==
             ["Poesia", "Prosa", "Técnicos"]

    assert LazyHTML.query(doc, ~s([data-shelf="technical"] button[data-book-id="eia"]))
           |> Enum.count() == 1

    assert LazyHTML.query(doc, ~s([data-shelf="poetry"] button[data-book-id="musset"]))
           |> Enum.count() == 1
  end

  test "etiquetas em inglês" do
    {:ok, v, _} = live(build_conn(), "/en")
    assert has_element?(v, ~s([data-shelf="poetry"][aria-label="Poetry"]))
    assert has_element?(v, ~s([data-shelf="prose"][aria-label="Prose"]))
    assert has_element?(v, ~s([data-shelf="technical"][aria-label="Technical"]))
  end

  test "clicar num livro técnico mostra título, autor e status" do
    {:ok, v, _} = live(build_conn(), "/pt")
    v |> element(~s([data-shelf="technical"] button[data-book-id="pragmatic"])) |> render_click()
    assert has_element?(v, "#fora-da-estante", "The Pragmatic Programmer")
    assert has_element?(v, "#fora-da-estante", "Andrew Hunt & David Thomas")
    assert has_element?(v, "#fora-da-estante .shelf-card-status", "lido")
  end

  defp unescape(s) do
    s
    |> String.replace("&quot;", "\"")
    |> String.replace("&amp;", "&")
    |> String.replace("&#39;", "'")
  end
end
