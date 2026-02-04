defmodule Craftplan.Catalog.DieProduct do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Catalog,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "catalog_die_products"
    repo Craftplan.Repo

    custom_indexes do
      index [:code], unique: true, name: "catalog_die_products_code_index"
      index [:process_node_id], name: "catalog_die_products_process_node_id_index"
      index [:base_product_id], name: "catalog_die_products_base_product_id_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [
        :code,
        :name,
        :description,
        :expected_die_per_wafer,
        :process_node_id,
        :base_product_id
      ],
      update: [
        :code,
        :name,
        :description,
        :expected_die_per_wafer,
        :process_node_id,
        :base_product_id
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

    attribute :code, :string do
      allow_nil? false
      public? true
    end

    attribute :name, :string do
      allow_nil? false
      public? true
    end

    attribute :description, :string do
      allow_nil? true
      public? true
    end

    attribute :expected_die_per_wafer, :decimal do
      allow_nil? false
      default 0
      constraints min: 0
      public? true
    end

    timestamps()
  end

  relationships do
    belongs_to :process_node, Craftplan.Catalog.ProcessNode do
      allow_nil? false
    end

    belongs_to :base_product, Craftplan.Catalog.Product do
      allow_nil? true
    end

    has_many :package_products, Craftplan.Catalog.PackageProduct
    has_many :wafer_lots, Craftplan.Inventory.WaferLot
    has_many :die_lots, Craftplan.Inventory.DieLot
    has_many :wafer_start_orders, Craftplan.Orders.WaferStartOrder
  end

  identities do
    identity :unique_code, [:code]
  end
end
