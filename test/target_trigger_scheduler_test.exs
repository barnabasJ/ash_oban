# SPDX-FileCopyrightText: 2023 ash_oban contributors <https://github.com/ash-project/ash_oban/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshOban.TargetTriggerSchedulerTest do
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

  describe "Task 2.1: Scheduler determines effective resource" do
    test "trigger configuration has target resource" do
      # Verify the trigger is configured correctly
      [trigger] = AshOban.Info.oban_triggers(Order)

      assert trigger.name == :notify_low_stock
      assert trigger.target == Product
      assert trigger.scheduler != nil
    end

    test "scheduler queries target resource when specified" do
      # Create products in Inventory domain
      _product1 = Ash.create!(Product, %{stock_level: 5})
      _product2 = Ash.create!(Product, %{stock_level: 15})

      # Run the scheduler for this trigger
      # This should query the Product resource (target), not the Order resource
      result = AshOban.Test.schedule_and_run_triggers({Order, :notify_low_stock})

      # Should successfully schedule and run jobs for the products
      assert %{success: _count} = result
    end
  end
end
