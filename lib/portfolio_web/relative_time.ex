defmodule PortfolioWeb.RelativeTime do
  @moduledoc "\"Há quanto tempo\" em texto curto, no idioma corrente do Gettext."

  use Gettext, backend: PortfolioWeb.Gettext

  @doc "Tempo decorrido de `then` até `now`: \"há 12 min\", \"3 h ago\"..."
  @spec ago(DateTime.t(), DateTime.t()) :: String.t()
  def ago(%DateTime{} = then, %DateTime{} = now) do
    seconds = DateTime.diff(now, then)

    cond do
      seconds < 60 -> gettext("just now")
      seconds < 3600 -> gettext("%{count} min ago", count: div(seconds, 60))
      seconds < 86_400 -> gettext("%{count} h ago", count: div(seconds, 3600))
      true -> ngettext("%{count} day ago", "%{count} days ago", div(seconds, 86_400))
    end
  end
end
