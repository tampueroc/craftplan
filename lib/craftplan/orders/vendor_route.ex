defmodule Craftplan.Orders.VendorRoute do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Orders,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "orders_vendor_routes"
    repo Craftplan.Repo

    custom_indexes do
      index [:code], unique: true, name: "orders_vendor_routes_code_index"
      index [:active], name: "orders_vendor_routes_active_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:code, :name, :description, :active],
      update: [:code, :name, :description, :active]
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

    attribute :active, :boolean do
      allow_nil? false
      default true
      public? true
    end

    timestamps()
  end

  relationships do
    has_many :vendor_steps, Craftplan.Orders.VendorStep
    has_many :wafer_start_orders, Craftplan.Orders.WaferStartOrder
  end

  identities do
    identity :unique_code, [:code]
  end
end
