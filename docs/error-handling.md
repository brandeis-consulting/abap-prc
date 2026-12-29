# Error handling

For developers who write transitions and for people who operate ABAP-PRC. This page shows what happens with
each kind of error in a step, what the user sees, how the object is retried and how you resume it by hand. The
methods named here are listed in the [API reference](api-reference.md); the rules for your code are the
[golden rules](golden-rules.md).

## The principle

- ABAP-PRC commits or rolls back every step – your transition never does
  ([Transactional model](transactional-model.md)).
- An error never stops the run or the other objects. It ends as a **failed step**: the changes of the step are rolled
  back, the step and its messages are written, the object keeps its state and gets a retry time.
- A step fails in three ways: an error reported to the message handler, an exception you do not catch, or an abort
  of the step session. An error result you neither report nor raise does not fail the step – report every result
  to the message handler.
- Each step has one **header**: the message shown for the step in the apps and the error mail. The Processed Message app
  lists every error of the latest step, not only the header.

## What happens with each kind of error

The column *Result* has four values:

- **Failed step:** all changes of the step are rolled back – also updates it had already registered. The object
  keeps its state and gets a retry time ([Retry](#retry)).
- **Step with findings:** the step is committed with its changes. The object stays in its start state and gets a
  retry time ([Findings](#findings)).
- **End with an error:** all changes of the step are rolled back. The object is `FINISHED` with the error as result,
  without retry and resume ([End with an error](#end-with-an-error)).
- **No step:** nothing is written or changed; the object stays due.

Messages of class `ZPRC_PROCESS_MESSAGE` are named by number and short name; their texts are in
[Short dumps and session aborts](#short-dumps-and-session-aborts).

| Error in the step | Result | Header of the step | Other messages |
| --- | --- | --- | --- |
| Business error: message of type E, A, X or blank added to the message handler | failed step | failure message of the transition, else the last error | all messages of the handler |
| Finding: error added with `i_fail_step = abap_false` | step with findings | the last finding | all messages of the handler |
| RAP: `FAILED` or an E in `REPORTED`, passed to `add_EML_modify_result` | failed step | as business error | as business error |
| RAP: the save simulation fails (validations, `check_before_save`) | failed step | as business error; without `FAILED` also `015` "Save simulation failed; the business object reported no error" | as business error |
| RAP: the save fails (`FAILED` in `save_modified`) | failed step | as business error; without `FAILED` also `016` "Save failed; the business object reported no error" | as business error |
| BAPI: error in the return table, passed to `add_bapi_result` | failed step | as business error | all lines of the return table |
| Exception you catch and pass to `add_exception` | failed step | as business error | the exception chain, innermost cause first |
| Exception you do not catch, wrong process definition | failed step | the exception text, not the failure message | exception chain; messages collected before |
| Short dump, `MESSAGE X`, also in a BAPI or an update function module | failed step | `025` "Runtime error" | `013` "Short dump", `014` "Error analysis" |
| Unhandled `MESSAGE A` or `MESSAGE E`, also in a BAPI or an update function module | failed step | `019` "Processing step aborted" with the text of the original message | without short dump search also `012` "See the short dumps" |
| Syntax error in the process class or a transition handler | failed step | `025` "Runtime error" or `019` "Processing step aborted" | as above |
| Processed object locked by someone else | no step | – | – |

### Business errors

Report every operation to the handler right after it ran. The first error raises `ZCX_PRC_UNIT_OF_WORK_FAILED` and
leaves your transition; you do not have to check a state in between.

```abap
MODIFY ENTITIES OF zr_prc_demo_servicecontract
       ENTITY ServiceContractItem
       UPDATE FIELDS ( EquipmentId )
       WITH VALUE #( ( UUID = ls_free_item-UUID EquipmentId = i_processed_object_ext_id ) )
       FAILED DATA(ls_failed)
       REPORTED DATA(ls_reported).
get_message_handler( )->add_eml_modify_result( i_failed   = ls_failed
                                               i_reported = ls_reported ).
```

From the demo process `DEMO_EQUI_ASSIGN_CONTRACT` (class `ZCL_PRC_DEMO_EQUI_ASSIGN_PROC`).

- To fail on your own decision, issue `MESSAGE e…(…) INTO DATA(dummy)` and call `add_message_from_sy( )`.
- The header is the failure message of your transition (`get_failure_message`). Describe the intent, e.g.
  "Equipment X could not be assigned to a service contract"; the cause follows as detail message. Without a failure
  message the header is the last error. In the Processed Message app the failure message and each cause have a row of
  their own.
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
  findings; only &1 -> &1 is allowed". The exception is a transition that [may end with an error](#end-with-an-error).
- `has_errors( )` tells you inside the transition whether there are findings.
- Findings are retried and reported in the error mail like failed steps. Once the data is corrected, the next retry
  repeats the check and the object moves on without a manual resume.

Example: `ZCL_PRC_DEMO_CONS_CHECK_PROC` (demo *Consistency check*).

### End with an error

Some errors are final: a retry or resume would only meet the same error again. Example: in the demo *Billing run*
(`ZCL_PRC_DEMO_BILLING_PROC`), the total of a contract is above the approval limit of the run, and the total is known
only after all items are priced. Such an object can end with the error instead of being retried.

1. Declare it at the transition `START` → `FINISHED` with `errors_allowed`:

   ```abap
   r_transitions = VALUE #( ( start_state    = zif_prc_process~co_start
                              end_state      = zif_prc_process~co_finished
                              errors_allowed = abap_true ) ).
   ```

2. Add the error with `i_fail_step = abap_false` and let the transition end in `FINISHED`.

What happens:

- **The changes of the transition are rolled back** (`ROLLBACK ENTITIES`, `ROLLBACK WORK`), as in a simulation. Only
  the step with its messages and the object with the payload returned by the transition are saved. What survives a
  rollback – an own `COMMIT WORK`, a remote call – is not undone.
- The last message of the step is the information `ZPRC_PROCESS_MESSAGE/030` "Changes of this step were rolled back".
  The messages of the transition stay as they are, also those about changes that are not saved.
- The object is `FINISHED`, the last error is the header. The run counts the object as an error.
- The object no longer blocks its queue: its successors run. If they must not run after such an error, let the step
  fail.

`errors_allowed` only opens the option. An error added as usual, an exception you do not catch and a short dump still
fail the step, with retry and resume. So one transition can have both: errors that somebody can correct, and errors
that are final.

The process may know no states but `START` and `FINISHED` (plus `START` → `START` for findings): with more steps, an
object could end with an error although its earlier steps are saved. Otherwise every step fails with
`ZPRC_PROCESS_MESSAGE/029` "Ending with an error needs the states START and FINISHED only (&1)", and the transition
is not called.

| | Findings | End with an error |
| --- | --- | --- |
| Transition | `START` → `START`, or any other X → X | `START` → `FINISHED` with `errors_allowed` |
| Changes of the transition | **saved** | **rolled back** |
| Object afterwards | start state, retry time | `FINISHED`, no retry, no resume |
| Error mail | reported | not reported |
| Use it when | somebody corrects the cause, the check is repeated | nothing can be corrected for this object |

### RAP business objects

- Messages that a business object reports in the late save **without** `FAILED` do not fail the step – RAP saves
  anyway. They are added to the successful step in a LUW of their own right after the commit. If the session ends
  between the commit and this LUW, these messages are lost.
- RAP BOs with own buffers must clear them after `ROLLBACK ENTITIES` (`with … and cleanup` in the behavior
  definition), otherwise data of a failed step reaches a later save.

### BAPIs

- Add the return table with `add_bapi_result`. A line without type counts as error. All lines are kept, then the
  step fails.
- An unhandled exception inside the BAPI fails the step with the messages of the exception only; the messages of the
  BAPI are not kept.
- A BAPI that commits itself: see [A commit in the transition](#a-commit-in-the-transition).

### A commit in the transition

A transition must not commit, and neither must the BAPIs it calls. If one does, the changes made before the commit are
saved, even if the step then fails, runs in a simulation or [ends with an error](#end-with-an-error). A retry does the
same work again. After the commit the update task is no longer local: an error in an update function module that is
registered later does not fail the step; check SM13. ABAP-PRC cannot prevent this. If it detects the commit, it adds the
warning `ZPRC_PROCESS_MESSAGE/036` "COMMIT in the step: changes made before it cannot be rolled back", once per step.
State, retry and header of the step do not change.

What to do: remove the commit; ABAP-PRC commits the step. If a BAPI commits and you cannot change it, give it a step of
its own and make sure that a repeated call does no harm; the warning then stays.

| Detected | Not detected, e.g. |
| --- | --- |
| `COMMIT WORK`, also with `AND WAIT` | the implicit database commit of `WAIT` and of RFC calls |
| `BAPI_TRANSACTION_COMMIT` | function module `DB_COMMIT`, `COMMIT CONNECTION` |
| `COMMIT ENTITIES` with changes of RAP business objects | a commit in another session: RFC, `STARTING NEW TASK`, `SUBMIT` |

- No warning does not prove that a step has no commit. A step that ends with a short dump or session abort loses the
  warning with its other messages.
- The warning needs the Standard ABAP helper `ZCL_PRC_COMMIT_WATCH`. Without it nothing is reported.
- Unit tests with `ZCL_PRC_TRANSITION_HANDLR_TEST` do not show the warning.

A rollback of your own (`ROLLBACK WORK`, `ROLLBACK ENTITIES`) is not reported at all: it discards your changes, and the
step is still recorded as successful.

### Update task errors

ABAP-PRC runs the update task of a step locally. An error in an update function module therefore aborts the step session
and fails the step, with the headers of the next section.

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

- Finding the short dump needs the Standard ABAP helper `ZCL_PRC_DUMP_FINDER`. Without it every abort
  gets header `019` plus `012` with user and time to look up in ST22.
- All other messages of the aborted session are lost, e.g. warnings of a BAPI; the step carries only the abort messages.

### Syntax errors in a process class

- In the step: a syntax error in the process class or a local transition handler aborts the step session. The step
  fails with an abort header and is retried.
- Outside the step (creating objects, the apps, the log), other objects and the app lists keep working. Where a reason
  is shown it is `ZPRC_PROCESS_MESSAGE/021` "Process class &1 cannot be loaded: &2&3&4".
- `createProcessedObject` rejects the object with `021`. `ZCL_PRC_PROCESSING_API` creates it anyway; its first step
  fails, and the retry job processes it once the class is corrected.
- A process class that needs a C1 release and has none (Standard ABAP or another software component) is reported
  everywhere, also in the step, with `ZPRC_PROCESS_MESSAGE/035` "Process class &1 is not released for ABAP Cloud: release
  it with C1".
- A run whose process class cannot be used is aborted with the same message before it selects anything.

### Locks

There are three kinds of lock errors:

| Situation | What happens |
| --- | --- |
| The processed object is locked by someone else – an app, another run, a job | No step, no message, no change: the object stays due ([Transactional model – Locks](transactional-model.md#locks)). |
| Your transition hits a lock on business data (RAP `FAILED` with cause locked, BAPI error "locked by user") | Business error: the step fails and is retried by the schedule. |
| The lock object `EZPRC_PROC_OBJ` is not available (`CX_ABAP_LOCK_FAILURE`) | The step session dumps: failed step with header `025` "Runtime error" and retry. In the apps, resume reports `ZPRC_PROCESS_MESSAGE/010` "Lock object &1 is not available". |

### Queues

A failed object, also one with findings, blocks its successors in the [queue](transactional-model.md#due-objects-and-queues)
until it is `FINISHED`.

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
- The **retry job** (`ZAJT_PRC_RETRY_JOB`) processes the
  [due objects](transactional-model.md#due-objects-and-queues). Schedule it every 5 minutes – see
  [Jobs](jobs.md#retry-job).
- The retry job processes only processes for which its user has `ZPRC_PROC` activity 16; it skips the others without a
  message ([Set up the jobs](authorizations.md#5-set-up-the-jobs)).
- `P_IGNR` ("Overrule Resume Scheduling") processes failed objects regardless of retry time, also those with used-up
  retries. Use it for one-off runs, not in the periodic job.
- A successful step resets the retry data.

## Manual resume

Fix the cause first – data, customizing, authorization, code. Then resume in the app *Processed Object* or, for all objects
with the same message, in *Processed Message*: the retry data is reset and the object is processed via bgPF at once. You
need `ZPRC_PROC` 16 for the process. When a resume is not possible: [Apps](apps.md#actions).

## Errors of the run job itself

A run job that cannot go on stops the run with `abort_run`: the run gets status "Aborted" with the reason, the reason
goes to the application log, the creator is notified, the job ends with `CX_APJ_RT_CONTENT`. Typical reasons:

| Message | Text |
| --- | --- |
| `ZPRC_RUN/014` | No authorization to start runs with the run name &1 |
| `ZPRC_RUN/015` | Run &1 does not have the run name &2 – this run is not changed, the reason is only in the application log |
| `ZPRC_RUN/001` | Parameter &1 is not defined in job &2 – a run started from an app stays "Planned" and no mail is sent; the reason is only in the log of the application job |
| `ZPRC_PROCESS_MESSAGE/021` | Process class &1 cannot be loaded: &2&3&4 |
| `ZPRC_PROCESS_MESSAGE/035` | Process class &1 is not released for ABAP Cloud: release it with C1 |
| `ZPRC_PROCESS_MESSAGE/032` | Process class &1 belongs to process '&2', not to process '&3' – correct `get_process` of the run job |
| `ZPRC_PROCESS_MESSAGE/026` | Process class &1 does not allow simulation; nothing was processed |
| `ZPRC_PROCESS_MESSAGE/027` | Simulation needs a process with the states START and FINISHED only (&1) |

A run job that is scheduled directly and fails with `ZPRC_RUN/014` creates no run; see the log of the application job.

Errors of single objects do not abort the run: the run finishes, the objects show their failed steps.

## Notifications

- The [error notification job](jobs.md#error-notification-via-mail) mails the objects whose latest step is an error, findings
  included, until the error is solved.
- At the end of every run, also an aborted one, its creator gets a mail. Switch it off with `notify_on_completion`.
- A mail that cannot be sent is a failed step like any other: visible in the apps, retried, resumable. Mail setup:
  [Operations – Mails](operations.md#mails).
