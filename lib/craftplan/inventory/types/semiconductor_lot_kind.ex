defmodule Craftplan.Inventory.Types.SemiconductorLotKind do
  @moduledoc false
  use Ash.Type.Enum,
    values: [
      :wafer,
      :die,
      :package
    ]
end
