defmodule Craftplan.Inventory.WaferLot do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Inventory,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "inventory_wafer_lots"
    repo Craftplan.Repo

    custom_indexes do
      index [:lot_code], unique: true, name: "inventory_wafer_lots_lot_code_index"
      index [:state], name: "inventory_wafer_lots_state_index"
      index [:die_product_id], name: "inventory_wafer_lots_die_product_id_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [
        :lot_code,
        :state,
        :planned_wafer_qty,
        :received_wafer_qty,
        :expected_good_die_qty,
        :current_vendor,
        :eta_date,
        :die_product_id,
        :process_node_id,
        :wafer_start_order_id
      ],
      update: [
        :lot_code,
        :state,
        :planned_wafer_qty,
        :received_wafer_qty,
        :expected_good_die_qty,
        :current_vendor,
        :eta_date,
        :die_product_id,
        :process_node_id,
        :wafer_start_order_id
      ]
    ]
  end

  policies do
    policy always() do
      authorize_if {Craftplan.Accounts.Checks.ApiScopeCheck, []}
    end

    policy action_type(:read) do
      authorize_if always()
    end

    policy action_type([:create, :update, :destroy]) do
      authorize_if expr(^actor(:role) in [:staff, :admin])
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :lot_code, :string do
      allow_nil? false
      public? true
    end

    attribute :state, Craftplan.Inventory.Types.SemiconductorLotState do
      allow_nil? false
      default :at_vendor_wait
      public? true
    end

    attribute :planned_wafer_qty, :decimal do
      allow_nil? false
      default 0
      constraints min: 0
      public? true
    end

    attribute :received_wafer_qty, :decimal do
      allow_nil? false
      default 0
      constraints min: 0
      public? true
    end

    attribute :expected_good_die_qty, :decimal do
      allow_nil? false
      default 0
      constraints min: 0
      public? true
    end

    attribute :current_vendor, :string do
      allow_nil? true
      public? true
    end

    attribute :eta_date, :date do
      allow_nil? true
      public? true
    end

    timestamps()
  end

  relationships do
    belongs_to :die_product, Craftplan.Catalog.DieProduct do
      allow_nil? false
    end

    belongs_to :vendor_route, Craftplan.Orders.VendorRoute do
      allow_nil? true
    end

    belongs_to :process_node, Craftplan.Catalog.ProcessNode do
      allow_nil? false
    end

    belongs_to :wafer_start_order, Craftplan.Orders.WaferStartOrder do
      allow_nil? true
    end
  end

  identities do
    identity :unique_lot_code, [:lot_code]
  end
end
