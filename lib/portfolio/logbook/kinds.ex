defmodule Portfolio.Logbook.Kinds do
  @moduledoc "Tipos fixos de carimbo."

  @all ~w(anchor compass balloon octopus diving_bell ice_yacht elephant nautilus)a

  @spec all() :: [atom]
  def all, do: @all
end
