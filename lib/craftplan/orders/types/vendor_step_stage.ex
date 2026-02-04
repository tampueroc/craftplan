defmodule Craftplan.Orders.Types.VendorStepStage do
  @moduledoc false
  use Ash.Type.Enum,
    values: [
      :fab,
      :sort,
      :assembly,
      :final_test
    ]
end
