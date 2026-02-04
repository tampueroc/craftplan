defmodule Craftplan.Catalog do
  @moduledoc false
  use Ash.Domain,
    extensions: [AshJsonApi.Domain, AshGraphql.Domain]

  json_api do
    prefix "/api/json"
  end

  graphql do
  end

  @type product_id :: integer()

  resources do
    resource Craftplan.Catalog.Product do
      define :get_product_by_id, action: :read, get_by: [:id]
      define :get_product_by_sku, action: :read, get_by: [:sku]
      define :list_products, action: :list
      define :list_products_with_keyset, action: :keyset
      define :destroy_product, action: :destroy
      define :update_product, action: :update
    end

    resource Craftplan.Catalog.BOM do
      define :list_boms_for_product, action: :list_for_product
      define :get_active_bom_for_product, action: :get_active
      define :create_bom, action: :create
      define :update_bom, action: :update
    end

    resource Craftplan.Catalog.BOMRollup
    resource Craftplan.Catalog.BOMComponent
    resource Craftplan.Catalog.LaborStep

    resource Craftplan.Catalog.ProcessNode do
      define :get_process_node_by_id, action: :read, get_by: [:id]
      define :list_process_nodes, action: :read
      define :create_process_node, action: :create
      define :update_process_node, action: :update
    end

    resource Craftplan.Catalog.GradeBin do
      define :get_grade_bin_by_id, action: :read, get_by: [:id]
      define :list_grade_bins, action: :read
      define :create_grade_bin, action: :create
      define :update_grade_bin, action: :update
    end

    resource Craftplan.Catalog.DieProduct do
      define :get_die_product_by_id, action: :read, get_by: [:id]
      define :list_die_products, action: :read
      define :create_die_product, action: :create
      define :update_die_product, action: :update
    end

    resource Craftplan.Catalog.PackageProduct do
      define :get_package_product_by_id, action: :read, get_by: [:id]
      define :list_package_products, action: :read
      define :create_package_product, action: :create
      define :update_package_product, action: :update
    end

    resource Craftplan.Catalog.IBOMMapping do
      define :get_ibom_mapping_by_id, action: :read, get_by: [:id]
      define :list_ibom_mappings, action: :read
      define :list_active_ibom_mappings, action: :active_mappings
      define :create_ibom_mapping, action: :create
      define :update_ibom_mapping, action: :update
      define :ibom_expected_outputs, action: :expected_outputs
    end

    resource Craftplan.Catalog.IBOMMappingRule do
      define :list_ibom_mapping_rules, action: :read
      define :list_ibom_mapping_rules_for_mapping, action: :for_mapping
      define :create_ibom_mapping_rule, action: :create
      define :update_ibom_mapping_rule, action: :update
      define :destroy_ibom_mapping_rule, action: :destroy
    end

    # Recipes removed (BOM-only)
  end
end
