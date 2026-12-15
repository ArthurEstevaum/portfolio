defmodule PortfolioWeb.HomeLiveAlbumTest do
  use ExUnit.Case, async: true

  import PortfolioWeb.HomeLive, only: [show_album?: 1]

  defp track(album), do: %{artist: "Overgrown", title: "Waiting Room", album: album}

  test "álbum igual ao título fica escondido" do
    refute show_album?(track("Waiting Room"))
  end

  test "igual ignorando maiúsculas e espaços também fica escondido" do
    refute show_album?(track("  waiting ROOM "))
  end

  test "álbum igual ao artista fica escondido" do
    refute show_album?(track("overgrown"))
  end

  test "álbum diferente aparece" do
    assert show_album?(track("Twilight"))
  end

  test "sem álbum não aparece" do
    refute show_album?(track(nil))
  end
end
