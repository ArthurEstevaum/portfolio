defmodule Portfolio.ContentTest do
  use ExUnit.Case, async: true

  alias Portfolio.Content
  alias Portfolio.Content.Entry

  test "projetos em pt vêm na ordem do front matter" do
    assert Enum.map(Content.projects("pt"), & &1.id) == ~w(beholder gravador kmp hermex)
    assert Enum.all?(Content.projects("pt"), &(not &1.fallback?))
  end

  test "entrada sem tradução em et cai em en (ou pt se faltar en) com fallback?" do
    [b | rest] = Content.projects("et")
    assert b.id == "beholder"
    assert b.fallback? and b.locale == "en"
    assert Enum.all?(rest, &(&1.fallback? and &1.locale == "pt"))
    assert Enum.map([b | rest], & &1.id) == ~w(beholder gravador kmp hermex)
  end

  test "entradas trazem campos do front matter e HTML renderizado" do
    %Entry{} = b = hd(Content.projects("pt"))
    assert b.title == "Beholder"
    assert b.status == "beta em breve"
    assert b.note == "o maior até agora!"
    assert "Elixir" in b.tags
    assert b.order == 1
    assert b.body_html =~ "<p>"
  end

  test "now/1 retorna a entrada do idioma, com fallback" do
    assert %Entry{locale: "pt", fallback?: false} = Content.now("pt")
    assert %Entry{locale: "en", fallback?: false} = Content.now("en")
    assert %Entry{locale: "en", fallback?: true} = Content.now("et")
  end

  test "livros trazem status no idioma pedido, com fallback en" do
    assert %{status: s} = Enum.find(Content.books("pt"), &(&1.id == "verne"))
    assert s == "lendo agora, em francês"

    assert %{status: "reading now, in French"} =
             Enum.find(Content.books("en"), &(&1.id == "verne"))

    assert %{status: "reading now, in French"} =
             Enum.find(Content.books("et"), &(&1.id == "verne"))
  end

  test "livros trazem cor e dimensões" do
    book = Enum.find(Content.books("pt"), &(&1.id == "mosq"))
    assert %{title: "Os Três Mosqueteiros", author: "Alexandre Dumas", color: "#5A1F1B"} = book
    assert book.height == 188 and book.width == 44
    assert is_binary(book.text_color)
  end
end
