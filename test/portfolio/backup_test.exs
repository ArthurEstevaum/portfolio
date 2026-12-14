defmodule Portfolio.BackupTest do
  use ExUnit.Case, async: false

  alias Portfolio.{Backup, Repo}

  setup do
    # VACUUM não roda dentro de transação: fora do sandbox.
    pid = Ecto.Adapters.SQL.Sandbox.start_owner!(Repo, sandbox: false, shared: true)
    on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)

    dir = Path.join(System.tmp_dir!(), "backup_test_#{System.unique_integer([:positive])}")
    on_exit(fn -> File.rm_rf!(dir) end)
    {:ok, dir: dir}
  end

  test "run/1 cria um arquivo SQLite com a tabela stamps", %{dir: dir} do
    assert {:ok, path} = Backup.run(dir)
    assert Path.dirname(path) == dir
    assert Path.basename(path) =~ ~r/^stamps-\d{4}-\d{2}-\d{2}\.db$/

    {:ok, conn} = Exqlite.Sqlite3.open(path)

    {:ok, stmt} =
      Exqlite.Sqlite3.prepare(
        conn,
        "SELECT name FROM sqlite_master WHERE type='table' AND name='stamps'"
      )

    assert {:row, ["stamps"]} = Exqlite.Sqlite3.step(conn, stmt)
    Exqlite.Sqlite3.close(conn)
  end

  test "run/1 pode ser repetido no mesmo dia", %{dir: dir} do
    assert {:ok, path} = Backup.run(dir)
    assert {:ok, ^path} = Backup.run(dir)
  end

  test "mantém só os 14 mais recentes", %{dir: dir} do
    File.mkdir_p!(dir)

    for d <- 1..16 do
      File.write!(Path.join(dir, "stamps-2020-01-#{String.pad_leading("#{d}", 2, "0")}.db"), "x")
    end

    assert {:ok, _} = Backup.run(dir)
    files = dir |> File.ls!() |> Enum.sort()
    assert length(files) == 14
    refute "stamps-2020-01-01.db" in files
    assert Enum.any?(files, &(&1 > "stamps-2020-01-16.db"))
  end
end
