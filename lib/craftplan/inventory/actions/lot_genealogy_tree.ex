defmodule Craftplan.Inventory.Actions.LotGenealogyTree do
  @moduledoc false
  use Ash.Resource.Actions.Implementation

  alias Craftplan.Inventory

  @impl true
  def run(input, _opts, context) do
    root_lot_id = Ash.ActionInput.get_argument(input, :root_lot_id)
    root_lot_kind = Ash.ActionInput.get_argument(input, :root_lot_kind)
    max_depth = Ash.ActionInput.get_argument(input, :max_depth)

    opts = [
      actor: context.actor,
      authorize?: context.authorize?,
      tenant: context.tenant
    ]

    {:ok, build_tree(root_lot_id, root_lot_kind, max_depth, MapSet.new(), opts)}
  end

  defp build_tree(lot_id, lot_kind, max_depth, _visited, _opts) when max_depth <= 0 do
    %{
      lot_id: lot_id,
      lot_kind: lot_kind,
      cycle_detected?: false,
      truncated?: true,
      children: []
    }
  end

  defp build_tree(lot_id, lot_kind, max_depth, visited, opts) do
    node_key = {lot_kind, lot_id}

    if MapSet.member?(visited, node_key) do
      %{
        lot_id: lot_id,
        lot_kind: lot_kind,
        cycle_detected?: true,
        children: []
      }
    else
      children =
        %{parent_lot_id: lot_id, parent_lot_kind: lot_kind}
        |> Inventory.list_lot_genealogy_children!(opts)
        |> Enum.map(fn edge ->
          child_tree =
            build_tree(
              edge.child_lot_id,
              edge.child_lot_kind,
              max_depth - 1,
              MapSet.put(visited, node_key),
              opts
            )

          %{
            link_id: edge.id,
            quantity: edge.quantity,
            uom: edge.uom,
            event_at: edge.event_at,
            child: child_tree
          }
        end)

      %{
        lot_id: lot_id,
        lot_kind: lot_kind,
        cycle_detected?: false,
        children: children
      }
    end
  end
end
