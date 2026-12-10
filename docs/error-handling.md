# Error handling

For developers who write transitions and for people who operate ABAP-PRC 0.2.0. This page shows what happens with
each kind of error in a step, what the user sees, how the object is retried and how you resume it by hand. The
methods named here are listed in the [API reference](api-reference.md); the rules for your code are the
[golden rules](golden-rules.md).

## The principle

- Every step runs in a session of its own and in one LUW. ABAP-PRC commits it or rolls it back – your transition
  never does. Details: [Transactional model](transactional-model.md).
- An error never stops the run or the other objects. It ends as a **failed step**: the changes of the step are rolled
  back, the step and its messages are written, the object keeps its state and gets a retry time.
- A step fails in three ways: an error reported to the message handler, an exception you do not catch, or an abort
  of the step session. An error result you neither report nor raise does not fail the step – report every result
  to the message handler.
- Each step has one **header**: the message shown for the step in the apps, the error mail and the list of the
  Processed Message app.

## What happens with each kind of error

The column *Result* has three values:

- **Failed step:** all changes of the step are rolled back – also updates it had already registered. The object
  keeps its state and gets a retry time ([Retry](#retry)).
- **Step with findings:** the step is committed with its changes. The object stays in its start state and gets a
  retry time ([Findings](#findings)).
- **No step:** nothing is written or changed; the object stays due.

Messages of class `ZPRC_PROCESS_MESSAGE` are named by number and short name; their texts are in
[Short dumps and session aborts](#short-dumps-and-session-aborts).

| Error in the step | Detected by | Result | Header of the step | Other messages |
| --- | --- | --- | --- | --- |
| Business error: message of type E, A, X or blank added to the message handler | the handler raises `ZCX_PRC_UNIT_OF_WORK_FAILED` | failed step | failure message of the transition, else the last error | all messages of the handler |
| Finding: error added with `i_fail_step = abap_false` | end of the transition | step with findings | the last finding | all messages of the handler |
| RAP: `FAILED` or an E in `REPORTED` of EML | `add_EML_modify_result` | failed step | as business error | as business error |
| RAP: save simulation fails (validations, `check_before_save`) | engine, `COMMIT ENTITIES IN SIMULATION MODE` | failed step | as business error; without `FAILED` also `015` "Save simulation failed; the business object reported no error" | as business error |
| RAP: save fails (`FAILED` in `save_modified`) | engine, `COMMIT ENTITIES` | failed step | as business error; without `FAILED` also `016` "Save failed; the business object reported no error" | the success message of the transition is not written |
| BAPI: error in the return table | `add_bapi_result` | failed step | as business error | all lines of the return table |
| Exception you catch | `add_exception` | failed step | as business error | the exception chain, innermost cause first |
| Exception you do not catch, wrong process definition | engine | failed step | always an error: the failure message, else the exception text | exception chain; messages collected before |
| Short dump, `MESSAGE X`, also in a BAPI or the local update task | abort of the step session | failed step | `025` "Runtime error" | `013` "Short dump", `014` "Error analysis" |
| Unhandled `MESSAGE A` or `MESSAGE E`, also in a BAPI or the local update task | abort of the step session | failed step | `019` "Processing step aborted" with the text of the original message | without short dump search also `012` "See the short dumps" |
| Syntax error in the process class or a transition handler | abort of the step session | failed step | `025` "Runtime error" or `019` "Processing step aborted" | as above |
| Object locked by someone else | engine, before the transition | no step | – | – |
| Lock object of ABAP-PRC not available (`CX_ABAP_LOCK_FAILURE`) | short dump in the step session | failed step | `025` "Runtime error" | `013` "Short dump", `014` "Error analysis" |

### Business errors

Report every operation to the handler right after it ran. The first error raises `ZCX_PRC_UNIT_OF_WORK_FAILED` and
leaves your transition; you do not have to check a state in between.

```abap
MODIFY ENTITIES OF zr_my_bo
  ENTITY MyEntity UPDATE FIELDS ( Status ) WITH VALUE #( ( %key-Id = id Status = 'A' ) )
  FAILED DATA(failed) REPORTED DATA(reported).
get_message_handler( )->add_EML_modify_result( i_failed = failed i_reported = reported ).
```

- To fail on your own decision, issue `MESSAGE e…(…) INTO DATA(dummy)` and call `add_message_from_sy( )`.
- The header is the failure message of your transition (`get_failure_message`). Describe the intent, e.g.
  "Equipment X could not be assigned to a service contract"; the cause follows as detail message. Without a failure
  message the header is the last error.
- A failed step without any error message gets `ZPRC_PROCESS_MESSAGE/002` "Step failed without error message".
- A success message of type E, A or X fails the step: `ZPRC_PROCESS_MESSAGE/023` "Program error: success message &1
  &2 has type &3 (allowed: S, I, W)".

### Findings

A finding is an expected error that should not stop the work, e.g. in a consistency check that reports all errors.

1. Add the error with `i_fail_step = abap_false`, e.g. `add_message_from_sy( i_fail_step = abap_false )`.
2. Return the start state. Declare the transition X → X in the process.
3. Add a summary as the last finding – it becomes the header.

What happens:

- The step is committed with all changes of the transition.
- The object stays in its start state, the step is shown as an error and the object gets a retry time.
- Another end state than the start state fails the step: `ZPRC_PROCESS_MESSAGE/024` "Transition &1 -> &2 ends with
  findings; only &1 -> &1 is allowed".
- `has_errors( )` tells you inside the transition whether there are findings; `has_failed( )` is never true there.

Findings are retried and reported in the error mail like failed steps because they are errors someone has to fix:
once the data is corrected, the next retry repeats the check and the object moves on without a manual resume.

### RAP business objects

- A non-initial `FAILED` fails the step, and so does an E in `REPORTED` without `FAILED`.
- A lock error of the RAP framework (`FAILED` with cause locked) is a business error: the step fails and is retried.
- Before the save, ABAP-PRC simulates it. Errors of validations and `check_before_save` fail the step.
- Errors in the late save (`FAILED` from `save_modified` with `CL_ABAP_BEHAVIOR_SAVER_FAILED`) fail the step.
- **Exception:** messages reported in the late save **without** `FAILED` do not fail the step – RAP saves anyway.
  They are added to the successful step in a LUW of their own right after the commit. If the session ends between
  the commit and this LUW, these messages are lost.
- RAP BOs with own buffers must clear them after `ROLLBACK ENTITIES` (`with … and cleanup` in the behavior
  definition), otherwise data of a failed step reaches a later save.

### BAPIs

- Add the return table with `add_bapi_result`. A line without type counts as error. All lines are kept, then the
  step fails.
- Merge the return tables of several BAPIs that belong together before you add them.
- Updates the BAPI registered before it reported the error are discarded with the step.
- A `MESSAGE E` or `MESSAGE A` inside the BAPI aborts the step session without short dump: header `019` "Processing
  step aborted" with the text of that message. The other messages of the step session are lost.
- A `MESSAGE X` inside the BAPI dumps the step session: header `025` "Runtime error", details `013` "Short dump" and
  `014` "Error analysis".
- An unhandled exception inside the BAPI fails the step with error messages only; the messages of the BAPI are not
  kept.
- A BAPI that commits itself is **not** detected; the step is no longer atomic – see
  [golden rules](golden-rules.md#commit-work--commit-entities).

### Update task errors

ABAP-PRC runs the update task of a step locally and commits with `COMMIT ENTITIES` and `COMMIT WORK`. An error in an
update function module aborts the step session:

- `MESSAGE E` or `MESSAGE A`: header `019` "Processing step aborted" with the text of the update message.
- `MESSAGE X` or a runtime error: header `025` "Runtime error", details `013` "Short dump" and `014` "Error analysis".
- The messages collected in the step before (e.g. warnings of the BAPI) are lost. The object stays in its state.

### Short dumps and session aborts

The step runs in a session of its own. If that session aborts, the run goes on with the next object and the step is
written as failed from outside:

| Header | Text | When |
| --- | --- | --- |
| `ZPRC_PROCESS_MESSAGE/025` | Runtime error &1: &2&3&4 | a short dump was found; &1 is the runtime error, then its cause – for `MESSAGE X` the text of the message |
| `ZPRC_PROCESS_MESSAGE/019` | Processing step aborted: &1&2&3&4 | no short dump, e.g. unhandled `MESSAGE A` or `MESSAGE E`; the text of the original message |

Details as information messages:

| Message | Text |
| --- | --- |
| `ZPRC_PROCESS_MESSAGE/013` | Short dump &1 in program &2 (ST22) |
| `ZPRC_PROCESS_MESSAGE/014` | Error analysis: &1&2&3&4 |
| `ZPRC_PROCESS_MESSAGE/012` | See the short dumps (ST22) of user &1 from &2 UTC |

- The short dump is assigned to its step exactly, also a dump in the local update task.
- Finding the short dump needs the Standard ABAP helper `ZCL_PRC_DUMP_FINDER` (on premise). Without it every abort
  gets header `019` plus `012` with user and time to look up in ST22.
- All other messages of the aborted session are lost; the step carries only the abort messages.

### Syntax errors in a process class

- In the step: a syntax error in the process class or a local transition handler aborts the step session. The step
  fails with an abort header and is retried.
- Outside the step (creating objects, the apps, the log): ABAP-PRC loads the process class through a check first, so
  other objects and the app lists keep working. Where a reason is shown it is `ZPRC_PROCESS_MESSAGE/021` "Process
  class &1 cannot be loaded: &2&3&4".
- `createProcessedObject` rejects the object with `021`. `ZCL_PRC_PROCESSING_API` creates it anyway; its first step
  fails, and the retry job processes it once the class is corrected.

### Locks

There are three kinds of lock errors:

| Situation | What happens |
| --- | --- |
| The processed object is locked by someone else – an app, another run, a job | The step does not start: no step, no message, no change. The object stays due and is processed by the next run of the retry job. The same applies if another run processed the object in the meantime. |
| Your transition hits a lock on business data (RAP `FAILED` with cause locked, BAPI error "locked by user") | Business error: the step fails and is retried by the schedule. This is the main case for the retry intervals. |
| The lock object `EZPRC_PROC_OBJ` is not available (`CX_ABAP_LOCK_FAILURE`) | The step session dumps: failed step with header `025` "Runtime error" and retry. In the apps, resume reports `ZPRC_PROCESS_MESSAGE/010` "Lock object &1 is not available". |

Resume in the apps on an object that is being processed reports `ZPRC_PROCESS_MESSAGE/009` "Processed object is
locked by another user or process".

### Queues

Objects with the same queue ID run in the order of their queue position. A successor runs only when all its
predecessors are `FINISHED`. A failed object therefore blocks the rest of its queue until it is processed
successfully; nothing happens with the blocked objects.

## Retry

After a failed step (or a step with findings) the object gets a retry count and a retry time:

| Failure | Next retry after |
| --- | --- |
| 1st | 5 minutes |
| 2nd | 55 minutes |
| 3rd | 23 hours |
| 4th | 6 days |
| 5th | no automatic retry; retry count `99999` (`ZIF_PRC_PROCESS=>co_max_retry`) |

- The intervals are fixed. They are counted from the time of each failure.
- The **retry job** (`ZAJT_PRC_RETRY_JOB`) processes due objects: not `FINISHED`, "do not process before" passed, and
  either never failed or the retry time reached. Schedule it every 5 minutes – see [Jobs](jobs.md#retry-job).
- The retry job processes only processes for which its user has `ZPRC_PROC` activity 16
  ([Authorizations](authorizations.md#who-needs-what)).
- `P_IGNR` ("Overrule Resume Scheduling") processes failed objects regardless of retry time, also those with used-up
  retries. Use it for one-off runs, not in the periodic job.
- A successful step resets the retry data.
- In a simulation run there is no retry: every object ends in `FINISHED` after one step.

## Manual resume

Fix the cause first – data, customizing, authorization, code. Then resume:

| Where | What |
| --- | --- |
| App *Processing Center – Processed Object*, action **Resume Processing** on an object | resets the retry data and schedules processing via bgPF at once |
| App *Processing Center – Processed Message*, action **Resume Processing** on a message group | resumes every object of the group – all objects of one process whose current header is the same message |

- Resume is possible for objects that are not `FINISHED` and whose "do not process before" time has passed. In the
  Processed Message app it is possible for error groups only.
- You need `ZPRC_PROC` activity 16 for the process. It is checked per object.
- If bgPF cannot be scheduled, the save fails and the app shows the reason.
- Objects of a group that are not resumed are reported with `ZPRC_PROCESS_MESSAGE/020` "&1 of &2 objects not
  resumed (no authorization or locked)" – as warning if some were resumed, as error if none.

The apps are described in [Apps](apps.md); authorizations in [Authorizations](authorizations.md).

## What the user sees

- **Processed Object app:** the object with its state, retry count and next retry time; per step the header, start
  and end state; per step all messages, newest first.
- **Processed Message app:** errors grouped by header message and process, with the number of affected objects and
  resume per group.
- **Run app:** per run the number of objects with and without errors. A run whose job stopped has status "Aborted"
  with the reason.
- **Application log:** one log per run and work package; every message carries the prefix of its object
  (`get_message_prefix_for_log`). The application job of a run job also shows start, all messages and end
  (`ZPRC_RUN/012`, `ZPRC_RUN/013`) or the reason of the abort. Logs expire after 28 days.
- Message texts appear in the logon language of the reader, also for objects processed earlier.

## Errors of the run job itself

A run job that cannot go on stops the run with `abort_run`: the run gets status "Aborted" with the reason, the reason
goes to the application log, the creator is notified, the job ends with `CX_APJ_RT_CONTENT`. Typical reasons:

| Message | Text |
| --- | --- |
| `ZPRC_RUN/014` | No authorization to start runs of application &1 |
| `ZPRC_RUN/001` | Parameter &1 is not defined in job &2 |
| `ZPRC_PROCESS_MESSAGE/026` | Process class &1 does not allow simulation; nothing was processed |
| `ZPRC_PROCESS_MESSAGE/027` | Simulation needs a process with the states START and FINISHED only (&1) |

Errors of single objects do not abort the run: the run finishes, the objects show their failed steps.

## Notifications

- **Error notification (via mail):** the job `ZAJT_PRC_ERROR_NOTIFICATION` sends one mail per process and mail
  address with all objects whose latest step header is an error – findings included. It repeats daily as long as
  the error exists. Objects without mail address and simulation objects are not reported. See
  [Jobs](jobs.md#error-notification-via-mail).
- **Run notification:** at the end of every run, also an aborted one, the creator gets a mail with the result and a link
  to the run, or the reason of the abort. Switch it off with `notify_on_completion`.
- Sending is a process of its own (`PRC_ERROR_NOTIFY`, `PRC_RUN_COMPLETED`). A mail that cannot be sent is a failed
  step like any other: visible in the apps, retried by the retry job, resumable.

Scheduling the jobs: [Jobs](jobs.md); mail setup: [Operations – Mails](operations.md#mails).
