defmodule Craftplan.Inventory.LotGenealogyLink do
  @moduledoc false
  use Ash.Resource,
    otp_app: :craftplan,
    domain: Craftplan.Inventory,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Craftplan.Inventory.Types.SemiconductorLotKind

  postgres do
    table "inventory_lot_genealogy_links"
    repo Craftplan.Repo

    custom_indexes do
      index [:parent_lot_kind, :parent_lot_id], name: "inventory_lot_genealogy_links_parent_index"
      index [:child_lot_kind, :child_lot_id], name: "inventory_lot_genealogy_links_child_index"

      index [:parent_lot_kind, :parent_lot_id, :child_lot_kind, :child_lot_id],
        unique: true,
        name: "inventory_lot_genealogy_links_unique_edge_index"
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [
        :parent_lot_kind,
        :parent_lot_id,
        :child_lot_kind,
        :child_lot_id,
        :quantity,
        :uom,
        :event_at
      ],
      update: [:quantity, :uom, :event_at]
    ]

    read :for_parent do
      argument :parent_lot_kind, SemiconductorLotKind, allow_nil?: false
      argument :parent_lot_id, :uuid, allow_nil?: false

      filter expr(parent_lot_kind == ^arg(:parent_lot_kind) and parent_lot_id == ^arg(:parent_lot_id))

      prepare build(sort: [event_at: :asc, inserted_at: :asc])
    end

    read :for_child do
      argument :child_lot_kind, SemiconductorLotKind, allow_nil?: false
      argument :child_lot_id, :uuid, allow_nil?: false

      filter expr(child_lot_kind == ^arg(:child_lot_kind) and child_lot_id == ^arg(:child_lot_id))
      prepare build(sort: [event_at: :asc, inserted_at: :asc])
    end

    action :lot_tree, :map do
      argument :root_lot_kind, SemiconductorLotKind, allow_nil?: false
      argument :root_lot_id, :uuid, allow_nil?: false

      argument :max_depth, :integer,
        allow_nil?: false,
        default: 10,
        constraints: [min: 1, max: 100]

      run Craftplan.Inventory.Actions.LotGenealogyTree
    end

    action :split_lot, :map do
      argument :parent_lot_kind, SemiconductorLotKind, allow_nil?: false
      argument :parent_lot_id, :uuid, allow_nil?: false
      argument :children, {:array, :map}, allow_nil?: false
      argument :event_at, :utc_datetime, allow_nil?: true

      run Craftplan.Inventory.Actions.SplitLot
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
    validate compare(:quantity, greater_than: 0)
    validate compare(:parent_lot_id, is_not_equal: :child_lot_id)
  end

  attributes do
    uuid_primary_key :id

    attribute :parent_lot_kind, SemiconductorLotKind do
      allow_nil? false
      public? true
    end

    attribute :parent_lot_id, :uuid do
      allow_nil? false
      public? true
    end

    attribute :child_lot_kind, SemiconductorLotKind do
      allow_nil? false
      public? true
    end

    attribute :child_lot_id, :uuid do
      allow_nil? false
      public? true
    end

    attribute :quantity, :decimal do
      allow_nil? false
      constraints min: 0
      public? true
    end

    attribute :uom, :string do
      allow_nil? false
      default "piece"
      public? true
    end

    attribute :event_at, :utc_datetime do
      allow_nil? false
      default &DateTime.utc_now/0
      public? true
    end

    timestamps()
  end
end
