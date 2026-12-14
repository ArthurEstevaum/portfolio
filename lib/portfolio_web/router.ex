defmodule PortfolioWeb.Router do
  use PortfolioWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug PortfolioWeb.Plugs.Visitor
    plug :fetch_live_flash
    plug :put_root_layout, html: {PortfolioWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :locale do
    plug PortfolioWeb.Plugs.Locale
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", PortfolioWeb do
    pipe_through :browser

    get "/", RedirectController, :root
  end

  scope "/:locale", PortfolioWeb do
    pipe_through [:browser, :locale]

    live_session :default, on_mount: {PortfolioWeb.Plugs.Locale, :put_locale} do
      live "/", HomeLive
      live "/diario", LogbookLive
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", PortfolioWeb do
  #   pipe_through :api
  # end
end
