defmodule Craftplan.Catalog.IBOMMappingTest do
  use Craftplan.DataCase, async: true

  alias Craftplan.Catalog
  alias Decimal, as: D

  test "supports one-to-many bin to SKU mapping and expected output explosion" do
    actor = Craftplan.DataCase.staff_actor()
    suffix = System.unique_integer([:positive])

    process_node =
      Catalog.ProcessNode
      |> Ash.Changeset.for_create(:create, %{code: "N3M-#{suffix}", name: "3nm Mapping #{suffix}"})
      |> Ash.create!(actor: actor)

    die_product =
      Catalog.DieProduct
      |> Ash.Changeset.for_create(:create, %{
        code: "DIE-M-#{suffix}",
        name: "Mapping Die #{suffix}",
        expected_die_per_wafer: D.new("600"),
        process_node_id: process_node.id
      })
      |> Ash.create!(actor: actor)

    high_perf =
      Catalog.Product
      |> Ash.Changeset.for_create(:create, %{
        name: "High Perf #{suffix}",
        sku: "HP-#{suffix}",
        price: D.new("100"),
        status: :active
      })
      |> Ash.create!(actor: actor)

    standard =
      Catalog.Product
      |> Ash.Changeset.for_create(:create, %{
        name: "Standard #{suffix}",
        sku: "STD-#{suffix}",
        price: D.new("80"),
        status: :active
      })
      |> Ash.create!(actor: actor)

    bin1 =
      Catalog.GradeBin
      |> Ash.Changeset.for_create(:create, %{
        code: "BIN1-#{suffix}",
        name: "Bin 1 #{suffix}",
        sort_order: 1,
        sellable: true
      })
      |> Ash.create!(actor: actor)

    bin2 =
      Catalog.GradeBin
      |> Ash.Changeset.for_create(:create, %{
        code: "BIN2-#{suffix}",
        name: "Bin 2 #{suffix}",
        sort_order: 2,
        sellable: true
      })
      |> Ash.create!(actor: actor)

    mapping =
      Catalog.IBOMMapping
      |> Ash.Changeset.for_create(:create, %{
        code: "IBOM-#{suffix}",
        name: "IBOM #{suffix}",
        process_node_id: process_node.id,
        die_product_id: die_product.id
      })
      |> Ash.create!(actor: actor)

    Catalog.IBOMMappingRule
    |> Ash.Changeset.for_create(:create, %{
      ibom_mapping_id: mapping.id,
      grade_bin_id: bin1.id,
      product_id: high_perf.id,
      default_share: D.new("0.2"),
      priority: 1
    })
    |> Ash.create!(actor: actor)

    Catalog.IBOMMappingRule
    |> Ash.Changeset.for_create(:create, %{
      ibom_mapping_id: mapping.id,
      grade_bin_id: bin2.id,
      product_id: standard.id,
      default_share: D.new("0.8"),
      priority: 2
    })
    |> Ash.create!(actor: actor)

    result =
      Catalog.ibom_expected_outputs!(
        %{
          ibom_mapping_id: mapping.id,
          total_good_qty: D.new("1000")
        },
        actor: actor
      )

    assert length(result.outputs) == 2

    hp = Enum.find(result.outputs, &(&1.sku == high_perf.sku))
    std = Enum.find(result.outputs, &(&1.sku == standard.sku))

    assert D.equal?(hp.expected_qty, D.new("200"))
    assert D.equal?(std.expected_qty, D.new("800"))

    override_result =
      Catalog.ibom_expected_outputs!(
        %{
          ibom_mapping_id: mapping.id,
          total_good_qty: D.new("1000"),
          bin_shares: %{
            bin1.code => D.new("0.35"),
            bin2.code => D.new("0.65")
          }
        },
        actor: actor
      )

    hp_override = Enum.find(override_result.outputs, &(&1.sku == high_perf.sku))
    std_override = Enum.find(override_result.outputs, &(&1.sku == standard.sku))

    assert D.equal?(hp_override.expected_qty, D.new("350"))
    assert D.equal?(std_override.expected_qty, D.new("650"))
  end
end
