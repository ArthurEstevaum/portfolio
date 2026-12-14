defmodule Portfolio.RecifeTime do
  @moduledoc """
  Hora local de Recife: UTC−3 fixo (sem horário de verão desde 2019, e o plano
  fixa o offset para não depender de tzdata).
  """

  @offset_seconds -10_800

  @doc "Converte um instante UTC para a hora local de Recife."
  @spec to_local(DateTime.t()) :: NaiveDateTime.t()
  def to_local(%DateTime{} = dt) do
    dt
    |> DateTime.shift_zone!("Etc/UTC")
    |> DateTime.to_naive()
    |> NaiveDateTime.add(@offset_seconds)
  end

  @doc "Agora, em Recife."
  @spec now() :: NaiveDateTime.t()
  def now, do: to_local(DateTime.utc_now())

  @doc "Data de hoje em Recife."
  @spec today() :: Date.t()
  def today, do: NaiveDateTime.to_date(now())
end
