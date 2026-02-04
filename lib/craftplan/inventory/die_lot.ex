defmodule Craftplan.Inventory.DieLot do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Inventory,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "inventory_die_lots"
    repo Craftplan.Repo

    custom_indexes do
      index [:lot_code], unique: true, name: "inventory_die_lots_lot_code_index"
      index [:state], name: "inventory_die_lots_state_index"
      index [:die_product_id], name: "inventory_die_lots_die_product_id_index"
      index [:grade_bin_id], name: "inventory_die_lots_grade_bin_id_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [
        :lot_code,
        :state,
        :die_qty,
        :known_good_die_qty,
        :current_vendor,
        :eta_date,
        :die_product_id,
        :grade_bin_id
      ],
      update: [
        :lot_code,
        :state,
        :die_qty,
        :known_good_die_qty,
        :current_vendor,
        :eta_date,
        :die_product_id,
        :grade_bin_id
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

    attribute :lot_code, :string do
      allow_nil? false
      public? true
    end

    attribute :state, Craftplan.Inventory.Types.SemiconductorLotState do
      allow_nil? false
      default :at_vendor_wait
      public? true
    end

    attribute :die_qty, :decimal do
      allow_nil? false
      default 0
      constraints min: 0
      public? true
    end

    attribute :known_good_die_qty, :decimal do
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
    belongs_to :die_product, Craftplan.Catalog.DieProduct do
      allow_nil? false
    end

    belongs_to :grade_bin, Craftplan.Catalog.GradeBin do
      allow_nil? true
    end
  end

  identities do
    identity :unique_lot_code, [:lot_code]
  end
end
