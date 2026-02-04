defmodule Craftplan.Orders.YieldModel do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Orders,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Craftplan.Orders.Types.VendorStepStage

  postgres do
    table "orders_yield_models"
    repo Craftplan.Repo

    custom_indexes do
      index [:stage], name: "orders_yield_models_stage_index"
      index [:effective_from], name: "orders_yield_models_effective_from_index"
      index [:process_node_id], name: "orders_yield_models_process_node_id_index"
      index [:die_product_id], name: "orders_yield_models_die_product_id_index"
      index [:package_product_id], name: "orders_yield_models_package_product_id_index"
      index [:vendor_route_id], name: "orders_yield_models_vendor_route_id_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [
        :stage,
        :expected_yield,
        :confidence,
        :effective_from,
        :effective_to,
        :source,
        :notes,
        :process_node_id,
        :die_product_id,
        :package_product_id,
        :vendor_route_id
      ],
      update: [
        :stage,
        :expected_yield,
        :confidence,
        :effective_from,
        :effective_to,
        :source,
        :notes,
        :process_node_id,
        :die_product_id,
        :package_product_id,
        :vendor_route_id
      ]
    ]

    read :active_for_stage do
      argument :stage, VendorStepStage, allow_nil?: false
      argument :as_of, :date, allow_nil?: false, default: &Date.utc_today/0

      filter expr(
               stage == ^arg(:stage) and effective_from <= ^arg(:as_of) and
                 (is_nil(effective_to) or effective_to >= ^arg(:as_of))
             )

      prepare build(sort: [effective_from: :desc, inserted_at: :desc])
    end

    action :plan_grade_demand, :map do
      argument :target_qty, :decimal, allow_nil?: false
      argument :target_bin_share, :decimal, allow_nil?: true, default: 1
      argument :die_per_wafer, :decimal, allow_nil?: true
      argument :as_of, :date, allow_nil?: true, default: &Date.utc_today/0
      argument :process_node_id, :uuid, allow_nil?: true
      argument :die_product_id, :uuid, allow_nil?: true
      argument :package_product_id, :uuid, allow_nil?: true
      argument :vendor_route_id, :uuid, allow_nil?: true

      run Craftplan.Orders.Actions.PlanGradeDemand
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
    validate compare(:expected_yield, greater_than_or_equal_to: 0)
    validate compare(:expected_yield, less_than_or_equal_to: 1)
    validate compare(:confidence, greater_than_or_equal_to: 0)
    validate compare(:confidence, less_than_or_equal_to: 1)
    validate compare(:effective_to, greater_than_or_equal_to: :effective_from)
  end

  attributes do
    uuid_primary_key :id

    attribute :stage, VendorStepStage do
      allow_nil? false
      public? true
    end

    attribute :expected_yield, :decimal do
      allow_nil? false
      default 0
      public? true
    end

    attribute :confidence, :decimal do
      allow_nil? false
      default 1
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

    attribute :source, :string do
      allow_nil? true
      public? true
    end

    attribute :notes, :string do
      allow_nil? true
      public? true
    end

    timestamps()
  end

  relationships do
    belongs_to :process_node, Craftplan.Catalog.ProcessNode do
      allow_nil? true
    end

    belongs_to :die_product, Craftplan.Catalog.DieProduct do
      allow_nil? true
    end

    belongs_to :package_product, Craftplan.Catalog.PackageProduct do
      allow_nil? true
    end

    belongs_to :vendor_route, Craftplan.Orders.VendorRoute do
      allow_nil? true
    end
  end
end
