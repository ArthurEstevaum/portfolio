defmodule Portfolio.ContentTest do
  use ExUnit.Case, async: true

  alias Portfolio.Content
  alias Portfolio.Content.Entry

  test "projetos em pt vêm na ordem do front matter" do
    assert Enum.map(Content.projects("pt"), & &1.id) == ~w(beholder hermex jira)
    assert Enum.all?(Content.projects("pt"), &(not &1.fallback?))
  end

  test "entrada sem tradução em et cai em en (ou pt se faltar en) com fallback?" do
    [b | rest] = Content.projects("et")
    assert b.id == "beholder"
    assert b.fallback? and b.locale == "en"
    assert Enum.all?(rest, &(&1.fallback? and &1.locale == "en"))
    assert Enum.map([b | rest], & &1.id) == ~w(beholder hermex jira)
  end

  test "entradas trazem campos do front matter e HTML renderizado" do
    %Entry{} = b = hd(Content.projects("pt"))
    assert b.title == "Beholder"
    assert b.status == "demo aberta"
    assert b.note == "o maior até agora!"
    assert "Elixir" in b.tags

    assert b.links == [
             %{label: "Conhecer o Beholder", url: "https://beholder.app.br"},
             %{label: "Ver a demo", url: "https://demo.beholder.app.br"}
           ]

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

  test "livros trazem categoria e continuam na ordem do arquivo" do
    books = Content.books("pt")

    assert Enum.map(books, & &1.id) ==
             ~w(vinicius coulon alvares musset mosq verne volta vinte eia clean-code pragmatic)

    assert Enum.all?(books, &(&1.category in [:poetry, :prose, :technical]))

    assert %{title: "Confissão de um Filho do Século", author: "Alfred de Musset"} =
             Enum.find(books, &(&1.id == "musset"))
  end

  test "shelves/1 agrupa por categoria na ordem poesia, prosa, técnicos" do
    shelves = Content.shelves("pt")
    assert Enum.map(shelves, &elem(&1, 0)) == [:poetry, :prose, :technical]

    assert [{:poetry, poetry}, {:prose, prose}, {:technical, technical}] = shelves
    assert Enum.map(poetry, & &1.id) == ~w(vinicius coulon alvares musset)
    assert Enum.map(prose, & &1.id) == ~w(mosq verne volta vinte)
    assert Enum.map(technical, & &1.id) == ~w(eia clean-code pragmatic)
    assert Enum.all?(technical, &(&1.category == :technical))
    assert %{status: "lendo agora"} = Enum.find(technical, &(&1.id == "eia"))

    {:technical, technical_en} = List.keyfind(Content.shelves("en"), :technical, 0)
    assert %{status: "reading now"} = Enum.find(technical_en, &(&1.id == "eia"))
  end

  test "status dos livros novos em pt e en" do
    assert %{status: "lido"} = Enum.find(Content.books("pt"), &(&1.id == "clean-code"))
    assert %{status: "read"} = Enum.find(Content.books("en"), &(&1.id == "clean-code"))
    assert %{status: "lendo agora"} = Enum.find(Content.books("pt"), &(&1.id == "musset"))
  end
end
