defmodule Portfolio.Music do
  @moduledoc """
  O que o Estevão está ouvindo, via ListenBrainz.

  Um único `Portfolio.Music.Poller` consulta a API e guarda o estado numa
  tabela ETS; as LiveViews leem com `current/0` (sem esperar a rede) e assinam
  o tópico #{inspect("music")} para receber `{:music, state}` quando ele muda.
  """

  alias Portfolio.Music.Client

  @table __MODULE__
  @topic "music"

  @type state :: %{
          now_playing: Client.track() | nil,
          last: Client.listen() | nil,
          top_artists: [Client.artist()],
          profile_url: String.t()
        }

  @doc "Tabela ETS padrão."
  def table, do: @table

  @doc "Tópico PubSub padrão."
  def topic, do: @topic

  @doc "Último estado conhecido, ou `nil` (sem usuário configurado ou nada obtido ainda)."
  @spec current(atom()) :: state() | nil
  def current(table \\ @table) do
    case :ets.lookup(table, :state) do
      [{:state, state}] -> state
      [] -> nil
    end
  rescue
    ArgumentError -> nil
  end

  @doc "Assina as atualizações: chega `{:music, state}` a cada mudança."
  def subscribe(topic \\ @topic), do: Phoenix.PubSub.subscribe(Portfolio.PubSub, topic)

  @doc "URL do perfil público no ListenBrainz."
  def profile_url(user),
    do: "https://listenbrainz.org/user/#{URI.encode(user, &URI.char_unreserved?/1)}/"
end
