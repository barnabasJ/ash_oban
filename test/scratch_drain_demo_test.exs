defmodule AshOban.ScratchDrainDemoTest do
  @moduledoc """
  Scratch test demonstrating behavior differences across Oban testing modes
  and the `drain_queues?` option in `schedule_and_run_triggers`.
  """
  use ExUnit.Case, async: false

  alias AshOban.Test.Domain
  alias AshOban.Test.Triggered

  use AshOban.Test, repo: AshOban.Test.Repo, prefix: "private"

  setup_all do
    AshOban.Test.Repo.start_link()
    Oban.start_link(AshOban.config([Domain], Application.get_env(:ash_oban, :oban)))
    :ok
  end

  setup do
    Oban.delete_all_jobs(Oban.Job)
    :ok
  end

  describe ":manual mode (default)" do
    @describetag pro?: false

    test "schedule_and_run_triggers without drain — returns zeros, jobs sit in queue" do
      Triggered
      |> Ash.Changeset.for_create(:create, %{})
      |> Ash.create!()

      result =
        AshOban.schedule_and_run_triggers({Triggered, :process},
          actor: %AshOban.Test.ActorPersister.FakeActor{id: 1}
        )

      IO.inspect(result, label: ":manual, no drain")

      # Jobs are scheduled but not drained — counts are all zero
      assert result[:success] == 0
      assert result[:failure] == 0
      assert result[:queues_not_drained] != []

      IO.inspect(result[:queues_not_drained], label: ":manual, queues_not_drained")

      # Jobs ARE in the queue, just not drained
      enqueued = all_enqueued(worker: Triggered.AshOban.Scheduler.Process)
      IO.inspect(length(enqueued), label: ":manual, scheduler jobs enqueued")
      assert length(enqueued) >= 1

      # Manually drain to show jobs do run
      manual_drain = Oban.drain_queue(queue: :triggered_process, with_scheduled: true)
      IO.inspect(manual_drain, label: ":manual, manual drain result")
    end

    test "AshOban.Test.schedule_and_run_triggers — drains by default, returns counts" do
      Triggered
      |> Ash.Changeset.for_create(:create, %{})
      |> Ash.create!()

      result =
        AshOban.Test.schedule_and_run_triggers({Triggered, :process},
          actor: %AshOban.Test.ActorPersister.FakeActor{id: 1}
        )

      IO.inspect(result, label: ":manual, Test helper (drains)")

      # Jobs are scheduled AND drained — we get actual counts
      assert result[:success] == 2
      assert result[:queues_not_drained] == []
    end

    test "explicit drain_queues?: true — same as Test helper" do
      Triggered
      |> Ash.Changeset.for_create(:create, %{})
      |> Ash.create!()

      result =
        AshOban.schedule_and_run_triggers({Triggered, :process},
          actor: %AshOban.Test.ActorPersister.FakeActor{id: 1},
          drain_queues?: true
        )

      IO.inspect(result, label: ":manual, explicit drain_queues?: true")

      assert result[:success] == 2
      assert result[:queues_not_drained] == []
    end

    test "low-level: schedule then drain manually" do
      Triggered
      |> Ash.Changeset.for_create(:create, %{})
      |> Ash.create!()

      # Schedule the trigger (inserts scheduler job)
      AshOban.schedule(Triggered, :process)

      # Jobs exist in the queue but haven't run
      enqueued = all_enqueued(worker: Triggered.AshOban.Scheduler.Process)

      IO.inspect(length(enqueued), label: ":manual, scheduler jobs before drain")
      assert length(enqueued) >= 1

      # Drain to execute
      drain_result = Oban.drain_queue(queue: :triggered_process, with_scheduled: true)
      IO.inspect(drain_result, label: ":manual, drain result")
      assert drain_result.success >= 1
    end
  end

  describe ":inline mode" do
    @describetag pro?: false

    test "jobs execute immediately on insert — drain is a no-op" do
      # In :inline mode, jobs run synchronously the moment they're inserted.
      # drain_queue returns zeros because there's nothing left to drain.

      Triggered
      |> Ash.Changeset.for_create(:create, %{})
      |> Ash.create!()

      Oban.Testing.with_testing_mode(:inline, fn ->
        # Scheduling immediately executes the scheduler job,
        # which in turn inserts + immediately executes the worker job.
        AshOban.schedule(Triggered, :process,
          actor: %AshOban.Test.ActorPersister.FakeActor{id: 1}
        )

        # Jobs already ran — nothing left in the queue
        enqueued = all_enqueued(worker: Triggered.AshOban.Scheduler.Process)
        IO.inspect(length(enqueued), label: ":inline, scheduler jobs after schedule")

        # Draining is a no-op — everything already executed
        drain_result = Oban.drain_queue(queue: :triggered_process, with_scheduled: true)
        IO.inspect(drain_result, label: ":inline, drain result (no-op)")
      end)
    end

    test "schedule_and_run_triggers drain counts are zero — jobs already ran inline" do
      # This shows why drain results can be misleading in :inline mode:
      # jobs run during scheduling, so the drain phase finds nothing.

      Triggered
      |> Ash.Changeset.for_create(:create, %{})
      |> Ash.create!()

      Oban.Testing.with_testing_mode(:inline, fn ->
        result =
          AshOban.schedule_and_run_triggers({Triggered, :process},
            actor: %AshOban.Test.ActorPersister.FakeActor{id: 1},
            drain_queues?: true
          )

        IO.inspect(result, label: ":inline, schedule_and_run_triggers with drain")

        # Drain reports zeros — jobs already executed during the schedule phase
        assert result[:success] == 0
        assert result[:queues_not_drained] == []
      end)
    end
  end
end
