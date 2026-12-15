defmodule Portfolio.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children =
      [
        PortfolioWeb.Telemetry,
        Portfolio.Repo,
        {Ecto.Migrator,
         repos: Application.fetch_env!(:portfolio, :ecto_repos), skip: skip_migrations?()},
        {DNSCluster, query: Application.get_env(:portfolio, :dns_cluster_query) || :ignore},
        {Phoenix.PubSub, name: Portfolio.PubSub},
        PortfolioWeb.Presence,
        Portfolio.Logbook.RateLimiter
      ] ++
        backup_children() ++
        music_children() ++
        [
          # Start to serve requests, typically the last entry
          PortfolioWeb.Endpoint
        ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Portfolio.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    PortfolioWeb.Endpoint.config_change(changed, removed)
    :ok
  end

  defp backup_children do
    case Application.get_env(:portfolio, :backup_dir) do
      dir when is_binary(dir) and dir != "" -> [{Portfolio.Backup, dir: dir}]
      _ -> []
    end
  end

  # Sem LISTENBRAINZ_USER o Poller não sobe e o painel de música não aparece.
  defp music_children do
    case Application.get_env(:portfolio, :listenbrainz_user) do
      user when is_binary(user) and user != "" -> [{Portfolio.Music.Poller, user: user}]
      _ -> []
    end
  end

  defp skip_migrations?() do
    # By default, sqlite migrations are run when using a release
    System.get_env("RELEASE_NAME") == nil
  end
end
