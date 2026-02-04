defmodule Craftplan.Orders do
  @moduledoc false
  use Ash.Domain,
    extensions: [AshJsonApi.Domain, AshGraphql.Domain]

  alias Craftplan.Orders.Order

  json_api do
    prefix "/api/json"
  end

  graphql do
  end

  resources do
    resource Order do
      define :get_order_by_id, action: :read, get_by: [:id]
      define :get_order_by_reference, action: :read, get_by: [:reference]
      define :list_orders, action: :list
      define :list_orders_with_keyset, action: :keyset
      define :destroy_order, action: :destroy
    end

    resource Craftplan.Orders.OrderItem do
      define :get_order_item_by_id, action: :read, get_by: [:id]
      define :update_item, action: :update
      define :list_order_items_for_plan, action: :plan_pending
    end

    resource Craftplan.Orders.ProductionBatch do
      define :get_production_batch_by_id, action: :read, get_by: [:id]
      define :get_production_batch_by_code, action: :by_code
      define :list_production_batches, action: :read
      define :list_production_batches_filtered, action: :list
      define :list_production_batches_for_plan, action: :plan
      define :open_batch_with_allocations, action: :open_with_allocations
      define :start_batch, action: :start
      define :complete_batch, action: :complete
      define :list_open_batches_for_product, action: :open_for_product
    end

    resource Craftplan.Orders.OrderItemLot do
      define :list_order_item_lots, action: :read
    end

    resource Craftplan.Orders.OrderItemBatchAllocation do
      define :list_order_item_batch_allocations, action: :read
      define :create_order_item_batch_allocation, action: :create
      define :update_order_item_batch_allocation, action: :update
      define :destroy_order_item_batch_allocation, action: :destroy
      define :list_allocations_for_batch, action: :for_batch
    end

    resource Craftplan.Orders.ProductionBatchLot do
      define :create_production_batch_lot, action: :create
      define :list_production_batch_lots, action: :read
      define :destroy_production_batch_lot, action: :destroy
    end

    resource Craftplan.Orders.VendorRoute do
      define :get_vendor_route_by_id, action: :read, get_by: [:id]
      define :list_vendor_routes, action: :read
      define :create_vendor_route, action: :create
      define :update_vendor_route, action: :update
    end

    resource Craftplan.Orders.VendorStep do
      define :get_vendor_step_by_id, action: :read, get_by: [:id]
      define :list_vendor_steps, action: :read
      define :create_vendor_step, action: :create
      define :update_vendor_step, action: :update
    end

    resource Craftplan.Orders.WaferStartOrder do
      define :get_wafer_start_order_by_id, action: :read, get_by: [:id]
      define :list_wafer_start_orders, action: :read
      define :create_wafer_start_order, action: :create
      define :update_wafer_start_order, action: :update
    end

    resource Craftplan.Orders.YieldModel do
      define :get_yield_model_by_id, action: :read, get_by: [:id]
      define :list_yield_models, action: :read
      define :list_active_yield_models_for_stage, action: :active_for_stage
      define :plan_grade_demand, action: :plan_grade_demand
      define :create_yield_model, action: :create
      define :update_yield_model, action: :update
    end

    resource Craftplan.Orders.YieldActual do
      define :get_yield_actual_by_id, action: :read, get_by: [:id]
      define :list_yield_actuals, action: :read
      define :list_yield_actuals_by_stage, action: :by_stage
      define :planned_vs_actual_yield_by_stage, action: :planned_vs_actual_by_stage
      define :create_yield_actual, action: :create
      define :update_yield_actual, action: :update
    end
  end
end
