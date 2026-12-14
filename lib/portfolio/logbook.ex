defmodule Portfolio.Logbook do
  @moduledoc "Diário de carimbos: criação com limite diário, listagem e broadcast."

  import Ecto.Query

  alias Portfolio.Logbook.{RateLimiter, Stamp}
  alias Portfolio.{RecifeTime, Repo}

  @topic "logbook"

  @spec stamp(
          %{id: String.t(), ip: String.t(), city: String.t() | nil, country: String.t() | nil},
          atom | String.t()
        ) ::
          {:ok, Stamp.t()} | {:error, :already_stamped_today | Ecto.Changeset.t()}
  def stamp(%{id: id, ip: ip} = visitor, kind) do
    now = DateTime.utc_now()

    case RateLimiter.claim(id, ip, now) do
      :already ->
        {:error, :already_stamped_today}

      :ok ->
        attrs = %{kind: kind, city: visitor[:city], country_code: visitor[:country]}

        # `:stamp_insert` é um seam só para testes (simular exceção no insert).
        insert = Application.get_env(:portfolio, :stamp_insert, &Repo.insert/1)

        try do
          case %Stamp{} |> Stamp.changeset(attrs) |> insert.() do
            {:ok, stamp} ->
              Phoenix.PubSub.broadcast(Portfolio.PubSub, @topic, {:new_stamp, stamp})
              {:ok, stamp}

            {:error, _} = error ->
              RateLimiter.release(id, ip, now)
              error
          end
        rescue
          e ->
            RateLimiter.release(id, ip, now)
            reraise e, __STACKTRACE__
        end
    end
  end

  @spec recent(pos_integer) :: [Stamp.t()]
  def recent(n),
    do: Repo.all(from s in Stamp, order_by: [desc: s.inserted_at, desc: s.id], limit: ^n)

  @spec by_day(pos_integer, pos_integer) :: [{Date.t(), [Stamp.t()]}]
  def by_day(page, per_page \\ 50) do
    from(s in Stamp,
      order_by: [desc: s.inserted_at, desc: s.id],
      limit: ^per_page,
      offset: ^((page - 1) * per_page)
    )
    |> Repo.all()
    |> Enum.group_by(&local_date/1)
    |> Enum.sort_by(&elem(&1, 0), {:desc, Date})
  end

  defp local_date(%Stamp{inserted_at: at}) do
    at |> DateTime.from_naive!("Etc/UTC") |> RecifeTime.to_local() |> NaiveDateTime.to_date()
  end
end
