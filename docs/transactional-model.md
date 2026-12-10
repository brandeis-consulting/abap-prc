# Transactional model

For developers who build processes and for support staff who have to explain what a run did. This page covers how
ABAP-PRC runs every step as its own transaction, when it commits, how it locks, queues and parallelizes, and what a
simulation saves. The rules for your own code are in the [golden rules](golden-rules.md); this page explains why
they exist.

## Three levels

The engine works on three levels. Each level is a chain of layers; each layer does one job.

| Level | Works on | Task |
| --- | --- | --- |
| List | all objects of one call (retry job, run job, resume, processing API) | selects the due objects, splits them into work packages, keeps the order of each queue |
| Object | one processed object | runs one step after the other until the object is FINISHED, a step fails, or a step did nothing |
| Step | one transition of one object | runs the transition in its own session and LUW, commits or rolls back, writes the step |

No error leaves the step level. Every error ends as a failed step with messages and retry data, never as an abort of
the run. How errors are classified and shown: [Error handling](error-handling.md).

## One step, one session, one LUW

ABAP-PRC owns the transaction of every step. A step runs in this order:

1. **New session.** The engine starts the step in a session of its own on the local application server
   (`CL_ABAP_PARALLEL`). The session starts empty: no static attributes, function group globals, BAPI buffers or RAP
   transactional buffer of earlier steps.
