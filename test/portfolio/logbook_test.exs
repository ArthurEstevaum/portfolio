defmodule Portfolio.LogbookTest do
  use Portfolio.DataCase, async: false

  alias Portfolio.Logbook
  alias Portfolio.Logbook.{Kinds, RateLimiter, Stamp}

  setup do
    RateLimiter.reset()
    on_exit(&RateLimiter.reset/0)
  end

  defp visitor(id, ip, city \\ nil, country \\ nil),
    do: %{id: id, ip: ip, city: city, country: country}

  test "Kinds tem 8 tipos" do
    assert length(Kinds.all()) == 8
  end

  test "stamp libera o claim se o insert levanta exceção" do
    v = visitor("r", "9.9.9.9")
    Application.put_env(:portfolio, :stamp_insert, fn _ -> raise "boom" end)

    try do
      assert_raise RuntimeError, "boom", fn -> Logbook.stamp(v, :anchor) end
    after
      Application.delete_env(:portfolio, :stamp_insert)
    end

    assert {:ok, _} = Logbook.stamp(v, :anchor)
  end

  test "country_code inválido vira nil em vez de rejeitar o carimbo" do
    assert {:ok, s} = Logbook.stamp(visitor("k", "8.8.8.8", "Recife", "BRA"), :anchor)
    assert s.country_code == nil
  end

  test "cidade acima de 64 caracteres é rejeitada pelo changeset" do
    cs = Stamp.changeset(%Stamp{}, %{kind: :anchor, city: String.duplicate("a", 65)})
    assert %{city: [_]} = errors_on(cs)
  end

  test "segundo carimbo do mesmo visitante no mesmo dia é recusado" do
    v = visitor("a", "1.1.1.1", "Tallinn", "EE")
    assert {:ok, _} = Logbook.stamp(v, :anchor)
    assert {:error, :already_stamped_today} = Logbook.stamp(v, :compass)
  end

  test "cookie novo com mesmo IP também é recusado" do
    {:ok, _} = Logbook.stamp(visitor("a", "2.2.2.2"), :anchor)
    assert {:error, :already_stamped_today} = Logbook.stamp(visitor("b", "2.2.2.2"), :anchor)
  end

  test "chamadas simultâneas: só uma passa" do
    v = visitor("c", "3.3.3.3")

    results =
      1..10
      |> Task.async_stream(fn _ -> Logbook.stamp(v, :octopus) end)
      |> Enum.map(fn {:ok, r} -> r end)

    assert Enum.count(results, &match?({:ok, _}, &1)) == 1
    assert length(Logbook.recent(20)) == 1
  end

  test "carimbo sem cidade nem país é aceito" do
    assert {:ok, %{city: nil, country_code: nil}} =
             Logbook.stamp(visitor("e", "5.5.5.5"), :balloon)
  end

  test "nenhuma coluna guarda IP" do
    refute Enum.any?(Stamp.__schema__(:fields), &(&1 |> to_string() |> String.contains?("ip")))
  end

  test "kind fora da lista é recusado e libera o claim" do
    v = visitor("f", "6.6.6.6")
    assert {:error, %Ecto.Changeset{}} = Logbook.stamp(v, :dragon)
    assert {:ok, _} = Logbook.stamp(v, :anchor)
  end

  test "kind aceito como string" do
    assert {:ok, %{kind: "nautilus"}} = Logbook.stamp(visitor("s", "6.1.1.1"), "nautilus")
  end

  test "rotação e deslocamento ficam nas faixas" do
    for i <- 1..30 do
      {:ok, s} = Logbook.stamp(visitor("j#{i}", "10.0.0.#{i}"), :anchor)
      assert s.rotation >= -8 and s.rotation <= 8
      assert s.offset_x in -6..6 and s.offset_y in -6..6
    end
  end

  test "stamp faz broadcast" do
    Phoenix.PubSub.subscribe(Portfolio.PubSub, "logbook")
    {:ok, s} = Logbook.stamp(visitor("g", "7.7.7.7", "Recife", "BR"), :anchor)
    assert_receive {:new_stamp, ^s}
  end

  test "recent devolve os mais novos primeiro" do
    {:ok, a} = Logbook.stamp(visitor("r1", "9.0.0.1"), :anchor)
    {:ok, b} = Logbook.stamp(visitor("r2", "9.0.0.2"), :compass)
    assert [^b, ^a] = Logbook.recent(5)
    assert [^b] = Logbook.recent(1)
  end

  test "by_day agrupa pelo dia de Recife, mais recente primeiro" do
    ins = fn kind, at ->
      Repo.insert!(%Stamp{kind: kind, rotation: 0.0, offset_x: 0, offset_y: 0, inserted_at: at})
    end

    # 02:59 UTC de 14/12 ainda é 13/12 em Recife; 03:00 UTC já é 14/12
    a = ins.("anchor", ~U[2026-12-14 02:59:00Z])
    b = ins.("compass", ~U[2026-12-14 03:00:00Z])
    c = ins.("balloon", ~U[2026-12-14 15:00:00Z])

    assert [{~D[2026-12-14], [^c, ^b]}, {~D[2026-12-13], [^a]}] = Logbook.by_day(1)
    assert [{~D[2026-12-14], [^c]}] = Logbook.by_day(1, 1)
    assert [{~D[2026-12-14], [^b]}] = Logbook.by_day(2, 1)
  end
end
