# Transactional model

For developers who build processes and for support staff who have to explain what a run did. This page covers how
ABAP-PRC runs every step as its own transaction, when it commits, how it locks, queues and parallelizes, and what a
simulation saves. The rules for your own code are in the [golden rules](golden-rules.md).

## Three levels

The engine works on three levels: the **list** of due objects of one call (retry job, run job, resume, processing API),
one processed **object**, and one **step** of an object. The layers of each level:
[Architecture](architecture.md#engine-three-levels).

An error ends as a failed step and never leaves the step level: [Error handling](error-handling.md).

## One step, one session, one LUW

ABAP-PRC owns the transaction of every step. A step runs in this order:

1. **New session.** The engine starts the step in a session of its own on the local application server
   (`CL_ABAP_PARALLEL`). The session starts empty: no static attributes, function group globals, BAPI buffers or RAP
   transactional buffer of earlier steps.
2. **Lock.** The engine locks the processed object and reads it again. If it is locked, or another run has
   processed it in the meantime, nothing happens (see [Locks](#locks)).
3. **Local update.** The engine sets `SET UPDATE TASK LOCAL` before your code runs.
4. **Transition.** The engine instantiates the process class, calls `perform_transition` of the transition handler
   for the current state and checks the returned end state against the states of the process.
5. **Save check.** `COMMIT ENTITIES IN SIMULATION MODE` checks that the RAP changes of the transition can be saved
   (`finalize`, `check_before_save`).
6. **Result.** The engine writes the step, its messages and the new state and payload of the object. Nothing is
   committed yet.
7. **Commit.** `COMMIT ENTITIES`, then `COMMIT WORK`. Your changes and the step result are saved together, once.
   `COMMIT WORK` also runs the update function modules that classic BAPIs registered.

### Outcome of a step

- **Success:** your changes, the step and its messages are saved in one LUW. The object gets the end state returned by
  the transition.
- **Failed step:** the engine runs `ROLLBACK ENTITIES` and `ROLLBACK WORK`, then commits the failed step in a new LUW.
  If the step session aborts, the session of the run writes the failed step.

Which error leads to which result, also findings and the end with an error:
[Error handling](error-handling.md#what-happens-with-each-kind-of-error).

## What a transition may do

The [golden rules](golden-rules.md) list what to do and what not to do. This table shows when the work of a transition
is saved.

| In the transition | Step succeeds | Step fails |
| --- | --- | --- |
| EML on RAP business objects | saved by `COMMIT ENTITIES` after the save check | rolled back |
| BAPI without commit, `CALL FUNCTION … IN UPDATE TASK` | the update function modules run locally with the engine's `COMMIT WORK` | discarded |
| Follow-up work via `ZCL_PRC_PROCESSING_API` (`create`, `create_and_schedule_bgpf`, `create_and_schedule_job`) | the new objects are saved with the step; bgPF starts and the job is released with the commit | nothing is created |

## Locks

- The engine and the business object `ZR_PRC_ProcessedObjectTP` use the same classic lock object, `EZPRC_PROC_OBJ`.
  A step therefore collides with every other editor of the same object: an app, another run, a job.
- The engine locks the object before the transition. The lock ends with the commit or rollback of the step, at the
  latest with the end of the step session.
- **Locked means nothing happens.** No step is written, the object stays due and the next run of the retry job
  takes it. A locked object is not an error.
- The other way round, an action in the apps on an object that a step is processing (resume, delete) fails with
  `ZPRC_PROCESS_MESSAGE/009` "Processed object is locked by another user or process".
- Your own business data is locked as usual by the BAPI or the RAP business object you call. These locks belong to
  the step session and end with its commit or rollback.

## Due objects and queues

An object is due when it is not FINISHED, its *Process From* time has passed and its latest step either
succeeded or failed and is due for a retry. Retry intervals:
[Error handling – Retry](error-handling.md#retry).

Objects of the same process with the same queue ID form a **queue**, ordered by queue position. You set both when
you create the object (`queueID`, `queuePosition` of `ZA_PRC_CreateProcessedObject`).

- **Queue rule:** a successor runs only when every predecessor of its queue is FINISHED on the database.
  Predecessors that failed, were locked or were not selected in this call block alike. Objects with the same position do
  not wait for each other: give every object a different, ascending position.
- A blocked successor and all objects after it stay untouched: nothing happens to them.
- An object that fails stops its queue until it is FINISHED – by an automatic retry or after a resume.

Use a queue when objects must not overtake each other, e.g. several changes of the same business document.

## Parallel processing

- The engine splits the due objects into work packages: one per queue, one per object without queue.
- A single work package runs in the session of the caller. Several work packages run in parallel, each in a session of
  its own, up to three at a time. The limit is fixed.
- Inside a work package the objects run one after the other, each step in its own session. With several work packages a
  call therefore uses up to six sessions besides its own – three work package sessions, each with one step session.
- **Steps of different objects run at the same time.** Whatever they share must cope with that: number assignment,
  counters, the same business document. Use real number ranges and locks, or put objects that touch the same
  document into one queue.

## Simulation runs

A run can run as a simulation: every object is processed, the step and its messages are saved, the changes of the
transition are not. You see what would happen and what would fail before the real run.

- **Who decides:** the run job (`is_simulation` of your class inheriting from `ZCL_PRC_RUN_JOB`, default no). The flag
  is stored with the run. See [Jobs – Run jobs](jobs.md#run-jobs).
- **Who allows it:** the process. `supports_simulation` of `ZIF_PRC_PROCESS` must return `abap_true`, and the process
  may know no states but START and FINISHED (plus START → START for findings).
- **What the engine does:** the transition runs as usual, including the save check. Then the engine rolls back
  (`ROLLBACK ENTITIES`, `ROLLBACK WORK`) and commits only the step. Every step of a simulation starts with the
  message `ZPRC_PROCESS_MESSAGE/028` "Running in simulation mode: nothing was saved".
- **Result:** every object ends in FINISHED after one step – successful or with an error. There is no retry and no
  resume.
- **Checks:** the run job checks the process before the first object exists. If the process does not allow
  simulation, the run is aborted with `ZPRC_PROCESS_MESSAGE/026` or `/027`. The engine checks again per object; then
  the transition is not called and the step fails with the same message.
- **Where you see it:** the Run app shows the flag; the Processed Message app and the error mail leave simulation
  objects out; the run mail carries `[SIMULATION]`. See [Fiori apps](apps.md).

A rollback only takes back what happens inside the LUW of the step. `COMMIT WORK`, remote calls or mails in a transition
survive it. Let a process allow simulation only if its transition does nothing outside its LUW.

## More

- [Golden rules](golden-rules.md) – the rules for the code of a transition
- [Error handling](error-handling.md) – error types, messages, findings and the header of a step
- [Building an application](building-an-application.md) – process classes, transitions and runs step by step
- [Architecture](architecture.md) – the layers of the engine
- [Operations](operations.md) – jobs, monitoring and troubleshooting