2. **Lock.** The engine locks the processed object and reads it again. If it is locked, or another run has
   processed it in the meantime, nothing happens (see [Locks](#locks)).
3. **Local update.** On premise the engine sets `SET UPDATE TASK LOCAL` before your code runs, through
   `ZCL_PRC_UPDATE_TASK_LOCAL`.
4. **Transition.** The engine instantiates the process class, calls `perform_transition` of the transition handler
   for the current state and checks the returned end state against the states of the process.
5. **Save check.** `COMMIT ENTITIES IN SIMULATION MODE` checks that the RAP changes of the transition can be saved
   (`finalize`, `check_before_save`).
6. **Result.** The engine writes the step, its messages and the new state and payload of the object. Nothing is
   committed yet.
7. **Commit.** `COMMIT ENTITIES`, then `COMMIT WORK`. Your changes and the step result are saved together, once.
   `COMMIT WORK` also runs the update function modules that classic BAPIs registered.

After the step, the session of the run writes the messages of the step to the application log and raises an event
for the apps.

### Outcome of a step

Which error leads to which outcome: [Error handling](error-handling.md#what-happens-with-each-kind-of-error). What
is committed in each case:

| Outcome | What is committed | State of the object |
| --- | --- | --- |
| Success | your changes, the step and its messages – in one LUW | the end state returned by the transition |
| Findings | your changes, the step and its findings | the start state; retry data is set |
| Failed step | only the failed step: the engine runs `ROLLBACK ENTITIES` and `ROLLBACK WORK`, then commits the failed step in a new LUW | unchanged; retry data is set |
| Abort of the step session | only the failed step, written by the session of the run | unchanged; retry data is set |
| Object locked or processed in the meantime | nothing – no step is written | unchanged; the object stays due |

Keep in mind:

- The messages that your code collected in an aborted session are lost. The failed step shows the runtime error and
  its cause instead (message `ZPRC_PROCESS_MESSAGE/025`, or `/019` without a short dump).
- Messages that a business object reports in the save phase without `FAILED` arrive only with the commit. The engine
  adds them to the step right after the commit, in a LUW of its own. They never fail the step.
- `COMMIT WORK` and `ROLLBACK WORK` also run on the error paths. A failed step does not leave registered update
  function modules behind.

## What a transition may do

The [golden rules](golden-rules.md) list what to do and what not to do. This table shows what the engine does with
each technique, so you can judge your own case.

| In the transition | What the engine does | Rule |
| --- | --- | --- |
| EML (`MODIFY ENTITIES`) on RAP business objects | Runs the save check, then `COMMIT ENTITIES`. `FAILED` and every E in `REPORTED` fail the step when you pass them to `add_eml_modify_result`. | [Writing data](golden-rules.md#writing-data) |
| `COMMIT ENTITIES`, `COMMIT WORK`, `ROLLBACK ENTITIES`, `ROLLBACK WORK` | Commits once after the save check, rolls back on every error. Your own commit saves half a step before the check; your own rollback discards your changes while the step counts as successful. | [COMMIT WORK / COMMIT ENTITIES](golden-rules.md#commit-work--commit-entities) |
| BAPI without commit | Its update function modules run with the engine's `COMMIT WORK`, locally. Pass the return table to `add_bapi_result`. | [Error handling](golden-rules.md#error-handling) |
| BAPI followed by `BAPI_TRANSACTION_COMMIT`, or a BAPI that commits itself | Not detected. The step ends successfully but is no longer atomic: a later error cannot roll back what was committed. | [COMMIT WORK / COMMIT ENTITIES](golden-rules.md#commit-work--commit-entities) |
| `CALL FUNCTION … IN UPDATE TASK` | Runs locally with the engine's `COMMIT WORK`; discarded with `ROLLBACK WORK` on error. A short dump in the update ends as a failed step with the runtime error. | [Writing data](golden-rules.md#writing-data) |
| bgPF, `STARTING NEW TASK`, `DESTINATION 'NONE'`, `IN BACKGROUND TASK`, `SUBMIT`, scheduling a job | Nothing – the work runs in its own LUW, outside the commit and rollback of the step. | [New sessions and background processing](golden-rules.md#new-sessions-and-background-processing) |
| Follow-up work via `ZCL_PRC_PROCESSING_API` (`create`, `create_and_schedule_bgpf`, `create_and_schedule_job`) | The new objects are saved with the commit of the step; bgPF starts and the job is released with it. If the step fails, nothing is created. | [Follow-up work](golden-rules.md#follow-up-work-via-the-processing-api) |
| Reading data a BAPI buffers | Each step starts with fresh buffers. Inside one step a BAPI may still read its own buffer after a change. | [Reading data](golden-rules.md#reading-data) |
| Two changes where the second needs the committed result of the first | One commit per step: the second change does not see the first one. Use two steps. | [Writing data](golden-rules.md#writing-data) |

## Locks

- The engine and the business object `ZR_PRC_ProcessedObjectTP` use the same classic lock object, `EZPRC_PROC_OBJ`.
  A step therefore collides with every other editor of the same object: an app, another run, a job.
- The engine locks the object before the transition. The lock ends with the commit or rollback of the step, at the
  latest with the end of the step session.
- **Locked means nothing happens.** No step is written, the object stays due and the next run of the retry job
  takes it. A locked object is not an error.
- The other way round, an action in the apps on an object that a step is processing (resume, delete) fails with
  `ZPRC_PROCESS_MESSAGE/009` "Processed object is locked by another user or process".
- The engine does not use `SET LOCKS` of RAP. Classic BAPIs with update function modules stay usable in a step.
- Your own business data is locked as usual by the BAPI or the RAP business object you call. These locks belong to
  the step session and end with its commit or rollback.

## Due objects and queues

An object is due when it is not FINISHED, its *Do Not Process Before* time has passed and its latest step either
succeeded or failed and is due for a retry. Retry intervals:
[Error handling – Retry](error-handling.md#retry).

Objects of the same process with the same queue ID form a **queue**, ordered by queue position. You set both when
you create the object (`queueID`, `queuePosition` of `ZA_PRC_CreateProcessedObject`).

- **Queue rule:** a successor runs only when every predecessor of its queue is FINISHED on the database.
  Predecessors that failed, were locked or were not selected in this call block alike.
- A blocked successor and all objects after it stay untouched: nothing happens to them.
- An object that fails stops its queue until it is FINISHED – by an automatic retry or after a resume.

Use a queue when objects must not overtake each other, e.g. several changes of the same business document.

## Parallel processing

- The engine splits the due objects into work packages: one per queue, one per object without queue.
- A single work package runs in the session of the caller. Several work packages run in parallel, each in a session of its
  own, up to three at a time. The limit is fixed.
- Inside a work package the objects run one after the other, each step in its own session. With several work packages a call
  therefore uses up to six sessions besides its own – three work package sessions, each with one step session.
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

A rollback only takes back what happens inside the LUW of the step. `COMMIT WORK`, remote calls, mails or your own
bgPF in a transition survive it. Let a process allow simulation only if its transition does nothing outside its LUW.

## More

- [Golden rules](golden-rules.md) – the rules for the code of a transition
- [Error handling](error-handling.md) – error types, messages, findings and the header of a step
- [Building an application](building-an-application.md) – process classes, transitions and runs step by step
- [Architecture](architecture.md) – the layers of the engine
- [Operations](operations.md) – jobs, monitoring and troubleshooting
