defmodule Craftplan.Orders.PlannedVsActualYieldTest do
  use Craftplan.DataCase, async: true

  alias Craftplan.Catalog
  alias Craftplan.Orders
  alias Decimal, as: D

  test "aggregates planned vs actual yield by stage" do
    actor = Craftplan.DataCase.staff_actor()
    suffix = System.unique_integer([:positive])

    process_node =
      Catalog.ProcessNode
      |> Ash.Changeset.for_create(:create, %{code: "N1-#{suffix}", name: "1nm Node #{suffix}"})
      |> Ash.create!(actor: actor)

    die_product =
      Catalog.DieProduct
      |> Ash.Changeset.for_create(:create, %{
        code: "DIE-VAR-#{suffix}",
        name: "Variance Die #{suffix}",
        expected_die_per_wafer: D.new("620"),
        process_node_id: process_node.id
      })
      |> Ash.create!(actor: actor)

    vendor_route =
      Orders.VendorRoute
      |> Ash.Changeset.for_create(:create, %{
        code: "VR-VAR-#{suffix}",
        name: "Variance Route #{suffix}"
      })
      |> Ash.create!(actor: actor)

    for {stage, expected_yield} <- [
          fab: "0.95",
          sort: "0.80",
          assembly: "0.90",
          final_test: "0.95"
        ] do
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

    Orders.YieldActual
    |> Ash.Changeset.for_create(:create, %{
      stage: :fab,
      input_qty: D.new("1000"),
      good_qty: D.new("950"),
      scrap_qty: D.new("50"),
      observed_at: DateTime.utc_now(),
      process_node_id: process_node.id,
      die_product_id: die_product.id,
      vendor_route_id: vendor_route.id
    })
    |> Ash.create!(actor: actor)

    Orders.YieldActual
    |> Ash.Changeset.for_create(:create, %{
      stage: :sort,
      input_qty: D.new("1000"),
      good_qty: D.new("760"),
      scrap_qty: D.new("240"),
      observed_at: DateTime.utc_now(),
      process_node_id: process_node.id,
      die_product_id: die_product.id,
      vendor_route_id: vendor_route.id
    })
    |> Ash.create!(actor: actor)

    payload =
      Orders.planned_vs_actual_yield_by_stage!(
        %{
          process_node_id: process_node.id,
          die_product_id: die_product.id,
          vendor_route_id: vendor_route.id
        },
        actor: actor
      )

    fab = Enum.find(payload.stages, &(&1.stage == :fab))
    sort = Enum.find(payload.stages, &(&1.stage == :sort))
    assembly = Enum.find(payload.stages, &(&1.stage == :assembly))

    assert D.equal?(fab.planned_yield, D.new("0.95"))
    assert D.equal?(fab.actual_yield, D.new("0.95"))
    assert D.equal?(fab.variance, D.new("0"))
    assert fab.sample_count == 1

    assert D.equal?(sort.planned_yield, D.new("0.80"))
    assert D.equal?(sort.actual_yield, D.new("0.76"))
    assert D.equal?(sort.variance, D.new("-0.04"))
    assert sort.sample_count == 1

    assert D.equal?(assembly.planned_yield, D.new("0.90"))
    assert is_nil(assembly.actual_yield)
    assert is_nil(assembly.variance)
    assert assembly.sample_count == 0
  end
end
