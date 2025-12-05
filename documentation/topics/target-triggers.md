<!--
SPDX-FileCopyrightText: 2023 ash_oban contributors
SPDX-License-Identifier: MIT
-->

# Target Triggers

## Overview

Target triggers allow you to define triggers in one resource that react to
records from a different resource. This enables decoupled architectures where
domains don't need to know about each other.

## Example Use Case

Consider an e-commerce application with separate `Orders` and `Inventory`
domains. You want the Orders domain to send notifications when products are low
in stock, but the Inventory domain shouldn't need to know about Orders or
notifications.

## Basic Usage

```elixir
defmodule MyApp.Orders.Order do
  use Ash.Resource,
    domain: MyApp.Orders,
    extensions: [AshOban]

  oban do
    triggers do
      trigger :notify_low_stock do
        # Target a resource from a different domain
        target MyApp.Inventory.Product
        action :notify_low_stock
        where expr(stock_level < 10)
        scheduler_cron "*/5 * * * *"
      end
    end
  end

  actions do
    action :notify_low_stock do
      # Receive the target record
      argument :target, :map, allow_nil?: false

      run fn input, _context ->
        product = input.arguments.target

        Notifications.send_low_stock_alert(product)

        {:ok, "Notification sent"}
      end
    end
  end
end
```

**Key points:**

- Trigger defined on `Order`, targets `Product`
- Scheduler queries `Product` using the `where` clause
- Action runs on `Order`, receives `Product` via `:target` argument

## How It Works

When a trigger has a `target` option:

1. **Scheduler**: Queries the **target resource** and creates jobs for matches
2. **Worker**: Reads the target record and executes the action on the
   **trigger's resource**
3. **Action**: Receives the target record via the `:target` argument

## Manual Invocation

Trigger actions manually for specific target records:

```elixir
# Single record
product = Ash.get!(MyApp.Inventory.Product, product_id)
AshOban.run_trigger(MyApp.Orders.Order, :notify_low_stock, target: product)

# Multiple records
products = Ash.read!(MyApp.Inventory.Product)
AshOban.run_triggers(MyApp.Orders.Order, :notify_low_stock, targets: products)
```

## Complete Example

```elixir
# Inventory Domain (no knowledge of Orders)
defmodule MyApp.Inventory.Product do
  use Ash.Resource, domain: MyApp.Inventory

  attributes do
    uuid_primary_key :id
    attribute :name, :string
    attribute :stock_level, :integer
  end

  actions do
    defaults [:read, :create, :update]
  end
end

# Orders Domain (reacts to Inventory)
defmodule MyApp.Orders.Order do
  use Ash.Resource,
    domain: MyApp.Orders,
    extensions: [AshOban]

  attributes do
    uuid_primary_key :id
  end

  oban do
    triggers do
      trigger :notify_low_stock do
        target MyApp.Inventory.Product
        action :notify_low_stock
        where expr(stock_level < 10)
        scheduler_cron "*/5 * * * *"
      end
    end
  end

  actions do
    action :notify_low_stock do
      argument :target, :map, allow_nil?: false

      run fn input, _context ->
        product = input.arguments.target

        MyApp.Notifications.send_low_stock_alert(
          product_name: product.name,
          stock_level: product.stock_level
        )

        {:ok, "Alert sent"}
      end
    end
  end
end
```

## See Also

- [Triggers and Scheduled Actions](/documentation/topics/triggers-and-scheduled-actions.md) -
  General trigger documentation
- [Getting Started](/documentation/tutorials/getting-started-with-ash-oban.md) -
  AshOban setup guide
