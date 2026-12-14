defmodule Portfolio.Content.Entry do
  @moduledoc "Entrada de conteúdo em Markdown (projeto ou 'agora') de um idioma."

  @enforce_keys [:id, :locale, :title]
  # `links`: [%{label: String.t(), url: String.t()}] exibidos no card do projeto.
  defstruct [
    :id,
    :locale,
    :title,
    :status,
    :note,
    :body_html,
    :order,
    tags: [],
    links: [],
    fallback?: false
  ]

  @type t :: %__MODULE__{}

  # Chamado pelo NimblePublisher: priv/content/<locale>/(projects/)?<arquivo>.md
  def build(filename, attrs, body) do
    [locale | _] =
      filename |> Path.expand() |> Path.relative_to(Path.expand("priv/content")) |> Path.split()

    struct!(__MODULE__, Map.merge(attrs, %{locale: locale, body_html: body}))
  end
end
