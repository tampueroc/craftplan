defmodule Craftplan.Inventory.LotGenealogyTreeTest do
  use Craftplan.DataCase, async: true

  alias Craftplan.Catalog
  alias Craftplan.Inventory
  alias Craftplan.Orders

  test "builds a 4-stage genealogy chain (fab -> sort -> assembly -> test)" do
    actor = Craftplan.DataCase.staff_actor()
    suffix = System.unique_integer([:positive])
    now = DateTime.utc_now()

    process_node =
      Catalog.ProcessNode
      |> Ash.Changeset.for_create(:create, %{
        code: "N5-#{suffix}",
        name: "5nm Node #{suffix}"
      })
      |> Ash.create!(actor: actor)

    die_product =
      Catalog.DieProduct
      |> Ash.Changeset.for_create(:create, %{
        code: "DIE-#{suffix}",
        name: "Die #{suffix}",
        expected_die_per_wafer: Decimal.new("600"),
        process_node_id: process_node.id
      })
      |> Ash.create!(actor: actor)

    package_product =
      Catalog.PackageProduct
      |> Ash.Changeset.for_create(:create, %{
        code: "PKG-#{suffix}",
        name: "Package #{suffix}",
        package_type: "QFN-48",
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    vendor_route =
      Orders.VendorRoute
      |> Ash.Changeset.for_create(:create, %{
        code: "VR-#{suffix}",
        name: "Route #{suffix}"
      })
      |> Ash.create!(actor: actor)

    wafer_start_order =
      Orders.WaferStartOrder
      |> Ash.Changeset.for_create(:create, %{
        order_code: "WSO-#{suffix}",
        status: :released,
        planned_start_date: Date.utc_today(),
        planned_wafer_qty: Decimal.new("25"),
        vendor_route_id: vendor_route.id,
        process_node_id: process_node.id,
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    wafer_lot =
      Inventory.WaferLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "WAF-#{suffix}",
        state: :wip_active,
        planned_wafer_qty: Decimal.new("25"),
        received_wafer_qty: Decimal.new("25"),
        expected_good_die_qty: Decimal.new("13000"),
        current_vendor: "Fab",
        die_product_id: die_product.id,
        process_node_id: process_node.id,
        wafer_start_order_id: wafer_start_order.id
      })
      |> Ash.create!(actor: actor)

    die_lot =
      Inventory.DieLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "DIE-#{suffix}",
        state: :die_bank,
        die_qty: Decimal.new("7800"),
        known_good_die_qty: Decimal.new("7600"),
        current_vendor: "Sort",
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    assembly_lot =
      Inventory.PackageLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "ASM-#{suffix}",
        state: :wip_active,
        unit_qty: Decimal.new("5200"),
        current_vendor: "Assembly",
        package_product_id: package_product.id
      })
      |> Ash.create!(actor: actor)

    final_test_lot =
      Inventory.PackageLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "FT-#{suffix}",
        state: :available,
        unit_qty: Decimal.new("5000"),
        current_vendor: "Final Test",
        package_product_id: package_product.id
      })
      |> Ash.create!(actor: actor)

    _link1 =
      Inventory.LotGenealogyLink
      |> Ash.Changeset.for_create(:create, %{
        parent_lot_kind: :wafer,
        parent_lot_id: wafer_lot.id,
        child_lot_kind: :die,
        child_lot_id: die_lot.id,
        quantity: Decimal.new("7600"),
        uom: "die",
        event_at: now
      })
      |> Ash.create!(actor: actor)

    _link2 =
      Inventory.LotGenealogyLink
      |> Ash.Changeset.for_create(:create, %{
        parent_lot_kind: :die,
        parent_lot_id: die_lot.id,
        child_lot_kind: :package,
        child_lot_id: assembly_lot.id,
        quantity: Decimal.new("5200"),
        uom: "unit",
        event_at: DateTime.add(now, 1, :second)
      })
      |> Ash.create!(actor: actor)

    _link3 =
      Inventory.LotGenealogyLink
      |> Ash.Changeset.for_create(:create, %{
        parent_lot_kind: :package,
        parent_lot_id: assembly_lot.id,
        child_lot_kind: :package,
        child_lot_id: final_test_lot.id,
        quantity: Decimal.new("5000"),
        uom: "unit",
        event_at: DateTime.add(now, 2, :second)
      })
      |> Ash.create!(actor: actor)

    tree =
      Inventory.lot_genealogy_tree!(
        %{root_lot_kind: :wafer, root_lot_id: wafer_lot.id, max_depth: 10},
        actor: actor
      )

    [wafer_to_die] = tree.children
    [die_to_assembly] = wafer_to_die.child.children
    [assembly_to_test] = die_to_assembly.child.children

    assert tree.lot_kind == :wafer
    assert wafer_to_die.child.lot_id == die_lot.id
    assert wafer_to_die.child.lot_kind == :die
    assert die_to_assembly.child.lot_id == assembly_lot.id
    assert die_to_assembly.child.lot_kind == :package
    assert assembly_to_test.child.lot_id == final_test_lot.id
    assert assembly_to_test.child.lot_kind == :package
    assert assembly_to_test.child.children == []
  end

  test "respects max_depth and marks truncated nodes" do
    actor = Craftplan.DataCase.staff_actor()
    suffix = System.unique_integer([:positive])
    now = DateTime.utc_now()

    process_node =
      Catalog.ProcessNode
      |> Ash.Changeset.for_create(:create, %{
        code: "N3-#{suffix}",
        name: "3nm Node #{suffix}"
      })
      |> Ash.create!(actor: actor)

    die_product =
      Catalog.DieProduct
      |> Ash.Changeset.for_create(:create, %{
        code: "DIE-DEPTH-#{suffix}",
        name: "Depth Die #{suffix}",
        expected_die_per_wafer: Decimal.new("500"),
        process_node_id: process_node.id
      })
      |> Ash.create!(actor: actor)

    package_product =
      Catalog.PackageProduct
      |> Ash.Changeset.for_create(:create, %{
        code: "PKG-DEPTH-#{suffix}",
        name: "Depth Package #{suffix}",
        package_type: "BGA",
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    vendor_route =
      Orders.VendorRoute
      |> Ash.Changeset.for_create(:create, %{
        code: "VR-DEPTH-#{suffix}",
        name: "Depth Route #{suffix}"
      })
      |> Ash.create!(actor: actor)

    wafer_start_order =
      Orders.WaferStartOrder
      |> Ash.Changeset.for_create(:create, %{
        order_code: "WSO-DEPTH-#{suffix}",
        status: :released,
        planned_start_date: Date.utc_today(),
        planned_wafer_qty: Decimal.new("20"),
        vendor_route_id: vendor_route.id,
        process_node_id: process_node.id,
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    wafer_lot =
      Inventory.WaferLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "WAF-DEPTH-#{suffix}",
        state: :wip_active,
        planned_wafer_qty: Decimal.new("20"),
        received_wafer_qty: Decimal.new("20"),
        expected_good_die_qty: Decimal.new("10000"),
        current_vendor: "Fab",
        die_product_id: die_product.id,
        process_node_id: process_node.id,
        wafer_start_order_id: wafer_start_order.id
      })
      |> Ash.create!(actor: actor)

    die_lot =
      Inventory.DieLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "DIE-DEPTH-LOT-#{suffix}",
        state: :die_bank,
        die_qty: Decimal.new("6200"),
        known_good_die_qty: Decimal.new("6100"),
        current_vendor: "Sort",
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    assembly_lot =
      Inventory.PackageLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "ASM-DEPTH-#{suffix}",
        state: :wip_active,
        unit_qty: Decimal.new("4200"),
        current_vendor: "Assembly",
        package_product_id: package_product.id
      })
      |> Ash.create!(actor: actor)

    final_test_lot =
      Inventory.PackageLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "FT-DEPTH-#{suffix}",
        state: :available,
        unit_qty: Decimal.new("4000"),
        current_vendor: "Final Test",
        package_product_id: package_product.id
      })
      |> Ash.create!(actor: actor)

    Inventory.LotGenealogyLink
    |> Ash.Changeset.for_create(:create, %{
      parent_lot_kind: :wafer,
      parent_lot_id: wafer_lot.id,
      child_lot_kind: :die,
      child_lot_id: die_lot.id,
      quantity: Decimal.new("6100"),
      uom: "die",
      event_at: now
    })
    |> Ash.create!(actor: actor)

    Inventory.LotGenealogyLink
    |> Ash.Changeset.for_create(:create, %{
      parent_lot_kind: :die,
      parent_lot_id: die_lot.id,
      child_lot_kind: :package,
      child_lot_id: assembly_lot.id,
      quantity: Decimal.new("4200"),
      uom: "unit",
      event_at: DateTime.add(now, 1, :second)
    })
    |> Ash.create!(actor: actor)

    Inventory.LotGenealogyLink
    |> Ash.Changeset.for_create(:create, %{
      parent_lot_kind: :package,
      parent_lot_id: assembly_lot.id,
      child_lot_kind: :package,
      child_lot_id: final_test_lot.id,
      quantity: Decimal.new("4000"),
      uom: "unit",
      event_at: DateTime.add(now, 2, :second)
    })
    |> Ash.create!(actor: actor)

    tree =
      Inventory.lot_genealogy_tree!(
        %{root_lot_kind: :wafer, root_lot_id: wafer_lot.id, max_depth: 2},
        actor: actor
      )

    [wafer_to_die] = tree.children
    [die_to_assembly] = wafer_to_die.child.children

    assert wafer_to_die.child.lot_id == die_lot.id
    assert die_to_assembly.child.lot_id == assembly_lot.id
    assert die_to_assembly.child.truncated? == true
    assert die_to_assembly.child.children == []
  end

  test "split action creates same-kind links and preserves quantity conservation" do
    actor = Craftplan.DataCase.staff_actor()
    suffix = System.unique_integer([:positive])

    process_node =
      Catalog.ProcessNode
      |> Ash.Changeset.for_create(:create, %{code: "N4-#{suffix}", name: "4nm Node #{suffix}"})
      |> Ash.create!(actor: actor)

    die_product =
      Catalog.DieProduct
      |> Ash.Changeset.for_create(:create, %{
        code: "DIE-SPLIT-#{suffix}",
        name: "Split Die #{suffix}",
        expected_die_per_wafer: Decimal.new("500"),
        process_node_id: process_node.id
      })
      |> Ash.create!(actor: actor)

    parent_die_lot =
      Inventory.DieLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "DIE-PARENT-#{suffix}",
        state: :die_bank,
        die_qty: Decimal.new("1000"),
        known_good_die_qty: Decimal.new("1000"),
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    child_die_lot_a =
      Inventory.DieLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "DIE-CHILD-A-#{suffix}",
        state: :die_bank,
        die_qty: Decimal.new("600"),
        known_good_die_qty: Decimal.new("600"),
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    child_die_lot_b =
      Inventory.DieLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "DIE-CHILD-B-#{suffix}",
        state: :die_bank,
        die_qty: Decimal.new("400"),
        known_good_die_qty: Decimal.new("400"),
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    result =
      Inventory.split_lot_genealogy!(
        %{
          parent_lot_kind: :die,
          parent_lot_id: parent_die_lot.id,
          children: [
            %{child_lot_id: child_die_lot_a.id, quantity: Decimal.new("600")},
            %{child_lot_id: child_die_lot_b.id, quantity: Decimal.new("400")}
          ]
        },
        actor: actor
      )

    assert result.uom == "die"
    assert result.parent_quantity == Decimal.new("1000")
    assert result.created_quantity == Decimal.new("1000")
    assert length(result.links) == 2
  end

  test "split action rejects quantities that exceed parent quantity" do
    actor = Craftplan.DataCase.staff_actor()
    suffix = System.unique_integer([:positive])

    process_node =
      Catalog.ProcessNode
      |> Ash.Changeset.for_create(:create, %{
        code: "N4-OVER-#{suffix}",
        name: "4nm Over #{suffix}"
      })
      |> Ash.create!(actor: actor)

    die_product =
      Catalog.DieProduct
      |> Ash.Changeset.for_create(:create, %{
        code: "DIE-OVER-#{suffix}",
        name: "Over Die #{suffix}",
        expected_die_per_wafer: Decimal.new("400"),
        process_node_id: process_node.id
      })
      |> Ash.create!(actor: actor)

    parent_die_lot =
      Inventory.DieLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "DIE-OVER-PARENT-#{suffix}",
        state: :die_bank,
        die_qty: Decimal.new("1000"),
        known_good_die_qty: Decimal.new("1000"),
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    child_die_lot_a =
      Inventory.DieLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "DIE-OVER-A-#{suffix}",
        state: :die_bank,
        die_qty: Decimal.new("700"),
        known_good_die_qty: Decimal.new("700"),
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    child_die_lot_b =
      Inventory.DieLot
      |> Ash.Changeset.for_create(:create, %{
        lot_code: "DIE-OVER-B-#{suffix}",
        state: :die_bank,
        die_qty: Decimal.new("400"),
        known_good_die_qty: Decimal.new("400"),
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    assert_raise Ash.Error.Unknown, fn ->
      Inventory.split_lot_genealogy!(
        %{
          parent_lot_kind: :die,
          parent_lot_id: parent_die_lot.id,
          children: [
            %{child_lot_id: child_die_lot_a.id, quantity: Decimal.new("700")},
            %{child_lot_id: child_die_lot_b.id, quantity: Decimal.new("400")}
          ]
        },
        actor: actor
      )
    end
  end
end
