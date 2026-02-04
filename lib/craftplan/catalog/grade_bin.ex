defmodule Craftplan.Catalog.GradeBin do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Catalog,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "catalog_grade_bins"
    repo Craftplan.Repo

    custom_indexes do
      index [:code], unique: true, name: "catalog_grade_bins_code_index"
      index [:sort_order], name: "catalog_grade_bins_sort_order_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:code, :name, :description, :sellable, :sort_order],
      update: [:code, :name, :description, :sellable, :sort_order]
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

    attribute :sellable, :boolean do
      allow_nil? false
      default true
      public? true
    end

    attribute :sort_order, :integer do
      allow_nil? false
      default 0
      constraints min: 0
      public? true
    end

    timestamps()
  end

  relationships do
    has_many :die_lots, Craftplan.Inventory.DieLot
  end

  identities do
    identity :unique_code, [:code]
  end
end
