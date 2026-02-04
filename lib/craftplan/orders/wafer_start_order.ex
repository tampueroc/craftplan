defmodule Craftplan.Orders.WaferStartOrder do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Orders,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "orders_wafer_start_orders"
    repo Craftplan.Repo

    custom_indexes do
      index [:order_code], unique: true, name: "orders_wafer_start_orders_order_code_index"
      index [:status], name: "orders_wafer_start_orders_status_index"
      index [:planned_start_date], name: "orders_wafer_start_orders_start_date_index"
      index [:vendor_route_id], name: "orders_wafer_start_orders_vendor_route_id_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [
        :order_code,
        :status,
        :planned_start_date,
        :planned_wafer_qty,
        :notes,
        :vendor_route_id,
        :process_node_id,
        :die_product_id
      ],
      update: [
        :order_code,
        :status,
        :planned_start_date,
        :planned_wafer_qty,
        :notes,
        :vendor_route_id,
        :process_node_id,
        :die_product_id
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

    attribute :order_code, :string do
      allow_nil? false
      public? true
    end

    attribute :status, Craftplan.Orders.Types.WaferStartOrderStatus do
      allow_nil? false
      default :planned
      public? true
    end

    attribute :planned_start_date, :date do
      allow_nil? false
      public? true
    end

    attribute :planned_wafer_qty, :decimal do
      allow_nil? false
      default 0
      constraints min: 0
      public? true
    end

    attribute :notes, :string do
      allow_nil? true
      public? true
    end

    timestamps()
  end

  relationships do
    belongs_to :vendor_route, Craftplan.Orders.VendorRoute do
      allow_nil? false
    end

    belongs_to :process_node, Craftplan.Catalog.ProcessNode do
      allow_nil? false
    end

    belongs_to :die_product, Craftplan.Catalog.DieProduct do
      allow_nil? false
    end

    has_many :wafer_lots, Craftplan.Inventory.WaferLot
  end

  identities do
    identity :unique_order_code, [:order_code]
  end
end
