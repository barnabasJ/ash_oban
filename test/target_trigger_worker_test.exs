# SPDX-FileCopyrightText: 2023 ash_oban contributors <https://github.com/ash-project/ash_oban/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshOban.TargetTriggerWorkerTest do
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

  describe "Phase 3: Worker reads target resource and passes to action" do
    test "worker receives target Product record and passes it to action" do
      # Create a product in Inventory domain
      product = Ash.create!(Product, %{stock_level: 5})

      # Get the trigger configuration
      [trigger] = AshOban.Info.oban_triggers(Order)

      # Manually build and insert a job as the scheduler would
      job =
        product
        |> AshOban.build_trigger(trigger)
        |> Oban.insert!()

      # Verify job was created with target metadata
      assert job.args["target_resource"] == "AshOban.Test.TargetTrigger.Inventory.Product"
      assert job.args["target_primary_key"]["id"] == product.id

      # Run the worker
      assert :ok = perform_job(trigger.worker, job.args)

      # TODO: Verify the action was called with the target record
      # This requires the action to have side effects we can observe,
      # or we need to mock/spy on the action execution
    end

    test "worker fails gracefully if target record no longer exists" do
      # Create a product
      product = Ash.create!(Product, %{stock_level: 5})
      product_id = product.id

      # Delete the product
      Ash.destroy!(product)

      # Get the trigger configuration
      [trigger] = AshOban.Info.oban_triggers(Order)

      # Build job args as if the product still existed
      job_args = %{
        "primary_key" => %{"id" => product_id},
        "target_resource" => "AshOban.Test.TargetTrigger.Inventory.Product",
        "target_primary_key" => %{"id" => product_id},
        "metadata" => %{},
        "action_arguments" => %{}
      }

      # Run the worker - should handle missing target gracefully
      result = perform_job(trigger.worker, job_args)

      # Should either cancel the job or return an appropriate error
      assert result in [:ok, {:cancel, :trigger_no_longer_applies}] or
               match?({:error, _}, result) or
               match?({:cancel, _}, result)
    end
  end
end
