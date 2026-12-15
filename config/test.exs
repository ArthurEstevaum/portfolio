import Config

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :portfolio, Portfolio.Repo,
  database: Path.expand("../portfolio_test.db", __DIR__),
  pool_size: 5,
  pool: Ecto.Adapters.SQL.Sandbox

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :portfolio, PortfolioWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "3kkYSzcySopN/dqzADaj+MpOxh7Bmpuxmk7nHlx4RCZH4qCFPRSDv5PvyOGzaLDJ",
  server: false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# ListenBrainz: os testes nunca acessam a rede; o Poller só sobe quando um
# teste o inicia explicitamente com stubs do Req.Test.
config :portfolio, :listenbrainz_user, nil
config :portfolio, Portfolio.Music, req_options: [plug: {Req.Test, Portfolio.Music}]
