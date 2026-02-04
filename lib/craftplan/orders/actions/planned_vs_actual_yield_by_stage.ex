defmodule Craftplan.Orders.Actions.PlannedVsActualYieldByStage do
  @moduledoc false
  use Ash.Resource.Actions.Implementation

  alias Craftplan.Orders
  alias Decimal, as: D

  @stages [:fab, :sort, :assembly, :final_test]

  @impl true
  def run(input, _opts, context) do
    filters = %{
      process_node_id: Ash.ActionInput.get_argument(input, :process_node_id),
      die_product_id: Ash.ActionInput.get_argument(input, :die_product_id),
      package_product_id: Ash.ActionInput.get_argument(input, :package_product_id),
      vendor_route_id: Ash.ActionInput.get_argument(input, :vendor_route_id)
    }

    observed_after = Ash.ActionInput.get_argument(input, :observed_after)
    observed_before = Ash.ActionInput.get_argument(input, :observed_before)
    as_of = Ash.ActionInput.get_argument(input, :as_of) || Date.utc_today()

    stage_rows =
      Enum.map(@stages, fn stage ->
        planned = planned_yield(stage, as_of, filters, context)
        actual = actual_metrics(stage, observed_after, observed_before, filters, context)

        %{
          stage: stage,
          planned_yield: planned,
          actual_yield: actual.actual_yield,
          variance: variance(planned, actual.actual_yield),
          input_qty: actual.input_qty,
          good_qty: actual.good_qty,
          scrap_qty: actual.scrap_qty,
          sample_count: actual.sample_count
        }
      end)

    {:ok, %{as_of: as_of, stages: stage_rows}}
  end

  defp planned_yield(stage, as_of, filters, context) do
    case Orders.list_active_yield_models_for_stage(%{stage: stage, as_of: as_of},
           actor: context.actor
         ) do
      {:ok, models} ->
        models
        |> Enum.filter(&matches_filter?(&1, filters))
        |> Enum.max_by(&specificity/1, fn -> nil end)
        |> case do
          nil -> nil
          model -> model.expected_yield
        end

      _ ->
        nil
    end
  end

  defp actual_metrics(stage, observed_after, observed_before, filters, context) do
    args = %{stage: stage, observed_after: observed_after, observed_before: observed_before}

    records =
      case Orders.list_yield_actuals_by_stage(args, actor: context.actor) do
        {:ok, actuals} -> Enum.filter(actuals, &matches_filter?(&1, filters))
        _ -> []
      end

    input_qty =
      Enum.reduce(records, D.new(0), fn row, acc -> D.add(acc, row.input_qty || D.new(0)) end)

    good_qty =
      Enum.reduce(records, D.new(0), fn row, acc -> D.add(acc, row.good_qty || D.new(0)) end)

    scrap_qty =
      Enum.reduce(records, D.new(0), fn row, acc -> D.add(acc, row.scrap_qty || D.new(0)) end)

    actual_yield =
      if D.compare(input_qty, D.new(0)) == :gt do
        D.div(good_qty, input_qty)
      end

    %{
      input_qty: input_qty,
      good_qty: good_qty,
      scrap_qty: scrap_qty,
      actual_yield: actual_yield,
      sample_count: length(records)
    }
  end

  defp variance(nil, _), do: nil
  defp variance(_, nil), do: nil
  defp variance(planned, actual), do: D.sub(actual, planned)

  defp matches_filter?(record, filters) do
    Enum.all?(filters, fn
      {_key, nil} -> true
      {key, value} -> Map.get(record, key) == value
    end)
  end

  defp specificity(record) do
    Enum.count(
      [
        record.process_node_id,
        record.die_product_id,
        record.package_product_id,
        record.vendor_route_id
      ],
      &(!is_nil(&1))
    )
  end
end
