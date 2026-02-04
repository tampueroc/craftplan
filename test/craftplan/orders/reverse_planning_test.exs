defmodule Craftplan.Orders.ReversePlanningTest do
  use Craftplan.DataCase, async: true

  alias Craftplan.Catalog
  alias Craftplan.Orders
  alias Craftplan.Orders.ReversePlanning
  alias Decimal, as: D

  test "computes wafer starts from explicit stage yields with weighted explode" do
    {:ok, plan} =
      ReversePlanning.required_wafer_starts(%{
        target_qty: D.new("100"),
        target_bin_share: D.new("0.2"),
        die_per_wafer: D.new("620"),
        stage_yields: %{
          fab: D.new("0.95"),
          sort: D.new("0.8"),
          assembly: D.new("0.9"),
          final_test: D.new("0.95")
        }
      })

    assert plan.required_wafer_starts == 2
    assert D.equal?(plan.required_good_qty_before_bin, D.new("500"))
    assert D.equal?(plan.cumulative_yield, D.new("0.6498"))
    assert D.equal?(D.round(plan.stage_requirements.fab, 4), D.new("769.4675"))
  end

  test "fails on missing/invalid stage yield values" do
    assert {:error, _} =
             ReversePlanning.required_wafer_starts(%{
               target_qty: 10,
               die_per_wafer: 500,
               stage_yields: %{fab: 0.9, sort: 0.8, assembly: 0.85}
             })

    assert {:error, _} =
             ReversePlanning.required_wafer_starts(%{
               target_qty: 10,
               die_per_wafer: 500,
               stage_yields: %{fab: 0.9, sort: 0, assembly: 0.85, final_test: 0.95}
             })
  end

  test "loads stage yields from active yield models and computes plan" do
    actor = Craftplan.DataCase.staff_actor()
    suffix = System.unique_integer([:positive])

    process_node =
      Catalog.ProcessNode
      |> Ash.Changeset.for_create(:create, %{code: "N2-#{suffix}", name: "2nm Node #{suffix}"})
      |> Ash.create!(actor: actor)

    die_product =
      Catalog.DieProduct
      |> Ash.Changeset.for_create(:create, %{
        code: "DIE-RP-#{suffix}",
        name: "Reverse Plan Die #{suffix}",
        expected_die_per_wafer: D.new("620"),
        process_node_id: process_node.id
      })
      |> Ash.create!(actor: actor)

    vendor_route =
      Orders.VendorRoute
      |> Ash.Changeset.for_create(:create, %{
        code: "VR-RP-#{suffix}",
        name: "Reverse Plan Route #{suffix}"
      })
      |> Ash.create!(actor: actor)

    for {stage, expected_yield} <- [fab: "0.95", sort: "0.8", assembly: "0.9", final_test: "0.95"] do
      Orders.YieldModel
      |> Ash.Changeset.for_create(:create, %{
        stage: stage,
        expected_yield: D.new(expected_yield),
        confidence: D.new("0.9"),
        effective_from: Date.utc_today(),
        process_node_id: process_node.id,
        die_product_id: die_product.id,
        vendor_route_id: vendor_route.id
      })
      |> Ash.create!(actor: actor)
    end

    {:ok, plan} =
      ReversePlanning.required_wafer_starts_from_models(
        %{
          target_qty: D.new("100"),
          target_bin_share: D.new("0.2"),
          die_per_wafer: D.new("620"),
          process_node_id: process_node.id,
          die_product_id: die_product.id,
          vendor_route_id: vendor_route.id
        },
        actor: actor
      )

    assert plan.required_wafer_starts == 2
    assert D.equal?(plan.stage_yields.fab, D.new("0.95"))
    assert D.equal?(plan.stage_yields.sort, D.new("0.8"))
    assert D.equal?(plan.stage_yields.assembly, D.new("0.9"))
    assert D.equal?(plan.stage_yields.final_test, D.new("0.95"))
  end
end
