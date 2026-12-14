defmodule PortfolioWeb.Components.SiteTest do
  use PortfolioWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PortfolioWeb.Components.Site

  test "cv_path usa o PDF do idioma e cai no EN quando ele não existe" do
    assert Site.cv_path("pt") == "/cv/cv-pt.pdf"
    assert Site.cv_path("et") == "/cv/cv-en.pdf"
    assert Site.cv_path("en") == "/cv/cv-en.pdf"
    assert Site.cv_path("../x") == "/cv/cv-en.pdf"
  end

  test "locale_path troca só o prefixo" do
    assert Site.locale_path("/pt", "en") == "/en"
    assert Site.locale_path("/pt/diario", "et") == "/et/diario"
    assert Site.locale_path("/", "pt") == "/pt"
  end

  test "roman/1" do
    assert Enum.map([1, 2, 3, 4, 9, 14], &Site.roman/1) == ~w(I. II. III. IV. IX. XIV.)
  end

  test "cabeçalho em /pt/diario aponta para as âncoras da home" do
    {:ok, _v, html} = live(build_conn(), "/pt/diario")
    doc = LazyHTML.from_fragment(html)
    assert doc |> LazyHTML.query(~s|header a[href="/pt#projetos"]|) |> Enum.count() == 1
    assert doc |> LazyHTML.query(~s|header a.monogram[href="/pt"]|) |> Enum.count() == 1
  end
end
