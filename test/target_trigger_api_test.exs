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
    test "run_trigger works with target records directly" do
      # Create a product
      product = Ash.create!(Product, %{stock_level: 5})

      # Get the trigger from Order resource
      trigger = AshOban.Info.oban_trigger(Order, :notify_low_stock)

      # Use run_trigger with the target record
      job = AshOban.run_trigger(product, trigger)

      # Verify job was created correctly
      assert job.args["target_resource"] == "AshOban.Test.TargetTrigger.Inventory.Product"
      assert job.args["target_primary_key"]["id"] == product.id

      # Run the job to verify it works end-to-end
      assert :ok = perform_job(trigger.worker, job.args)
    end

    test "run_triggers works with multiple target records" do
      # Create multiple products
      product1 = Ash.create!(Product, %{stock_level: 5})
      product2 = Ash.create!(Product, %{stock_level: 3})

      # Get the trigger from Order resource
      trigger = AshOban.Info.oban_trigger(Order, :notify_low_stock)

      # Use run_triggers with multiple target records
      jobs = AshOban.run_triggers([product1, product2], trigger)

      # Verify both jobs were created
      assert length(jobs) == 2

      # Verify jobs were created correctly
      Enum.each(jobs, fn job ->
        assert job.args["target_resource"] == "AshOban.Test.TargetTrigger.Inventory.Product"
        assert job.args["target_primary_key"]["id"] in [product1.id, product2.id]
      end)
    end

    test "build_trigger works with target records directly" do
      # Create a product
      product = Ash.create!(Product, %{stock_level: 5})

      # Get the trigger from Order resource
      trigger = AshOban.Info.oban_trigger(Order, :notify_low_stock)

      # Use build_trigger with the target record (doesn't insert)
      job_changeset = AshOban.build_trigger(product, trigger)

      # Verify job args include target metadata
      assert job_changeset.changes.args["target_resource"] ==
               "AshOban.Test.TargetTrigger.Inventory.Product"

      assert job_changeset.changes.args["target_primary_key"]["id"] == product.id
    end
  end
end
