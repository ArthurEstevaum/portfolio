defmodule PortfolioWeb.RedirectController do
  use PortfolioWeb, :controller

  alias PortfolioWeb.Plugs.Locale

  def root(conn, _params), do: redirect(conn, to: "/" <> Locale.resolve(conn))
end
