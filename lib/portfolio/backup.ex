defmodule Portfolio.Backup do
  @moduledoc """
  Backup diário do SQLite via `VACUUM INTO`, agendado às 04:00 de Recife
  (07:00 UTC). Só é iniciado quando `BACKUP_DIR` está configurado.
  Guarda os 14 backups mais recentes.
  """

  use GenServer
  require Logger

  alias Portfolio.{RecifeTime, Repo}

  @keep 14
  @run_hour_utc 7

  def start_link(opts) do
    dir = Keyword.fetch!(opts, :dir)
    GenServer.start_link(__MODULE__, dir, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc "Gera `stamps-YYYY-MM-DD.db` em `dest_dir` e aplica a retenção."
  @spec run(Path.t()) :: {:ok, Path.t()} | {:error, term()}
  def run(dest_dir) do
    File.mkdir_p!(dest_dir)
    date = Date.to_iso8601(RecifeTime.today())
    path = Path.join(dest_dir, "stamps-#{date}.db")
    File.rm(path)

    case Repo.query("VACUUM INTO ?1", [path]) do
      {:ok, _} ->
        prune(dest_dir)
        {:ok, path}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e -> {:error, e}
  end

  defp prune(dir) do
    dir
    |> File.ls!()
    |> Enum.filter(&String.match?(&1, ~r/^stamps-.*\.db$/))
    |> Enum.sort(:desc)
    |> Enum.drop(@keep)
    |> Enum.each(&File.rm(Path.join(dir, &1)))
  end

  @doc "Milissegundos até o próximo 04:00 de Recife (07:00 UTC)."
  @spec ms_until_next_run(DateTime.t()) :: pos_integer()
  def ms_until_next_run(now \\ DateTime.utc_now()) do
    today = DateTime.new!(DateTime.to_date(now), Time.new!(@run_hour_utc, 0, 0))

    target =
      if DateTime.compare(today, now) == :gt, do: today, else: DateTime.add(today, 1, :day)

    DateTime.diff(target, now, :millisecond)
  end

  @impl true
  def init(dir) do
    schedule()
    {:ok, dir}
  end

  @impl true
  def handle_info(:backup, dir) do
    case run(dir) do
      {:ok, path} -> Logger.info("backup do sqlite gravado em #{path}")
      {:error, reason} -> Logger.error("backup do sqlite falhou: #{inspect(reason)}")
    end

    schedule()
    {:noreply, dir}
  end

  defp schedule, do: Process.send_after(self(), :backup, ms_until_next_run())
end
