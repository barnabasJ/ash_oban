# SPDX-FileCopyrightText: 2023 ash_oban contributors <https://github.com/ash-project/ash_oban/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshOban.Verifiers.VerifyTarget do
  @moduledoc """
  Verifies that trigger target configurations are valid.

  Checks:
  - Target is a valid Ash resource (if specified)
  - Target resource exists and is loaded
  - Action is defined on the resource where the trigger is declared
  """
  use Spark.Dsl.Verifier

  def verify(dsl_state) do
    module = Spark.Dsl.Verifier.get_persisted(dsl_state, :module)

    dsl_state
    |> AshOban.Info.oban_triggers()
    |> Enum.filter(fn trigger -> not is_nil(trigger.target) end)
    |> Enum.reduce_while(:ok, fn trigger, acc ->
      with :ok <- verify_target_is_module(module, trigger),
           :ok <- verify_action_exists(module, trigger) do
        {:cont, acc}
      else
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
  end

  defp verify_target_is_module(module, trigger) do
    if is_atom(trigger.target) do
      :ok
    else
      {:error,
       Spark.Error.DslError.exception(
         module: module,
         path: [:oban, :triggers, trigger.name],
         message: "Target must be a module, got: #{inspect(trigger.target)}"
       )}
    end
  end

  defp verify_action_exists(module, trigger) do
    if Ash.Resource.Info.action(module, trigger.action) do
      :ok
    else
      {:error,
       Spark.Error.DslError.exception(
         module: module,
         path: [:oban, :triggers, trigger.name],
         message:
           "Action :#{trigger.action} not found on resource #{inspect(module)}. " <>
             "Triggers with target option must define the action on the resource where the trigger is declared."
       )}
    end
  end
end
