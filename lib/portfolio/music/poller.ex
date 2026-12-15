defmodule Portfolio.Music.Poller do
  @moduledoc """
  Único processo que fala com o ListenBrainz, não importa quantos visitantes.

  A cada `:poll_interval` (30 s) busca "tocando agora" e as últimas 6
  escutas; a cada `:stats_interval` (1 h), os artistas do mês. Grava o estado na tabela ETS e
  faz broadcast de `{:music, state}` só quando ele muda. Em erro mantém a
  última parte boa e registra um aviso.

  Opções: `:user` (obrigatória), `:name`, `:table`, `:topic`, `:poll_interval`
  e `:stats_interval` (ms, ou `:manual` para só consultar via `poll_now/1`).
  """

  use GenServer

  require Logger

  alias Portfolio.Music
  alias Portfolio.Music.Client

  @poll_interval :timer.seconds(30)
  # Uma a mais que as 5 exibidas: a primeira pode ser a faixa tocando agora.
  @recent_count 6
  @stats_interval :timer.hours(1)

  def start_link(opts) do
    {name, opts} = Keyword.pop(opts, :name, __MODULE__)
    gen_opts = if name, do: [name: name], else: []
    GenServer.start_link(__MODULE__, opts, gen_opts)
  end

  @doc "Consulta tudo agora (tocando, últimas escutas e artistas do mês) e espera terminar."
  def poll_now(server \\ __MODULE__), do: GenServer.call(server, :poll_now, 20_000)

  @impl true
  def init(opts) do
    user = Keyword.fetch!(opts, :user)
    table = Keyword.get(opts, :table, Music.table())
    :ets.new(table, [:named_table, :protected, read_concurrency: true])

    state = %{
      user: user,
      table: table,
      topic: Keyword.get(opts, :topic, Music.topic()),
      poll_interval: Keyword.get(opts, :poll_interval, @poll_interval),
      stats_interval: Keyword.get(opts, :stats_interval, @stats_interval),
      music: nil
    }

    if state.poll_interval != :manual, do: send(self(), :poll)
    if state.stats_interval != :manual, do: send(self(), :stats)

    {:ok, state}
  end

  @impl true
  def handle_call(:poll_now, _from, state) do
    {:reply, :ok, state |> fetch_recent() |> fetch_stats() |> publish()}
  end

  @impl true
  def handle_info(:poll, state) do
    schedule(:poll, state.poll_interval)
    {:noreply, state |> fetch_recent() |> publish()}
  end

  def handle_info(:stats, state) do
    schedule(:stats, state.stats_interval)
    {:noreply, state |> fetch_stats() |> publish()}
  end

  defp schedule(_msg, :manual), do: :ok
  defp schedule(msg, ms), do: Process.send_after(self(), msg, ms)

  # O estado em construção fica em :pending até publish/1 decidir se mudou.
  defp fetch_recent(state) do
    state
    |> fetch(:now_playing, &Client.playing_now/1)
    |> fetch(:recent, &Client.recent_listens(&1, @recent_count))
  end

  defp fetch_stats(state), do: fetch(state, :top_artists, &Client.top_artists/1)

  defp fetch(state, key, fun) do
    case safe_call(fun, state.user) do
      {:ok, value} ->
        base = Map.get(state, :pending) || state.music || empty(state.user)
        Map.put(state, :pending, Map.put(base, key, value))

      {:error, reason} ->
        Logger.warning("ListenBrainz: falha ao buscar #{key}: #{inspect(reason)}")
        state
    end
  end

  # Uma exceção inesperada (ex.: corpo corrompido) vira erro comum: o processo
  # não cai, então não esgota o limite de reinícios do supervisor da aplicação.
  defp safe_call(fun, user) do
    fun.(user)
  rescue
    e -> {:error, {:exception, Exception.message(e)}}
  end

  defp publish(%{pending: new} = state) when is_map(new) do
    state = Map.delete(state, :pending)

    if new == state.music do
      state
    else
      :ets.insert(state.table, {:state, new})
      Phoenix.PubSub.broadcast(Portfolio.PubSub, state.topic, {:music, new})
      %{state | music: new}
    end
  end

  defp publish(state), do: state

  defp empty(user) do
    %{now_playing: nil, recent: [], top_artists: [], profile_url: Music.profile_url(user)}
  end
end
