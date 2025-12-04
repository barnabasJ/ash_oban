# SPDX-FileCopyrightText: 2023 ash_oban contributors <https://github.com/ash-project/ash_oban/graphs.contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshOban.Verifiers.VerifyTargetTest do
  use ExUnit.Case

  defmodule TestDomain do
    use Ash.Domain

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
end
