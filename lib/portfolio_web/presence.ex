defmodule PortfolioWeb.Presence do
  @moduledoc """
  Presença do site: tópico `"site:presence"`, chave = `visitor_id`.
  Várias abas do mesmo visitante dividem a chave e contam uma pessoa.
  """
  use Phoenix.Presence, otp_app: :portfolio, pubsub_server: Portfolio.PubSub

  @topic "site:presence"

  def topic, do: @topic

  @doc "Número de visitantes distintos (chaves) online."
  @spec count() :: non_neg_integer()
  def count, do: @topic |> list() |> map_size()

  @doc "Assina o tópico e registra o visitante. Chamar só com o socket conectado."
  def join(visitor_id) do
    Phoenix.PubSub.subscribe(Portfolio.PubSub, @topic)
    {:ok, _} = track(self(), @topic, visitor_id, %{})
    :ok
  end
end
