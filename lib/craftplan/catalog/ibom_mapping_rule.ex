defmodule Craftplan.Catalog.IBOMMappingRule do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Catalog,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "catalog_ibom_mapping_rules"
    repo Craftplan.Repo

    custom_indexes do
      index [:ibom_mapping_id], name: "catalog_ibom_mapping_rules_mapping_id_index"
      index [:grade_bin_id], name: "catalog_ibom_mapping_rules_grade_bin_id_index"
      index [:product_id], name: "catalog_ibom_mapping_rules_product_id_index"

      index [:ibom_mapping_id, :grade_bin_id, :product_id],
        unique: true,
        name: "catalog_ibom_mapping_rules_unique_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:ibom_mapping_id, :grade_bin_id, :product_id, :default_share, :priority],
      update: [:default_share, :priority]
    ]

    read :for_mapping do
      argument :ibom_mapping_id, :uuid, allow_nil?: false
      filter expr(ibom_mapping_id == ^arg(:ibom_mapping_id))
      prepare build(sort: [priority: :asc, inserted_at: :asc], load: [:grade_bin, :product])
    end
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

  validations do
    validate compare(:default_share, greater_than_or_equal_to: 0)
    validate compare(:default_share, less_than_or_equal_to: 1)
  end

  attributes do
    uuid_primary_key :id

    attribute :default_share, :decimal do
      allow_nil? false
      default 0
      public? true
    end

    attribute :priority, :integer do
      allow_nil? false
      default 1
      constraints min: 1
      public? true
    end

    timestamps()
  end

  relationships do
    belongs_to :ibom_mapping, Craftplan.Catalog.IBOMMapping do
      allow_nil? false
    end

    belongs_to :grade_bin, Craftplan.Catalog.GradeBin do
      allow_nil? false
    end

    belongs_to :product, Craftplan.Catalog.Product do
      allow_nil? false
    end
  end
end
