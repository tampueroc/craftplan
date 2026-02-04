defmodule Craftplan.Orders.Types.WaferStartOrderStatus do
  @moduledoc false
  use Ash.Type.Enum,
    values: [
      :planned,
      :released,
      :in_progress,
      :completed,
      :canceled
    ]
end
