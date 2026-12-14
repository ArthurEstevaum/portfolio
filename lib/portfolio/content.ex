defmodule Portfolio.Content do
  @moduledoc """
  Conteúdo do site por idioma. Markdown compilado em tempo de build; livros em
  `priv/content/books.exs`. Fallback: idioma pedido -> en -> pt.
  """

  use NimblePublisher,
    build: Portfolio.Content.Entry,
    from: "priv/content/**/*.md",
    as: :entries,
    highlighters: []

  @books_path Path.expand("priv/content/books.exs")
  @external_resource @books_path
  @books @books_path |> Code.eval_file() |> elem(0)

  @fallback_order ["en", "pt"]

  @doc "Projetos do idioma, ordenados por `order`; ids ausentes caem em en/pt."
  def projects(locale) do
    @entries
    |> Enum.filter(&project?/1)
    |> resolve(locale)
    |> Enum.sort_by(& &1.order)
  end

  @doc "Entrada 'agora' do idioma (com fallback)."
  def now(locale) do
    @entries |> Enum.filter(&(&1.id == "now")) |> resolve(locale) |> hd()
  end

  @doc "Livros da estante com `status` no idioma pedido (fallback en, depois pt)."
  def books(locale) do
    for %{status: status} = book <- @books do
      status = status[locale] || status["en"] || status["pt"]
      Map.put(book, :status, status)
    end
  end

  defp project?(entry), do: entry.id != "now"

  # Para cada id, escolhe a melhor entrada pela ordem locale -> en -> pt.
  defp resolve(entries, locale) do
    order = Enum.uniq([locale | @fallback_order])

    entries
    |> Enum.group_by(& &1.id)
    |> Enum.map(fn {_id, versions} ->
      found = Enum.find_value(order, fn l -> Enum.find(versions, &(&1.locale == l)) end)
      %{found | fallback?: found.locale != locale}
    end)
  end
end
