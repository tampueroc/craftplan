defmodule Craftplan.Inventory.Actions.SplitLot do
  @moduledoc false
  use Ash.Resource.Actions.Implementation

  alias Craftplan.Inventory
  alias Decimal, as: D

  @impl true
  def run(input, _opts, context) do
    parent_lot_kind = Ash.ActionInput.get_argument(input, :parent_lot_kind)
    parent_lot_id = Ash.ActionInput.get_argument(input, :parent_lot_id)
    children = Ash.ActionInput.get_argument(input, :children) || []
    event_at = Ash.ActionInput.get_argument(input, :event_at) || DateTime.utc_now()

    with :ok <- validate_children(children),
         {:ok, uom} <- split_uom(parent_lot_kind),
         {:ok, parent_qty} <- parent_quantity(parent_lot_kind, parent_lot_id, context),
         {:ok, existing_qty} <- existing_split_qty(parent_lot_kind, parent_lot_id, uom, context),
         {:ok, requested_qty} <- requested_qty(children),
         :ok <- ensure_conservation(parent_qty, existing_qty, requested_qty),
         {:ok, created} <-
           create_links(parent_lot_kind, parent_lot_id, children, uom, event_at, context) do
      {:ok, %{links: created, uom: uom, parent_quantity: parent_qty, created_quantity: requested_qty}}
    end
  end

  defp validate_children([]), do: {:error, "children cannot be empty"}

  defp validate_children(children) do
    ids = Enum.map(children, &Map.get(&1, :child_lot_id))

    cond do
      Enum.any?(ids, &is_nil/1) ->
        {:error, "each child entry must include child_lot_id"}

      length(ids) != length(Enum.uniq(ids)) ->
        {:error, "child_lot_id values must be unique"}

      Enum.any?(
        children,
        &(is_nil(Map.get(&1, :quantity)) or D.compare(Map.get(&1, :quantity), D.new(0)) != :gt)
      ) ->
        {:error, "each child entry must include quantity > 0"}

      true ->
        :ok
    end
  end

  defp split_uom(:wafer), do: {:ok, "wafer"}
  defp split_uom(:die), do: {:ok, "die"}
  defp split_uom(:package), do: {:ok, "unit"}
  defp split_uom(_), do: {:error, "unsupported parent_lot_kind"}

  defp parent_quantity(:wafer, lot_id, context) do
    opts = action_opts(context)

    case Ash.get(Inventory.WaferLot, lot_id, opts) do
      {:ok, lot} ->
        received = lot.received_wafer_qty || D.new(0)
        planned = lot.planned_wafer_qty || D.new(0)
        qty = if D.compare(received, D.new(0)) == :gt, do: received, else: planned
        {:ok, qty}

      {:error, _} ->
        {:error, "wafer lot not found for split"}
    end
  end

  defp parent_quantity(:die, lot_id, context) do
    opts = action_opts(context)

    case Ash.get(Inventory.DieLot, lot_id, opts) do
      {:ok, lot} -> {:ok, lot.known_good_die_qty || lot.die_qty || D.new(0)}
      {:error, _} -> {:error, "die lot not found for split"}
    end
  end

  defp parent_quantity(:package, lot_id, context) do
    opts = action_opts(context)

    case Ash.get(Inventory.PackageLot, lot_id, opts) do
      {:ok, lot} -> {:ok, lot.unit_qty || D.new(0)}
      {:error, _} -> {:error, "package lot not found for split"}
    end
  end

  defp existing_split_qty(parent_lot_kind, parent_lot_id, uom, context) do
    opts = action_opts(context)

    existing =
      %{parent_lot_kind: parent_lot_kind, parent_lot_id: parent_lot_id}
      |> Inventory.list_lot_genealogy_children!(opts)
      |> Enum.filter(&(&1.child_lot_kind == parent_lot_kind and &1.uom == uom))
      |> Enum.reduce(D.new(0), fn edge, acc -> D.add(acc, edge.quantity || D.new(0)) end)

    {:ok, existing}
  end

  defp requested_qty(children) do
    total =
      Enum.reduce(children, D.new(0), fn child, acc ->
        D.add(acc, Map.get(child, :quantity) || D.new(0))
      end)

    {:ok, total}
  end

  defp ensure_conservation(parent_qty, existing_qty, requested_qty) do
    after_split = D.add(existing_qty, requested_qty)

    if D.compare(after_split, parent_qty) == :gt do
      {:error,
       "split quantity exceeds parent quantity (parent=#{D.to_string(parent_qty)} attempted=#{D.to_string(after_split)})"}
    else
      :ok
    end
  end

  defp create_links(parent_lot_kind, parent_lot_id, children, uom, event_at, context) do
    opts = action_opts(context)

    created =
      Enum.map(children, fn child ->
        Inventory.create_lot_genealogy_link!(
          %{
            parent_lot_kind: parent_lot_kind,
            parent_lot_id: parent_lot_id,
            child_lot_kind: parent_lot_kind,
            child_lot_id: Map.get(child, :child_lot_id),
            quantity: Map.get(child, :quantity),
            uom: uom,
            event_at: event_at
          },
          opts
        )
      end)

    {:ok, created}
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp action_opts(context) do
    [
      actor: context.actor,
      authorize?: context.authorize?,
      tenant: context.tenant
    ]
  end
end
