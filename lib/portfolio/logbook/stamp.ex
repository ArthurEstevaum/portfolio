defmodule Portfolio.Logbook.Stamp do
  @moduledoc "Um carimbo no diário. Nunca guarda IP."

  use Ecto.Schema
  import Ecto.Changeset

  alias Portfolio.Logbook.Kinds

  @type t :: %__MODULE__{}

  schema "stamps" do
    field :kind, :string
    field :city, :string
    field :country_code, :string
    field :rotation, :float
    field :offset_x, :integer
    field :offset_y, :integer

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @doc "Valida kind (átomo ou string) e sorteia rotação e deslocamento."
  def changeset(stamp, attrs) do
    stamp
    |> cast(normalize_kind(attrs), [:kind, :city, :country_code])
    |> validate_required([:kind])
    |> validate_inclusion(:kind, Enum.map(Kinds.all(), &Atom.to_string/1))
    |> validate_length(:city, max: 64)
    |> drop_invalid_country()
    |> put_jitter()
  end

  # Defesa em profundidade: país inválido vira nil em vez de rejeitar o carimbo.
  defp drop_invalid_country(cs) do
    case get_change(cs, :country_code) do
      nil -> cs
      code -> if code =~ ~r/\A[A-Z]{2}\z/, do: cs, else: delete_change(cs, :country_code)
    end
  end

  defp normalize_kind(%{kind: kind} = attrs) when is_atom(kind) and not is_nil(kind),
    do: %{attrs | kind: Atom.to_string(kind)}

  defp normalize_kind(attrs), do: attrs

  defp put_jitter(cs) do
    cs
    |> put_change(:rotation, Float.round(:rand.uniform() * 16 - 8, 2))
    |> put_change(:offset_x, :rand.uniform(13) - 7)
    |> put_change(:offset_y, :rand.uniform(13) - 7)
  end
end
