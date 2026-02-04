defmodule CraftplanWeb.ManageFablessPlannerLiveTest do
  use CraftplanWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Craftplan.Catalog
  alias Craftplan.Orders
  alias Decimal, as: D

  @tag role: :staff
  test "renders planner and runs grade-aware simulation with variance and ibom outputs", %{
    conn: conn
  } do
    actor = Craftplan.DataCase.staff_actor()
    suffix = System.unique_integer([:positive])

    process_node =
      Catalog.ProcessNode
      |> Ash.Changeset.for_create(:create, %{code: "N5L-#{suffix}", name: "5nm LV #{suffix}"})
      |> Ash.create!(actor: actor)

    die_product =
      Catalog.DieProduct
      |> Ash.Changeset.for_create(:create, %{
        code: "DIE-LV-#{suffix}",
        name: "LiveView Die #{suffix}",
        expected_die_per_wafer: D.new("620"),
        process_node_id: process_node.id
      })
      |> Ash.create!(actor: actor)

    vendor_route =
      Orders.VendorRoute
      |> Ash.Changeset.for_create(:create, %{
        code: "VR-LV-#{suffix}",
        name: "LiveView Route #{suffix}"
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

    high_perf =
      Catalog.Product
      |> Ash.Changeset.for_create(:create, %{
        name: "High Perf LV #{suffix}",
        sku: "HP-LV-#{suffix}",
        price: D.new("100"),
        status: :active
      })
      |> Ash.create!(actor: actor)

    standard =
      Catalog.Product
      |> Ash.Changeset.for_create(:create, %{
        name: "Standard LV #{suffix}",
        sku: "STD-LV-#{suffix}",
        price: D.new("80"),
        status: :active
      })
      |> Ash.create!(actor: actor)

    bin1 =
      Catalog.GradeBin
      |> Ash.Changeset.for_create(:create, %{
        code: "BIN1-LV-#{suffix}",
        name: "Bin1 LV #{suffix}",
        sort_order: 1,
        sellable: true
      })
      |> Ash.create!(actor: actor)

    bin2 =
      Catalog.GradeBin
      |> Ash.Changeset.for_create(:create, %{
        code: "BIN2-LV-#{suffix}",
        name: "Bin2 LV #{suffix}",
        sort_order: 2,
        sellable: true
      })
      |> Ash.create!(actor: actor)

    mapping =
      Catalog.IBOMMapping
      |> Ash.Changeset.for_create(:create, %{
        code: "IBOM-LV-#{suffix}",
        name: "IBOM LV #{suffix}",
        process_node_id: process_node.id,
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    Catalog.IBOMMappingRule
    |> Ash.Changeset.for_create(:create, %{
      ibom_mapping_id: mapping.id,
      grade_bin_id: bin1.id,
      product_id: high_perf.id,
      default_share: D.new("0.2"),
      priority: 1
    })
    |> Ash.create!(actor: actor)

    Catalog.IBOMMappingRule
    |> Ash.Changeset.for_create(:create, %{
      ibom_mapping_id: mapping.id,
      grade_bin_id: bin2.id,
      product_id: standard.id,
      default_share: D.new("0.8"),
      priority: 2
    })
    |> Ash.create!(actor: actor)

    {:ok, view, _html} = live(conn, ~p"/manage/production/fabless")
    assert has_element?(view, "#fabless-planner-form")

    view
    |> form("#fabless-planner-form", %{
      "fabless" => %{
        "target_qty" => "100",
        "target_bin_share" => "0.2",
        "die_per_wafer" => "",
        "as_of" => Date.to_iso8601(Date.utc_today()),
        "process_node_id" => process_node.id,
        "die_product_id" => die_product.id,
        "vendor_route_id" => vendor_route.id,
        "ibom_mapping_id" => mapping.id
      }
    })
    |> render_submit()

    assert has_element?(view, "#fabless-plan-summary")
    assert has_element?(view, "#fabless-stage-inputs")
    assert has_element?(view, "#fabless-yield-variance")
    assert has_element?(view, "#fabless-ibom-outputs")
  end
end
