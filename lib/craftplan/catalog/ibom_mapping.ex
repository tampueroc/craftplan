defmodule Craftplan.Catalog.IBOMMapping do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Catalog,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "catalog_ibom_mappings"
    repo Craftplan.Repo

    custom_indexes do
      index [:code], unique: true, name: "catalog_ibom_mappings_code_index"
      index [:active], name: "catalog_ibom_mappings_active_index"
      index [:die_product_id], name: "catalog_ibom_mappings_die_product_id_index"
      index [:package_product_id], name: "catalog_ibom_mappings_package_product_id_index"
      index [:process_node_id], name: "catalog_ibom_mappings_process_node_id_index"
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
        :active,
        :effective_from,
        :effective_to,
        :die_product_id,
        :package_product_id,
        :process_node_id
      ],
      update: [
        :code,
        :name,
        :description,
        :active,
        :effective_from,
        :effective_to,
        :die_product_id,
        :package_product_id,
        :process_node_id
      ]
    ]

    read :active_mappings do
      argument :as_of, :date, allow_nil?: false, default: &Date.utc_today/0

      filter expr(
               active == true and effective_from <= ^arg(:as_of) and
                 (is_nil(effective_to) or effective_to >= ^arg(:as_of))
             )

      prepare build(
                sort: [effective_from: :desc, inserted_at: :desc],
                load: [rules: [:grade_bin, :product]]
              )
    end

    action :expected_outputs, :map do
      argument :ibom_mapping_id, :uuid, allow_nil?: false
      argument :total_good_qty, :decimal, allow_nil?: false
      argument :bin_shares, :map, allow_nil?: true

      run Craftplan.Catalog.Actions.IBOMExpectedOutputs
    end
  end

  policies do
    policy always() do
      authorize_if {Craftplan.Accounts.Checks.ApiScopeCheck, []}
    end

    policy action_type(:read) do
      authorize_if always()
    end

    policy action_type([:create, :update, :destroy, :action]) do
      authorize_if expr(^actor(:role) in [:staff, :admin])
    end
  end

  validations do
    validate compare(:effective_to, greater_than_or_equal_to: :effective_from)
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

    attribute :effective_from, :date do
      allow_nil? false
      default &Date.utc_today/0
      public? true
    end

    attribute :effective_to, :date do
      allow_nil? true
      public? true
    end

    timestamps()
  end

  relationships do
    belongs_to :die_product, Craftplan.Catalog.DieProduct do
      allow_nil? true
    end

    belongs_to :package_product, Craftplan.Catalog.PackageProduct do
      allow_nil? true
    end

    belongs_to :process_node, Craftplan.Catalog.ProcessNode do
      allow_nil? true
    end

    has_many :rules, Craftplan.Catalog.IBOMMappingRule
  end

  identities do
    identity :unique_code, [:code]
  end
end
