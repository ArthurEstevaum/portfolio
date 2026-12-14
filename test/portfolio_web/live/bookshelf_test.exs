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
             ~w(author color height id text_color title width)
  end

  defp unescape(s) do
    s
    |> String.replace("&quot;", "\"")
    |> String.replace("&amp;", "&")
    |> String.replace("&#39;", "'")
  end
end
