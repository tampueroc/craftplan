defmodule Craftplan.Orders.VendorStep do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Orders,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "orders_vendor_steps"
    repo Craftplan.Repo

    custom_indexes do
      index [:vendor_route_id, :step_order],
        unique: true,
        name: "orders_vendor_steps_route_step_order_index"

      index [:stage], name: "orders_vendor_steps_stage_index"
      index [:vendor_route_id], name: "orders_vendor_steps_vendor_route_id_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:vendor_route_id, :stage, :step_order, :vendor_name, :lead_time_days],
      update: [:vendor_route_id, :stage, :step_order, :vendor_name, :lead_time_days]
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

    attribute :stage, Craftplan.Orders.Types.VendorStepStage do
      allow_nil? false
      public? true
    end

    attribute :step_order, :integer do
      allow_nil? false
      constraints min: 1
      public? true
    end

    attribute :vendor_name, :string do
      allow_nil? false
      public? true
    end

    attribute :lead_time_days, :integer do
      allow_nil? false
      default 0
      constraints min: 0
      public? true
    end

    timestamps()
  end

  relationships do
    belongs_to :vendor_route, Craftplan.Orders.VendorRoute do
      allow_nil? false
    end
  end
end
