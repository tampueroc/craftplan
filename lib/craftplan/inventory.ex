defmodule Craftplan.Inventory do
  @moduledoc false
  use Ash.Domain,
    extensions: [AshJsonApi.Domain, AshGraphql.Domain]

  json_api do
    prefix "/api/json"
  end

  graphql do
  end

  resources do
    resource Craftplan.Inventory.Lot do
      define :get_lot_by_id, action: :read, get_by: [:id]
      define :list_lots, action: :read
      define :list_available_lots_for_material, action: :available_for_material
    end

    resource Craftplan.Inventory.Material do
      define :get_material_by_id, action: :read, get_by: [:id]
      define :get_material_by_sku, action: :read, get_by: [:sku]
      define :list_materials, action: :list
      define :list_materials_with_keyset, action: :keyset
      define :update_nutritional_facts, action: :update_nutritional_facts
      define :destroy_material, action: :destroy
    end

    resource Craftplan.Inventory.Movement do
      define :adjust_stock, action: :adjust_stock
      define :list_movements, action: :read
    end

    resource Craftplan.Inventory.Supplier do
      define :get_supplier_by_id, action: :read, get_by: [:id]
      define :list_suppliers, action: :list
      define :create_supplier, action: :create
      define :update_supplier, action: :update
    end

    resource Craftplan.Inventory.PurchaseOrder do
      define :get_purchase_order_by_id, action: :read, get_by: [:id]
      define :get_purchase_order_by_reference, action: :read, get_by: [:reference]
      define :list_purchase_orders, action: :list
      define :create_purchase_order, action: :create
      define :update_purchase_order, action: :update
    end

    resource Craftplan.Inventory.PurchaseOrderItem do
      define :get_purchase_order_item_by_id, action: :read, get_by: [:id]
      define :list_purchase_order_items, action: :list
      define :list_open_po_items_for_material, action: :open_for_material
      define :create_purchase_order_item, action: :create
      define :update_purchase_order_item, action: :update
    end

    resource Craftplan.Inventory.Allergen do
      define :get_allergen_by_id, action: :read, get_by: [:id]
      define :list_allergens, action: :list
      define :list_allergens_with_keyset, action: :keyset
      define :destroy_allergen, action: :destroy
    end

    resource Craftplan.Inventory.MaterialAllergen

    resource Craftplan.Inventory.NutritionalFact do
      define :get_nutritional_fact_by_id, action: :read, get_by: [:id]
      define :get_nutritional_fact_by_name, action: :read, get_by: [:name]
      define :list_nutritional_facts, action: :list
      define :list_nutritional_facts_with_keyset, action: :keyset
      define :destroy_nutritional_fact, action: :destroy
    end

    resource Craftplan.Inventory.MaterialNutritionalFact

    resource Craftplan.Inventory.WaferLot do
      define :get_wafer_lot_by_id, action: :read, get_by: [:id]
      define :list_wafer_lots, action: :read
      define :create_wafer_lot, action: :create
      define :update_wafer_lot, action: :update
    end

    resource Craftplan.Inventory.DieLot do
      define :get_die_lot_by_id, action: :read, get_by: [:id]
      define :list_die_lots, action: :read
      define :create_die_lot, action: :create
      define :update_die_lot, action: :update
    end

    resource Craftplan.Inventory.PackageLot do
      define :get_package_lot_by_id, action: :read, get_by: [:id]
      define :list_package_lots, action: :read
      define :create_package_lot, action: :create
      define :update_package_lot, action: :update
    end

    resource Craftplan.Inventory.LotGenealogyLink do
      define :list_lot_genealogy_links, action: :read
      define :list_lot_genealogy_children, action: :for_parent
      define :list_lot_genealogy_parents, action: :for_child
      define :create_lot_genealogy_link, action: :create
      define :update_lot_genealogy_link, action: :update
      define :lot_genealogy_tree, action: :lot_tree
      define :split_lot_genealogy, action: :split_lot
    end
  end
end
