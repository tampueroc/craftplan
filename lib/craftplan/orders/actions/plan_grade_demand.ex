defmodule Craftplan.Orders.Actions.PlanGradeDemand do
  @moduledoc false
  use Ash.Resource.Actions.Implementation

  alias Craftplan.Catalog
  alias Craftplan.Orders.ReversePlanning
  alias Decimal, as: D

  @stage_order [:fab, :sort, :assembly, :final_test]

  @impl true
  def run(input, _opts, context) do
    params = %{
      target_qty: Ash.ActionInput.get_argument(input, :target_qty),
      target_bin_share: Ash.ActionInput.get_argument(input, :target_bin_share),
      die_per_wafer: die_per_wafer(input, context),
      process_node_id: Ash.ActionInput.get_argument(input, :process_node_id),
      die_product_id: Ash.ActionInput.get_argument(input, :die_product_id),
      package_product_id: Ash.ActionInput.get_argument(input, :package_product_id),
      vendor_route_id: Ash.ActionInput.get_argument(input, :vendor_route_id)
    }

    as_of = Ash.ActionInput.get_argument(input, :as_of) || Date.utc_today()

    case ReversePlanning.required_wafer_starts_from_models(params,
           actor: context.actor,
           as_of: as_of
         ) do
      {:ok, plan} ->
        {:ok, to_planner_payload(plan, as_of)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp die_per_wafer(input, context) do
    case Ash.ActionInput.get_argument(input, :die_per_wafer) do
      nil ->
        infer_die_per_wafer(Ash.ActionInput.get_argument(input, :die_product_id), context)

      value ->
        value
    end
  end

  defp infer_die_per_wafer(nil, _context), do: nil

  defp infer_die_per_wafer(die_product_id, context) do
    case Ash.get(Catalog.DieProduct, die_product_id,
           actor: context.actor,
           authorize?: context.authorize?,
           tenant: context.tenant
         ) do
      {:ok, die_product} -> die_product.expected_die_per_wafer
      _ -> nil
    end
  end

  defp to_planner_payload(plan, as_of) do
    cumulative = plan.cumulative_yield
    good_per_wafer = D.mult(plan.die_per_wafer, cumulative)
    target_qty = plan.target_qty

    %{
      as_of: as_of,
      demand: %{
        target_qty: target_qty,
        target_bin_share: plan.target_bin_share,
        required_good_qty_before_bin: plan.required_good_qty_before_bin
      },
      assumptions: %{
        die_per_wafer: plan.die_per_wafer,
        cumulative_yield: cumulative,
        effective_good_per_wafer: good_per_wafer,
        stage_yields: plan.stage_yields
      },
      requirements: %{
        required_wafer_starts: plan.required_wafer_starts,
        stage_inputs: stage_inputs(plan.stage_requirements, plan.stage_yields)
      }
    }
  end

  defp stage_inputs(stage_requirements, stage_yields) do
    Enum.map(@stage_order, fn stage ->
      %{
        stage: stage,
        input_qty: Map.fetch!(stage_requirements, stage),
        expected_yield: Map.fetch!(stage_yields, stage)
      }
    end)
  end
end
