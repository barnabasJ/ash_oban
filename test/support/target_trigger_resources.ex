# SPDX-FileCopyrightText: 2023 ash_oban contributors <https://github.com/ash-project/ash_oban/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshOban.Test.TargetTrigger.Inventory do
  @moduledoc false
  use Ash.Domain, validate_config_inclusion?: false

  resources do
    resource AshOban.Test.TargetTrigger.Inventory.Product
  end
end

defmodule AshOban.Test.TargetTrigger.Inventory.Product do
  @moduledoc false
  use Ash.Resource,
    domain: AshOban.Test.TargetTrigger.Inventory,
    data_layer: Ash.DataLayer.Ets

  ets do
    private? true
  end

  attributes do
    uuid_primary_key :id
    attribute :stock_level, :integer, public?: true
  end

  actions do
    defaults [:read, :destroy, create: :*]
    default_accept [:stock_level]
  end
end

defmodule AshOban.Test.TargetTrigger.Orders do
  @moduledoc false
  use Ash.Domain, validate_config_inclusion?: false

  resources do
    resource AshOban.Test.TargetTrigger.Orders.Order
  end
end

defmodule AshOban.Test.TargetTrigger.Orders.Order do
  @moduledoc false
  use Ash.Resource,
    domain: AshOban.Test.TargetTrigger.Orders,
    extensions: [AshOban],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? true
  end

  oban do
    triggers do
      trigger :notify_low_stock do
        target(AshOban.Test.TargetTrigger.Inventory.Product)
        action :notify_low_stock
        scheduler_cron "* * * * *"
        worker_module_name AshOban.Test.TargetTrigger.Orders.Order.NotifyLowStockWorker
        scheduler_module_name AshOban.Test.TargetTrigger.Orders.Order.NotifyLowStockScheduler
      end
    end
  end

  attributes do
    uuid_primary_key :id
  end

  actions do
    defaults [:read, :destroy, create: :*]
    default_accept []

    action :notify_low_stock, :struct do
      argument :target, :struct,
        allow_nil?: false,
        constraints: [instance_of: AshOban.Test.TargetTrigger.Inventory.Product]

      run fn input, _context ->
        {:ok, %{notified: true, target: input.arguments.target}}
      end
    end
  end
end
