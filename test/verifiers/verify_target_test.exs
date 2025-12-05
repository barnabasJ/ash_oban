# SPDX-FileCopyrightText: 2023 ash_oban contributors <https://github.com/ash-project/ash_oban/graphs.contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshOban.Verifiers.VerifyTargetTest do
  use ExUnit.Case

  defmodule TestDomain do
    use Ash.Domain, validate_config_inclusion?: false

    resources do
      allow_unregistered? true
    end
  end

  defmodule ValidTarget do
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

  describe "Task 1.3: verify_target basic checks" do
    test "allows trigger without target" do
      defmodule NoTargetResource do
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
              action :test_action
              scheduler_cron false
              worker_module_name AshOban.Test.NoTargetWorker
            end
          end
        end
      end

      # Should compile without errors
      assert AshOban.Info.oban_triggers(NoTargetResource)
    end

    test "allows trigger with valid target" do
      defmodule ValidTargetResource do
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
              target(AshOban.Verifiers.VerifyTargetTest.ValidTarget)
              action :test_action
              scheduler_cron false
              worker_module_name AshOban.Test.ValidTargetWorker
            end
          end
        end
      end

      # Should compile without errors
      [trigger] = AshOban.Info.oban_triggers(ValidTargetResource)
      assert trigger.target == AshOban.Verifiers.VerifyTargetTest.ValidTarget
    end

    test "errors when action doesn't exist on trigger resource" do
      assert_raise Spark.Error.DslError, ~r/No such action :nonexistent_action/, fn ->
        defmodule MissingActionResource do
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
          end

          oban do
            triggers do
              trigger :test do
                target(AshOban.Verifiers.VerifyTargetTest.ValidTarget)
                action :nonexistent_action
                scheduler_cron false
              end
            end
          end
        end
      end
    end
  end

  describe "Task 1.5: Comprehensive integration tests" do
    test "allows cross-domain trigger with valid configuration (fixture)" do
      # Fixtures should compile without errors
      triggers = AshOban.Info.oban_triggers(AshOban.Test.TargetTrigger.Orders.Order)

      assert [trigger] = triggers
      assert trigger.name == :notify_low_stock
      assert trigger.target == AshOban.Test.TargetTrigger.Inventory.Product
      assert trigger.action == :notify_low_stock

      assert trigger.worker_module_name ==
               AshOban.Test.TargetTrigger.Orders.Order.NotifyLowStockWorker
    end

    test "target resource exists and is a valid Ash resource" do
      trigger =
        AshOban.Test.TargetTrigger.Orders.Order
        |> AshOban.Info.oban_triggers()
        |> List.first()

      # Target should be a module
      assert is_atom(trigger.target)

      # Target should be loadable
      assert Code.ensure_loaded?(trigger.target)

      # Target should be an Ash resource with a domain
      domain = Ash.Resource.Info.domain(trigger.target)
      assert is_atom(domain)
      assert domain == AshOban.Test.TargetTrigger.Inventory
    end

    test "action exists on trigger resource, not target resource" do
      order_actions = Ash.Resource.Info.actions(AshOban.Test.TargetTrigger.Orders.Order)
      product_actions = Ash.Resource.Info.actions(AshOban.Test.TargetTrigger.Inventory.Product)

      # Action should exist on Order (trigger resource)
      assert Enum.any?(order_actions, fn action -> action.name == :notify_low_stock end)

      # Action should NOT exist on Product (target resource)
      refute Enum.any?(product_actions, fn action -> action.name == :notify_low_stock end)
    end
  end
end
