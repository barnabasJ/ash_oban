# SPDX-FileCopyrightText: 2023 ash_oban contributors <https://github.com/ash-project/ash_oban/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshOban.TargetTriggerDslTest do
  use ExUnit.Case

  describe "Task 1.1: Trigger struct target field" do
    test "trigger struct includes target field" do
      trigger = %AshOban.Trigger{name: :test, target: MyApp.TargetResource}
      assert trigger.target == MyApp.TargetResource
    end
  end

  describe "Task 1.2: DSL target option" do
    defmodule TestDomain do
      use Ash.Domain, extensions: [], validate_config_inclusion?: false

      resources do
        allow_unregistered? true
      end
    end

    defmodule OtherResource do
      use Ash.Resource,
        domain: TestDomain,
        data_layer: Ash.DataLayer.Ets

      ets do
        private? true
      end

      attributes do
        uuid_primary_key :id
      end

      actions do
        default_accept []
        defaults [:read, :destroy]
      end
    end

    test "can define trigger with target option" do
      defmodule TestResource do
        use Ash.Resource,
          domain: TestDomain,
          extensions: [AshOban],
          data_layer: Ash.DataLayer.Ets

        ets do
          private? true
        end

        attributes do
          uuid_primary_key :id
        end

        actions do
          default_accept []
          defaults [:read, :destroy]

          action :test_action, :struct do
            run(fn _input, _context -> {:ok, %{}} end)
          end
        end

        oban do
          triggers do
            trigger :test do
              target(AshOban.TargetTriggerDslTest.OtherResource)
              action :test_action
              scheduler_cron false
              worker_module_name AshOban.Test.DslTestWorker
            end
          end
        end
      end

      [trigger] = AshOban.Info.oban_triggers(TestResource)
      assert trigger.target == AshOban.TargetTriggerDslTest.OtherResource
    end
  end
end
