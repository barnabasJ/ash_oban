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
end
