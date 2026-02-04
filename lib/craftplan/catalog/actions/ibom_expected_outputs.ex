defmodule Craftplan.Catalog.Actions.IBOMExpectedOutputs do
  @moduledoc false
  use Ash.Resource.Actions.Implementation

  alias Craftplan.Catalog
  alias Decimal, as: D

  @impl true
  def run(input, _opts, context) do
    mapping_id = Ash.ActionInput.get_argument(input, :ibom_mapping_id)
    total_good_qty = Ash.ActionInput.get_argument(input, :total_good_qty)
    bin_shares = Ash.ActionInput.get_argument(input, :bin_shares) || %{}

    with {:ok, mapping} <- fetch_mapping(mapping_id, context),
         {:ok, total_good_qty} <- cast_positive_decimal(total_good_qty, "total_good_qty"),
         {:ok, outputs} <- build_outputs(mapping, total_good_qty, bin_shares) do
      {:ok, %{ibom_mapping_id: mapping.id, total_good_qty: total_good_qty, outputs: outputs}}
    end
  end

  defp fetch_mapping(mapping_id, context) do
    case Ash.get(Catalog.IBOMMapping, mapping_id,
           actor: context.actor,
           authorize?: context.authorize?,
           tenant: context.tenant,
           load: [rules: [:grade_bin, :product]]
         ) do
      {:ok, mapping} -> {:ok, mapping}
      _ -> {:error, "ibom mapping not found"}
    end
  end

  defp build_outputs(mapping, total_good_qty, bin_shares) do
    outputs =
      mapping.rules
      |> Enum.map(fn rule ->
        share = share_for_rule(rule, bin_shares)
        expected_qty = D.mult(total_good_qty, share)

        %{
          grade_bin_id: rule.grade_bin_id,
          grade_bin_code: rule.grade_bin && rule.grade_bin.code,
          product_id: rule.product_id,
          sku: rule.product && rule.product.sku,
          share: share,
          expected_qty: expected_qty
        }
      end)
      |> Enum.sort_by(&{&1.grade_bin_code || "", &1.sku || ""})

    {:ok, outputs}
  end

  defp share_for_rule(rule, bin_shares) do
    from_id = Map.get(bin_shares, rule.grade_bin_id)
    from_code = rule.grade_bin && Map.get(bin_shares, rule.grade_bin.code)

    case from_id || from_code do
      nil -> rule.default_share || D.new(0)
      value -> cast_decimal(value)
    end
  end

  defp cast_positive_decimal(value, field) do
    decimal = cast_decimal(value)

    with :ok <- ensure_positive(decimal, field) do
      {:ok, decimal}
    end
  end

  defp cast_decimal(value) do
    case D.cast(value) do
      {:ok, decimal} -> decimal
      :error -> D.new(0)
    end
  end

  defp ensure_positive(value, field) do
    if D.compare(value, D.new(0)) == :gt do
      :ok
    else
      {:error, "#{field} must be > 0"}
    end
  end
end
