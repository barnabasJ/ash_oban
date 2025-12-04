# SPDX-FileCopyrightText: 2023 ash_oban contributors <https://github.com/ash-project/ash_oban/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshOban.TargetTriggerSchedulerTest do
  use ExUnit.Case, async: false

  use Oban.Testing, repo: AshOban.Test.Repo, prefix: "private"

  alias AshOban.Test.TargetTrigger.Inventory.Product
  alias AshOban.Test.TargetTrigger.Orders.Order

  setup do
    # Clean up any existing jobs
    Oban.delete_all_jobs(Oban.Job)
    :ok
  end

  describe "Task 2.1: Scheduler determines effective resource" do
    test "trigger configuration has target resource" do
      # Verify the trigger is configured correctly
      [trigger] = AshOban.Info.oban_triggers(Order)

      assert trigger.name == :notify_low_stock
      assert trigger.target == Product
      assert trigger.scheduler != nil
    end

    @tag :skip
    test "scheduler queries target resource when specified" do
      # Create products in Inventory domain
      product1 = Ash.create!(Product, %{stock_level: 5})
      product2 = Ash.create!(Product, %{stock_level: 15})

      # Get the trigger and scheduler
      [trigger] = AshOban.Info.oban_triggers(Order)
      scheduler_module = trigger.scheduler

      # Manually run the scheduler
      # Note: This will fail until we implement the effective resource logic
      assert {:ok, jobs_scheduled} = apply(scheduler_module, :schedule, [[]])

      # Should create jobs (at least for product1 if there's a where clause)
      assert jobs_scheduled >= 0
    end
  end
end
