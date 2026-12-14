defmodule PortfolioWeb.Components.SiteTest do
  use ExUnit.Case, async: true

  alias PortfolioWeb.Components.Site

  test "cv_path cai no EN quando só existe o EN" do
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
end
