defmodule Craftplan.Orders.PlanGradeDemandActionTest do
  use Craftplan.DataCase, async: true

  alias Craftplan.Catalog
  alias Craftplan.Orders
  alias Decimal, as: D

  test "returns planner payload with stage rows and inferred die_per_wafer" do
    actor = Craftplan.DataCase.staff_actor()
    suffix = System.unique_integer([:positive])

    process_node =
      Catalog.ProcessNode
      |> Ash.Changeset.for_create(:create, %{code: "N2P-#{suffix}", name: "2nm Planner #{suffix}"})
      |> Ash.create!(actor: actor)

    die_product =
      Catalog.DieProduct
      |> Ash.Changeset.for_create(:create, %{
        code: "DIE-P-#{suffix}",
        name: "Planner Die #{suffix}",
        expected_die_per_wafer: D.new("620"),
        process_node_id: process_node.id
      })
      |> Ash.create!(actor: actor)

    vendor_route =
      Orders.VendorRoute
      |> Ash.Changeset.for_create(:create, %{
        code: "VR-P-#{suffix}",
        name: "Planner Route #{suffix}"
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

    payload =
      Orders.plan_grade_demand!(
        %{
          target_qty: D.new("100"),
          target_bin_share: D.new("0.2"),
          process_node_id: process_node.id,
          die_product_id: die_product.id,
          vendor_route_id: vendor_route.id
        },
        actor: actor
      )

    assert payload.requirements.required_wafer_starts == 2
    assert D.equal?(payload.assumptions.die_per_wafer, D.new("620"))
    assert D.equal?(payload.demand.required_good_qty_before_bin, D.new("500"))
    assert length(payload.requirements.stage_inputs) == 4

    assert Enum.map(payload.requirements.stage_inputs, & &1.stage) == [
             :fab,
             :sort,
             :assembly,
             :final_test
           ]
  end

  test "returns error when active yield models are missing" do
    actor = Craftplan.DataCase.staff_actor()

    assert_raise Ash.Error.Unknown, fn ->
      Orders.plan_grade_demand!(
        %{
          target_qty: D.new("10"),
          target_bin_share: D.new("0.5"),
          die_per_wafer: D.new("600")
        },
        actor: actor
      )
    end
  end
end
