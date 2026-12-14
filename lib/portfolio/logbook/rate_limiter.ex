defmodule Portfolio.Logbook.RateLimiter do
  @moduledoc """
  Um carimbo por visitante por dia (dia de Recife). Chaves: `{:vid, id}` e
  `{:ip, sha256(sal_do_dia <> ip)}`. O IP nunca é guardado; o sal é aleatório e
  regenerado (com a tabela limpa) quando o dia muda.
  """

  use GenServer

  alias Portfolio.RecifeTime

  @table __MODULE__

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @spec claim(String.t(), String.t(), DateTime.t()) :: :ok | :already
  def claim(visitor_id, ip, now \\ DateTime.utc_now()),
    do: GenServer.call(__MODULE__, {:claim, visitor_id, ip, now})

  @doc "Desfaz um claim (insert falhou)."
  @spec release(String.t(), String.t(), DateTime.t()) :: :ok
  def release(visitor_id, ip, now \\ DateTime.utc_now()),
    do: GenServer.call(__MODULE__, {:release, visitor_id, ip, now})

  @doc "Zera o estado (uso em testes)."
  def reset, do: GenServer.call(__MODULE__, :reset)

  @impl true
  def init(_) do
    :ets.new(@table, [:named_table, :protected, :set])
    {:ok, new_state(nil)}
  end

  @impl true
  def handle_call({:claim, vid, ip, now}, _from, state) do
    state = roll(state, now)
    keys = keys(state, vid, ip)

    if Enum.any?(keys, &:ets.member(@table, &1)) do
      {:reply, :already, state}
    else
      :ets.insert(@table, Enum.map(keys, &{&1}))
      {:reply, :ok, state}
    end
  end

  def handle_call({:release, vid, ip, now}, _from, state) do
    state = roll(state, now)
    Enum.each(keys(state, vid, ip), &:ets.delete(@table, &1))
    {:reply, :ok, state}
  end

  def handle_call(:reset, _from, _state) do
    :ets.delete_all_objects(@table)
    {:reply, :ok, new_state(nil)}
  end

  defp keys(%{salt: salt}, vid, ip),
    do: [{:vid, vid}, {:ip, :crypto.hash(:sha256, salt <> ip)}]

  defp roll(%{day: day} = state, now) do
    today = now |> RecifeTime.to_local() |> NaiveDateTime.to_date()

    if today == day do
      state
    else
      :ets.delete_all_objects(@table)
      new_state(today)
    end
  end

  defp new_state(day), do: %{day: day, salt: :crypto.strong_rand_bytes(16)}
end
