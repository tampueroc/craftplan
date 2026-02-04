defmodule Craftplan.Orders.ReversePlanning do
  @moduledoc """
  Yield-aware reverse planning helpers for fabless MRP.
  """

  alias Craftplan.Orders
  alias Craftplan.Orders.Types.VendorStepStage
  alias Decimal, as: D

  @stages [:fab, :sort, :assembly, :final_test]

  @type stage_yields :: %{optional(VendorStepStage.t()) => D.t() | number}

  @doc """
  Computes required wafer starts for a target demand and a stage yield profile.

  Required params:
    * `:target_qty` - demanded quantity for the target grade/SKU
    * `:die_per_wafer` - expected die per wafer
    * `:stage_yields` - map with yields for :fab/:sort/:assembly/:final_test

  Optional params:
    * `:target_bin_share` - expected share (0,1], used for weighted explode (defaults to 1)
  """
  @spec required_wafer_starts(map()) :: {:ok, map()} | {:error, String.t()}
  def required_wafer_starts(params) when is_map(params) do
    with {:ok, target_qty} <- positive_decimal(Map.get(params, :target_qty), "target_qty"),
         {:ok, die_per_wafer} <-
           positive_decimal(Map.get(params, :die_per_wafer), "die_per_wafer"),
         {:ok, bin_share} <-
           ratio_decimal(Map.get(params, :target_bin_share, D.new(1)), "target_bin_share"),
         {:ok, stage_yields} <- normalize_stage_yields(Map.get(params, :stage_yields, %{})),
         {:ok, stage_requirements} <-
           reverse_stage_requirements(target_qty, bin_share, stage_yields) do
      fab_input_qty = Map.fetch!(stage_requirements, :fab)
      wafer_starts = ceil_div(fab_input_qty, die_per_wafer)

      {:ok,
       %{
         target_qty: target_qty,
         target_bin_share: bin_share,
         required_good_qty_before_bin: D.div(target_qty, bin_share),
         die_per_wafer: die_per_wafer,
         stage_yields: stage_yields,
         cumulative_yield: cumulative_yield(stage_yields),
         stage_requirements: stage_requirements,
         required_wafer_starts: wafer_starts
       }}
    end
  end

  @doc """
  Computes reverse plan using active `YieldModel` rows for each stage.
  """
  @spec required_wafer_starts_from_models(map(), Keyword.t()) ::
          {:ok, map()} | {:error, String.t()}
  def required_wafer_starts_from_models(params, opts \\ []) when is_map(params) do
    as_of = Keyword.get(opts, :as_of, Date.utc_today())
    actor = Keyword.get(opts, :actor)

    with {:ok, target_qty} <- positive_decimal(Map.get(params, :target_qty), "target_qty"),
         {:ok, die_per_wafer} <-
           positive_decimal(Map.get(params, :die_per_wafer), "die_per_wafer"),
         {:ok, bin_share} <-
           ratio_decimal(Map.get(params, :target_bin_share, D.new(1)), "target_bin_share"),
         {:ok, stage_yields} <- stage_yields_from_models(params, as_of, actor) do
      required_wafer_starts(%{
        target_qty: target_qty,
        die_per_wafer: die_per_wafer,
        target_bin_share: bin_share,
        stage_yields: stage_yields
      })
    end
  end

  defp stage_yields_from_models(params, as_of, actor) do
    filters = %{
      process_node_id: Map.get(params, :process_node_id),
      die_product_id: Map.get(params, :die_product_id),
      package_product_id: Map.get(params, :package_product_id),
      vendor_route_id: Map.get(params, :vendor_route_id)
    }

    Enum.reduce_while(@stages, {:ok, %{}}, fn stage, {:ok, acc} ->
      case Orders.list_active_yield_models_for_stage(%{stage: stage, as_of: as_of}, actor: actor) do
        {:ok, models} ->
          case pick_best_model(models, filters) do
            nil -> {:halt, {:error, "missing active yield model for stage #{stage}"}}
            model -> {:cont, {:ok, Map.put(acc, stage, model.expected_yield)}}
          end

        {:error, _} ->
          {:halt, {:error, "failed to load active yield model for stage #{stage}"}}
      end
    end)
  end

  defp pick_best_model(models, filters) do
    models
    |> Enum.filter(&matches_filter?(&1, filters))
    |> Enum.max_by(&model_specificity/1, fn -> nil end)
  end

  defp matches_filter?(model, filters) do
    Enum.all?(filters, fn
      {_key, nil} ->
        true

      {:process_node_id, id} ->
        is_nil(model.process_node_id) or model.process_node_id == id

      {:die_product_id, id} ->
        is_nil(model.die_product_id) or model.die_product_id == id

      {:package_product_id, id} ->
        is_nil(model.package_product_id) or model.package_product_id == id

      {:vendor_route_id, id} ->
        is_nil(model.vendor_route_id) or model.vendor_route_id == id
    end)
  end

  defp model_specificity(model) do
    Enum.count(
      [
        model.process_node_id,
        model.die_product_id,
        model.package_product_id,
        model.vendor_route_id
      ],
      &(!is_nil(&1))
    )
  end

  defp reverse_stage_requirements(target_qty, bin_share, stage_yields) do
    target_after_bin = D.div(target_qty, bin_share)

    Enum.reduce(Enum.reverse(@stages), {:ok, %{}}, fn stage, {:ok, acc} ->
      stage_output =
        case stage do
          :final_test -> target_after_bin
          _ -> Map.fetch!(acc, next_stage(stage))
        end

      stage_yield = Map.fetch!(stage_yields, stage)
      input = D.div(stage_output, stage_yield)
      {:ok, Map.put(acc, stage, input)}
    end)
  end

  defp next_stage(:fab), do: :sort
  defp next_stage(:sort), do: :assembly
  defp next_stage(:assembly), do: :final_test

  defp normalize_stage_yields(stage_yields) when is_map(stage_yields) do
    Enum.reduce_while(@stages, {:ok, %{}}, fn stage, {:ok, acc} ->
      case ratio_decimal(Map.get(stage_yields, stage), "stage_yields.#{stage}") do
        {:ok, value} -> {:cont, {:ok, Map.put(acc, stage, value)}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp normalize_stage_yields(_), do: {:error, "stage_yields must be a map"}

  defp cumulative_yield(stage_yields) do
    Enum.reduce(@stages, D.new(1), fn stage, acc ->
      D.mult(acc, Map.fetch!(stage_yields, stage))
    end)
  end

  defp ceil_div(num, den) do
    div = D.div(num, den)
    rounded = D.round(div, 0, :ceiling)
    trunc(D.to_float(rounded))
  end

  defp positive_decimal(value, name) do
    with {:ok, decimal} <- cast_decimal(value, name),
         :ok <- ensure_positive(decimal, name) do
      {:ok, decimal}
    end
  end

  defp ratio_decimal(value, name) do
    with {:ok, decimal} <- cast_decimal(value, name),
         :ok <- ensure_ratio(decimal, name) do
      {:ok, decimal}
    end
  end

  defp cast_decimal(nil, name), do: {:error, "#{name} is required"}

  defp cast_decimal(value, name) do
    case D.cast(value) do
      {:ok, decimal} -> {:ok, decimal}
      :error -> {:error, "#{name} must be numeric"}
    end
  end

  defp ensure_positive(decimal, name) do
    if D.compare(decimal, D.new(0)) == :gt do
      :ok
    else
      {:error, "#{name} must be > 0"}
    end
  end

  defp ensure_ratio(decimal, name) do
    gte_zero = D.compare(decimal, D.new(0)) == :gt
    lte_one = D.compare(decimal, D.new(1)) in [:lt, :eq]

    if gte_zero and lte_one do
      :ok
    else
      {:error, "#{name} must be in (0, 1]"}
    end
  end
end
