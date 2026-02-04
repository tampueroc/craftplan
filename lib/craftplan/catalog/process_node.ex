defmodule Craftplan.Catalog.ProcessNode do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Catalog,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "catalog_process_nodes"
    repo Craftplan.Repo

    custom_indexes do
      index [:code], unique: true, name: "catalog_process_nodes_code_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:code, :name, :description],
      update: [:code, :name, :description]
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

    timestamps()
  end

  relationships do
    has_many :die_products, Craftplan.Catalog.DieProduct
    has_many :wafer_start_orders, Craftplan.Orders.WaferStartOrder
  end

  identities do
    identity :unique_code, [:code]
  end
end
