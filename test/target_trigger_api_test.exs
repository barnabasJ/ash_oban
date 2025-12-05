# SPDX-FileCopyrightText: 2023 ash_oban contributors <https://github.com/ash-project/ash_oban/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshOban.TargetTriggerApiTest do
  use ExUnit.Case, async: false

  use Oban.Testing, repo: AshOban.Test.Repo, prefix: "private"

  alias AshOban.Test.TargetTrigger.Inventory.Product
  alias AshOban.Test.TargetTrigger.Orders.Order

  setup_all do
    AshOban.Test.Repo.start_link()

    Oban.start_link(
      AshOban.config([AshOban.Test.TargetTrigger.Orders], Application.get_env(:ash_oban, :oban))
    )

    :ok
  end

  setup do
    # Clean up any existing jobs
    Oban.delete_all_jobs(Oban.Job)
    :ok
  end

  describe "Phase 5: Public API for cross-domain triggers" do
    test "run_trigger works with new cross-domain API" do
      # Create a product
      product = Ash.create!(Product, %{stock_level: 5})

      # Use the new API: specify resource where trigger is defined, pass target
      job = AshOban.run_trigger(Order, :notify_low_stock, target: product)

      # Verify job was created correctly
      assert job.args["target_resource"] == "AshOban.Test.TargetTrigger.Inventory.Product"
      assert job.args["target_primary_key"]["id"] == product.id

      # Run the job to verify it works end-to-end
      trigger = AshOban.Info.oban_trigger(Order, :notify_low_stock)
      assert :ok = perform_job(trigger.worker, job.args)
    end

    test "run_triggers works with new cross-domain API" do
      # Create multiple products
      product1 = Ash.create!(Product, %{stock_level: 5})
      product2 = Ash.create!(Product, %{stock_level: 3})

      # Use the new API: specify resource where trigger is defined, pass targets
      jobs = AshOban.run_triggers(Order, :notify_low_stock, targets: [product1, product2])

      # Verify both jobs were created
      assert length(jobs) == 2

      # Verify jobs were created correctly
      Enum.each(jobs, fn job ->
        assert job.args["target_resource"] == "AshOban.Test.TargetTrigger.Inventory.Product"
        assert job.args["target_primary_key"]["id"] in [product1.id, product2.id]
      end)
    end

    test "run_trigger still works with old API (passing trigger struct)" do
      # Create a product
      product = Ash.create!(Product, %{stock_level: 5})

      # Get the trigger from Order resource
      trigger = AshOban.Info.oban_trigger(Order, :notify_low_stock)

      # Old API still works: pass record and trigger struct
      job = AshOban.run_trigger(product, trigger)

      # Verify job was created correctly
      assert job.args["target_resource"] == "AshOban.Test.TargetTrigger.Inventory.Product"
      assert job.args["target_primary_key"]["id"] == product.id
    end

    test "run_trigger raises error if trigger not found" do
      product = Ash.create!(Product, %{stock_level: 5})

      assert_raise ArgumentError, ~r/Trigger :nonexistent not found/, fn ->
        AshOban.run_trigger(Order, :nonexistent, target: product)
      end
    end
  end
end
