defmodule Craftplan.Inventory.Types.SemiconductorLotState do
  @moduledoc false
  use Ash.Type.Enum,
    values: [
      :in_transit,
      :at_vendor_wait,
      :wip_active,
      :die_bank,
      :available,
      :hold
    ]
end
