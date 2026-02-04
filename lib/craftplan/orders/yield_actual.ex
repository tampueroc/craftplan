defmodule Craftplan.Orders.YieldActual do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Orders,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Craftplan.Inventory.Types.SemiconductorLotKind
  alias Craftplan.Orders.Types.VendorStepStage

  postgres do
    table "orders_yield_actuals"
    repo Craftplan.Repo

    custom_indexes do
      index [:stage], name: "orders_yield_actuals_stage_index"
      index [:observed_at], name: "orders_yield_actuals_observed_at_index"
      index [:lot_kind, :lot_id], name: "orders_yield_actuals_lot_index"
      index [:process_node_id], name: "orders_yield_actuals_process_node_id_index"
      index [:die_product_id], name: "orders_yield_actuals_die_product_id_index"
      index [:package_product_id], name: "orders_yield_actuals_package_product_id_index"
      index [:vendor_route_id], name: "orders_yield_actuals_vendor_route_id_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [
        :stage,
        :input_qty,
        :good_qty,
        :scrap_qty,
        :observed_at,
        :vendor_name,
        :source_file,
        :notes,
        :lot_kind,
        :lot_id,
        :process_node_id,
        :die_product_id,
        :package_product_id,
        :vendor_route_id
      ],
      update: [
        :stage,
        :input_qty,
        :good_qty,
        :scrap_qty,
        :observed_at,
        :vendor_name,
        :source_file,
        :notes,
        :lot_kind,
        :lot_id,
        :process_node_id,
        :die_product_id,
        :package_product_id,
        :vendor_route_id
      ]
    ]

    read :by_stage do
      argument :stage, VendorStepStage, allow_nil?: false
      argument :observed_after, :utc_datetime, allow_nil?: true
      argument :observed_before, :utc_datetime, allow_nil?: true

      filter expr(stage == ^arg(:stage))

      prepare fn query, _context ->
        after_dt = Ash.Query.get_argument(query, :observed_after)
        before_dt = Ash.Query.get_argument(query, :observed_before)

        query =
          if is_nil(after_dt) do
            query
          else
            Ash.Query.filter(query, expr(observed_at >= ^after_dt))
          end

        query =
          if is_nil(before_dt) do
            query
          else
            Ash.Query.filter(query, expr(observed_at <= ^before_dt))
          end

        Ash.Query.sort(query, observed_at: :desc, inserted_at: :desc)
      end
    end

    action :planned_vs_actual_by_stage, :map do
      argument :as_of, :date, allow_nil?: true, default: &Date.utc_today/0
      argument :observed_after, :utc_datetime, allow_nil?: true
      argument :observed_before, :utc_datetime, allow_nil?: true
      argument :process_node_id, :uuid, allow_nil?: true
      argument :die_product_id, :uuid, allow_nil?: true
      argument :package_product_id, :uuid, allow_nil?: true
      argument :vendor_route_id, :uuid, allow_nil?: true

      run Craftplan.Orders.Actions.PlannedVsActualYieldByStage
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
    validate compare(:input_qty, greater_than_or_equal_to: 0)
    validate compare(:good_qty, greater_than_or_equal_to: 0)
    validate compare(:scrap_qty, greater_than_or_equal_to: 0)
    validate compare(:good_qty, less_than_or_equal_to: :input_qty)
  end

  attributes do
    uuid_primary_key :id

    attribute :stage, VendorStepStage do
      allow_nil? false
      public? true
    end

    attribute :input_qty, :decimal do
      allow_nil? false
      default 0
      public? true
    end

    attribute :good_qty, :decimal do
      allow_nil? false
      default 0
      public? true
    end

    attribute :scrap_qty, :decimal do
      allow_nil? false
      default 0
      public? true
    end

    attribute :observed_at, :utc_datetime do
      allow_nil? false
      default &DateTime.utc_now/0
      public? true
    end

    attribute :vendor_name, :string do
      allow_nil? true
      public? true
    end

    attribute :source_file, :string do
      allow_nil? true
      public? true
    end

    attribute :notes, :string do
      allow_nil? true
      public? true
    end

    attribute :lot_kind, SemiconductorLotKind do
      allow_nil? true
      public? true
    end

    attribute :lot_id, :uuid do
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
