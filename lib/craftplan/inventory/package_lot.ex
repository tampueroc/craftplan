defmodule Craftplan.Inventory.PackageLot do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Inventory,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "inventory_package_lots"
    repo Craftplan.Repo

    custom_indexes do
      index [:lot_code], unique: true, name: "inventory_package_lots_lot_code_index"
      index [:state], name: "inventory_package_lots_state_index"
      index [:package_product_id], name: "inventory_package_lots_package_product_id_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:lot_code, :state, :unit_qty, :current_vendor, :eta_date, :package_product_id],
      update: [:lot_code, :state, :unit_qty, :current_vendor, :eta_date, :package_product_id]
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

    attribute :unit_qty, :decimal do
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
    belongs_to :package_product, Craftplan.Catalog.PackageProduct do
      allow_nil? false
    end
  end

  identities do
    identity :unique_lot_code, [:lot_code]
  end
end
