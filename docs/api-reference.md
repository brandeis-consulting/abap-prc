# API reference

For developers who build processes on ABAP-PRC 1.0 or start them from their own code. This page lists every
public interface, class, view and RAP action with its signature. How to use them step by step:
[Building an application](building-an-application.md). Rules for the code of a transition:
[Golden rules](golden-rules.md).

Only the objects on this page are public API. Everything else in the repositories is internal and may change
without notice. A C1 release contract alone does not make an object public API: some objects are released for
technical reasons only.

Not public API either: the events `zz_…` and the action `triggerChangedEvent` (they refresh the apps of ABAP-PRC), the
BAdI `ZPRC_NOTIFICATION_CHANNEL`, and extensions of the business objects. You can use the BAdI and the extensions, but
the compatibility promise does not cover them.

## Compatibility

- ABAP-PRC follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). Since 1.0.0 the public API on
  this page is frozen: a breaking change comes only with a new major version.
- Minor releases may add to the API, e.g. optional parameters, optional interface methods (`DEFAULT IGNORE`), fields
  and messages. Fill structures by field name.
- Every breaking change is listed in the section "Breaking changes" of the [changelog](../CHANGELOG.md). Read it for
  every version between yours and the target before you upgrade.
  From 0.1: [Migration 0.1 → 0.2](migration-0.1-to-0.2.md).
- `ZIF_PRC_VERSION=>CO_VERSION` (since 1.0.0) returns the installed version as `MAJOR.MINOR.PATCH`. To compare it, split
  it at the dots and compare the parts as integers: as text, `1.10.0` is less than `1.9.0`.

## Overview

| Purpose | Object | Package |
| --- | --- | --- |
| Define a process | `ZIF_PRC_PROCESS` | `ZABAP_PRC_PROCESS_API` |
| Implement a transition | `ZIF_PRC_TRANSITION_HANDLER`, base class `ZCL_PRC_TRANSITION_HANDLR_BASE` | `ZABAP_PRC_PROCESS_API` |
| Report results and errors | `ZIF_PRC_MESSAGE_HANDLER`, exception `ZCX_PRC_UNIT_OF_WORK_FAILED` | `ZABAP_PRC_MESSAGE_HANDLER` |
| Create and process objects | `ZCL_PRC_PROCESSING_API`, RAP action `createProcessedObject` | `ZABAP_PRC_PROCESSING_API`, `ZABAP_PRC_PROCESSED_OBJECTS` |
| Build a run job | `ZCL_PRC_RUN_JOB`, `ZIF_PRC_RUN` | `ZABAP_PRC_RUN_API` |
| Start a run | RAP action `initiateRun`, `ZCL_PRC_RUN_INITIATOR` | `ZABAP_PRC_RUN_APP`, `ZABAP_PRC_RUN_API` |
| Include processed objects in a host app | [CDS views](#processed-objects-in-a-host-app), RAP action `resumeProcessing` | `ZABAP_PRC_PROCESSED_OBJECTS` |
| Test a transition | `ZCL_PRC_TRANSITION_HANDLR_TEST`, `ZCL_PRC_MSG_HANDLER_FOR_TEST` | `ZABAP_PRC_PROCESS_API`, `ZABAP_PRC_MESSAGE_HANDLER` |
| Read the installed version | `ZIF_PRC_VERSION=>CO_VERSION` | `ZABAP_PRC_PROCESSING_API` |

All objects are ABAP for Cloud Development. Types such as `ZR_PRC_ProcessedObject-ExternalProcessedObjectID` refer to
fields of the CDS view of the processed object.

## ZIF_PRC_PROCESS

One class per process implements this interface. It describes the process as a state graph from `START` to
`FINISHED` and returns one transition handler per start state.

### Types and constants

| Name | Type / value | Meaning |
| --- | --- | --- |
| `ty_state` | `ZPRC_STATE` | state of a processed object |
| `co_start` | `'START'` | first state of every processed object |
| `co_finished` | `'FINISHED'` | final state; the object is not processed any more |
| `co_max_retry` | `99999` | retry count of an object whose automatic retries are used up |
| `ty_transition` | structure `start_state`, `end_state` (both `ty_state`), `errors_allowed` (`abap_bool`, optional) | one edge of the graph; `errors_allowed`: `START` → `FINISHED` may be performed with errors added with `i_fail_step = abap_false`, see [Error handling – End with an error](error-handling.md#end-with-an-error) |
| `tt_transition` | sorted table of `ty_transition`, unique key `start_state end_state` | the graph |

### Methods

| Method | Parameters | Returns | Meaning |
| --- | --- | --- | --- |
| `get_transitions` | – | `r_transitions` `tt_transition` | all transitions from `START` to `FINISHED` |
| `get_transition_handler` | `i_start_state` `ty_state`; `i_processed_object` `ZR_PRC_ProcessedObject-ExternalProcessedObjectID` | `r_transition_handler` `REF TO ZIF_PRC_TRANSITION_HANDLER` | a **new** handler for the start state; unbound if the state has none |
| `get_url_for_processed_object` | `i_processed_object` `ZR_PRC_ProcessedObject-ExternalProcessedObjectID`; `i_processed_object_uuid` `ZR_PRC_ProcessedObject-ExternalProcessedObjectUUID` | `r_relative_url` `string` | relative URL (launchpad intent) to the business object, e.g. `#ABAP_PRC_Demo_Equipment-show?Identifier=0000000500&IsActiveEntity=true`; initial if none. How to build it: [Link to your business object](building-an-application.md#link-to-your-business-object) |
| `get_process_name` | – (`DEFAULT IGNORE`, optional) | `r_process_name` `ZPRC_PROCESS_NAME` | recommended: name of the process the class belongs to. Objects and runs with this class and another process name are rejected (`ZPRC_PROCESS_MESSAGE/032`). Without an implementation, or with an initial result, nothing is compared and each new object gets the warning `ZPRC_PROCESS_MESSAGE/033` |
| `get_process_name_text` | – (`DEFAULT IGNORE`, optional) | `r_text` `string` | text of the process for the apps, see [Texts for the apps](building-an-application.md#texts-for-the-apps) |
| `get_state_text` | `i_state` `ty_state` (`DEFAULT IGNORE`, optional) | `r_text` `string` | text of a state for the apps; not called for `START` and `FINISHED` |
| `supports_simulation` | – (`DEFAULT IGNORE`, optional) | `r_result` `abap_bool` | `abap_true` if objects of the process may run in a simulation run; without an implementation: not allowed |

The engine checks the process definition at runtime. A violation fails the step:

| Message | Text |
| --- | --- |
| `ZPRC_PROCESS_MESSAGE/021` | Process class &1 cannot be loaded: &2&3&4 |
| `ZPRC_PROCESS_MESSAGE/035` | Process class &1 is not released for ABAP Cloud: release it with C1 |
| `ZPRC_PROCESS_MESSAGE/006` | Transition from &1 to &2 is not defined in process class &3 |
| `ZPRC_PROCESS_MESSAGE/007` | Process class &1 has no transition handler for state &2 |
| `ZPRC_PROCESS_MESSAGE/008` | Process class &1 needs a proposed end state after state &2 |
| `ZPRC_PROCESS_MESSAGE/023` | Program error: success message &1 &2 has type &3 (allowed: S, I, W) |
| `ZPRC_PROCESS_MESSAGE/024` | Transition &1 -> &2 ends with findings; only &1 -> &1 is allowed |
| `ZPRC_PROCESS_MESSAGE/026` | Process class &1 does not allow simulation; nothing was processed |
| `ZPRC_PROCESS_MESSAGE/027` | Simulation needs a process with the states START and FINISHED only (&1) |
| `ZPRC_PROCESS_MESSAGE/029` | Ending with an error needs the states START and FINISHED only (&1) |

A run job checks the conditions of `026` and `027` before it creates objects, and aborts the run if one is violated.

If an object [ends with an error](error-handling.md#end-with-an-error), the engine adds the information
`ZPRC_PROCESS_MESSAGE/030` "Changes of this step were rolled back" to the messages of the step. In a simulation run the
information is `ZPRC_PROCESS_MESSAGE/028` "Running in simulation mode: nothing was saved" instead.

When a process may allow simulation: [Transactional model – Simulation runs](transactional-model.md#simulation-runs).

## ZIF_PRC_TRANSITION_HANDLER

Executes one transition of one object as a unit of work. The engine creates one instance per transition, hands it a
fresh message handler and reads the outcome only from that handler. Inherit from
[`ZCL_PRC_TRANSITION_HANDLR_BASE`](#zcl_prc_transition_handlr_base) instead of implementing the interface directly.

| Method | Parameters | Returns | Raises | Meaning |
| --- | --- | --- | --- | --- |
| `initialize` | `i_process_name` `ZPRC_PROCESS_NAME`; `i_processed_object_ext_id` `ZI_PRC_ProcessedObject-ExternalProcessedObjectID`; `i_processed_object_ext_uuid` `ZI_PRC_ProcessedObject-ExternalProcessedObjectUUID`; `i_message_handler` `REF TO ZIF_PRC_MESSAGE_HANDLER` | – | – | called by the engine right after creation |
| `perform_transition` | `i_start_state` `ZIF_PRC_PROCESS=>ty_state`; CHANGING `c_payload_json` `ZPRC_PAYLOAD_JSON` | `r_new_state` `ZIF_PRC_PROCESS=>ty_state` | `ZCX_PRC_UNIT_OF_WORK_FAILED` | runs the transition; `r_new_state` is needed only if the start state has more than one transition (fork) |
| `get_success_message` | – | `r_message` `SYMSG` | – | step header on success; type S, I or W, another type fails the step (`ZPRC_PROCESS_MESSAGE/023`); initial: the engine uses `ZPRC_PROCESS_MESSAGE/017` "Step processed successfully" |
| `get_failure_message` | – | `r_message` `SYMSG` | – | step header on failure, except for an exception the transition does not catch: its text is the header; initial if none |
| `get_message_prefix_for_log` | – | `r_message` `SYMSG` | – | prefix of every message of this transition in the application log; initial: process, object and states |

Rules the engine relies on:

- No commit or rollback in a transition: [golden rules](golden-rules.md#commit-work--commit-entities).
- `get_success_message` is called only after the transition and the save simulation passed. It may refer to results
  of the transition, e.g. a document number.
- `get_failure_message` may be called at any time, also if the failure happened in the save. It must not depend on
  results of the transition.
- `get_message_prefix_for_log` is called after the step, on a new handler that has not run the transition. It may
  depend on the processed object only.

## ZCL_PRC_TRANSITION_HANDLR_BASE

Abstract base class for transition handlers (`PUBLIC ABSTRACT CREATE PUBLIC`). It implements
`ZIF_PRC_TRANSITION_HANDLER`. Redefine `perform_transition`; everything else is optional.

| Method | Kind | Parameters | Returns | Raises | Meaning |
| --- | --- | --- | --- | --- | --- |
| `perform_transition` | protected, **abstract** | `i_start_state` `ZIF_PRC_PROCESS=>ty_state`; `i_processed_object_ext_id` `ZR_PRC_ProcessedObject-ExternalProcessedObjectID`; `i_processed_object_ext_uuid` `ZR_PRC_ProcessedObject-ExternalProcessedObjectUUID`; CHANGING `c_payload_json` `ZPRC_PAYLOAD_JSON` | `r_new_state` `ZIF_PRC_PROCESS=>ty_state` | `ZCX_PRC_UNIT_OF_WORK_FAILED` | the work of the transition |
| `get_success_message` | protected, optional | `i_processed_object_ext_id`, `i_processed_object_ext_uuid` (types as above) | `r_message` `SYMSG` | – | success header, type S, I or W, another type fails the step (`ZPRC_PROCESS_MESSAGE/023`); default initial (the engine uses `ZPRC_PROCESS_MESSAGE/017`) |
| `get_failure_message` | protected, optional | – | `r_message` `SYMSG` | – | failure header; default initial (header is the last error). The errors that caused it stay visible |
| `get_message_prefix_for_log` | protected, optional | `i_processed_object_ext_id`, `i_processed_object_ext_uuid` | `r_message` `SYMSG` | – | log prefix, e.g. "Equipment 70000678:"; default initial |
| `get_message_handler` | protected, `FINAL` | – | `r_message_handler` `REF TO ZIF_PRC_MESSAGE_HANDLER` | – | handler of the running transition; do not keep the reference |
| `get_processed_object` | protected, `FINAL` | EXPORTING `e_processed_object_ext_id`, `e_processed_object_ext_uuid` | – | – | ID and UUID of the object, for helper methods |
| `sy_message` | protected, `FINAL` | – | `r_message` `SYMSG` | – | `SY-MSGTY`, `SY-MSGID`, `SY-MSGNO`, `SY-MSGV1` … `SY-MSGV4` as `SYMSG` |

Use `sy_message( )` right after `MESSAGE … INTO …` to return a header, as in `ZCL_PRC_DEMO_ADJ_RUN_PROC` (local class
`lcl_adjust`):

```abap
METHOD get_success_message.
  MESSAGE s006(zprc_demo_adjust_run) WITH i_processed_object_ext_id INTO DATA(lv_dummy) ##NEEDED.
  r_message = sy_message( ).
ENDMETHOD.
```

A method named `sy_message` in your own subclass collides with the base class.

## ZIF_PRC_MESSAGE_HANDLER

Collects the messages of one step and decides whether the step has failed. The engine creates one fresh instance
per step; you cannot create one in productive code. The handler does not commit, roll back or write the log.

### Failure and findings

- Every message of type E, A, X or blank is an error. W, I and S are kept as they are; every error is stored as E.
- An error added with `i_fail_step = abap_true` (default) **fails the step**: the method raises
  `ZCX_PRC_UNIT_OF_WORK_FAILED` at once. A non-initial `FAILED` of EML fails the step as well, and so does an E in
  `REPORTED` without `FAILED`.
- An error added with `i_fail_step = abap_false` is a **finding**: it is recorded, nothing is raised, the transition
  goes on. What the engine does with findings: [Error handling – Findings](error-handling.md#findings) and
  [End with an error](error-handling.md#end-with-an-error).
- Merge the return tables of several BAPIs that belong together before you add them.

### Types

| Name | Definition | Meaning |
| --- | --- | --- |
| `ty_message_details` | `message_text` `string` + `INCLUDE TYPE symsg` | a collected message with its text in the logon language of the processing user |
| `tt_messages` | standard table of `ty_message_details`, `WITH EMPTY KEY` | collected messages |
| `tt_bapiret2` | standard table of `BAPIRET2`, `WITH DEFAULT KEY` | BAPI return table |

### Methods

All `add_*` methods return `r_message_handler` (`REF TO ZIF_PRC_MESSAGE_HANDLER`) for chaining and raise
`ZCX_PRC_UNIT_OF_WORK_FAILED` if the input is an error and `i_fail_step` is `abap_true`. `i_fail_step` is
`abap_bool DEFAULT abap_true` everywhere.

| Method | Parameters | Meaning |
| --- | --- | --- |
| `add_message_from_sy` | `i_fail_step` | adds the message in `SY`; call it directly after `MESSAGE … INTO DATA(dummy)`. Use it also to fail a step on your own decision (`MESSAGE e…`). |
| `add_EML_modify_result` | `i_failed` `any` OPTIONAL; `i_reported` `any` OPTIONAL; `i_fail_step` | adds the response of an EML statement – BO-specific structures or `ABP_BEHV_RESPONSE_TAB`; messages of all entities including `%OTHER` |
| `add_bapi_result` | `i_bapiret` `tt_bapiret2`; `i_fail_step` | adds a BAPI return table; a line without type is an error; all lines are added before the step fails |
| `add_exception` | `i_exception` `REF TO cx_root`; `i_fail_step` | adds an exception with its `PREVIOUS` chain, innermost cause first; T100 keys are kept, other texts are stored as `SY/499`; severity from `IF_T100_DYN_MSG` or `IF_ABAP_BEHV_MESSAGE`, else E |
| `add_message_from_text` | `i_message_text` `string`; `i_message_severity` `SYMSGTY`; `i_fail_step` | adds a plain text without message class, stored as `SY/499` – not translatable, about 200 characters survive. Prefer a message class. |
| `has_failed` | – | returns `r_has_failed` `abap_bool`: the step has failed (an error added with `i_fail_step = abap_true`). Findings do not count. Inside a transition it is `abap_true` only after you caught `ZCX_PRC_UNIT_OF_WORK_FAILED`; let that exception pass on. |
| `has_errors` | – | returns `r_has_errors` `abap_bool`: an error has been collected – a failure or a finding. Inside a transition: there are findings. |
| `get_messages` | – | returns `r_messages` `tt_messages` in order of arrival |

The step header is not part of the handler. The engine chooses it; in tests read it from
[`ZCL_PRC_TRANSITION_HANDLR_TEST`](#zcl_prc_transition_handlr_test).

### ZCX_PRC_UNIT_OF_WORK_FAILED

Signal that the step has failed (`INHERITING FROM cx_static_check`, `FINAL`, `CREATE PRIVATE`). It carries no
data; the messages are in the handler. Only the message handler raises it. Transitions and tests may catch it and
let it pass on.

## ZCL_PRC_PROCESSING_API

Creates processed objects and triggers their processing. Get the instance with
`ZCL_PRC_PROCESSING_API=>get_instance( )`; `NEW` is not possible.

The class checks no authorization: check your own authorization before the call. One exception: processing as
application job runs the retry job, and the retry job processes only processes for which its user has `ZPRC_PROC` 16.

### Create objects

All create methods take `i_objects` of type `tt_create_processed_objects` (standard table of
`ZA_PRC_CreateProcessedObject`). Every object is created in state `START`.

| Field of `ZA_PRC_CreateProcessedObject` | Type | Meaning |
| --- | --- | --- |
| `processName` | `ZPRC_PROCESS_NAME` | name of the process; required |
| `factoryClassName` | `ZPRC_PROCESS_IMPL_CLASS` | process class (implements `ZIF_PRC_PROCESS`); required. If it implements `get_process_name`, the result must be `processName` |
| `processedObject` | `CHAR 50` | external ID, e.g. the document number |
| `processedObjectUUID` | `SYSUUID_X16` | external UUID, e.g. the key of a RAP BO |
| `payloadJson` | `ZPRC_PAYLOAD_JSON` | payload passed to every transition |
| `mailAddress` | `ZPRC_MAIL_ADDRESS` | recipient of the error notification; without it the object is not reported |
| `doNotProcessBefore` | `TZNTSTMPL` | earliest processing time (UTC); initial = at once |
| `queueID` | `CHAR 50` | queue; objects of one queue run in order |
| `queuePosition` | `INT8` | position in the queue; different and ascending, objects with the same position do not wait for each other |
| `runUUID` | `SYSUUID_X16` | run the object belongs to; set by the run job |

| Method | Raises | Commits | Meaning |
| --- | --- | --- | --- |
| `create` | – | no | creates the objects; the commit of your LUW saves them; the retry job processes them |
| `create_and_process` | – | **yes** | creates, commits and processes them in this session. Never call it in a transition or another foreign LUW (e.g. a RAP save). |
| `create_and_schedule_bgpf` | `CX_BGMC` | no | creates and schedules processing via bgPF; the commit of your LUW saves the objects and starts bgPF |
| `create_and_schedule_job` | `CX_APJ_RT` | no | creates and schedules processing as application job; the commit of your LUW saves the objects and releases the job |
| `create_processed_objects` | – | optional | **deprecated** – use the methods above; not removed before 2.0.0. Parameters `i_create_processed_objects`, `i_perform_commit` `abap_bool DEFAULT abap_false`, `i_trigger_processing` `ty_execution_mode DEFAULT ''`: `execution_mode-no_execution` (default), `-direct_execution` (only with `i_perform_commit = abap_true`, otherwise the new objects are not processed), `-bgpf_execution`, `-appl_job_execution`. Scheduling errors are ignored; the objects wait for the retry job. |

If `CX_BGMC` or `CX_APJ_RT` is raised, the objects are written but not committed. Decide whether your LUW is
committed (the retry job processes the objects later) or rolled back. In a transition report the exception with
`add_exception` – the step fails and nothing is created.

If the process class belongs to another process (its method `get_process_name` returns another name), all create methods
raise the unchecked exception `ZCX_PRC_PROCESS_DEFINITION` (`ZPRC_PROCESS_MESSAGE/032`) and create none of the objects.
If you do not catch the exception, it ends in a short dump. To avoid the error, pass the constants of the process class
(`co_process_name`, `co_class_name` in the demos).

The API does not check whether the process class can be loaded. An object of a broken process class is created;
its first step fails with the reason, and the retry job processes it once the class is corrected.

### Process existing objects

| Method | Parameters | Raises | Meaning |
| --- | --- | --- | --- |
| `process_synchronously` | `i_parameters` OPTIONAL | – | processes the due objects of the selection in this session. **It can commit your open changes:** call it only without open changes, never in a transition or a RAP save |
| `process_asynchronously_bgpf` | `i_parameters` OPTIONAL | `CX_BGMC` | schedules processing via bgPF; no commit |
| `process_asynchronously_job` | `i_parameters` OPTIONAL | `CX_APJ_RT` | schedules processing as application job (template `ZAJT_PRC_RETRY_JOB`); no commit |

`i_parameters` has the type of the parameter table of application jobs (`IF_APJ_RT_EXEC_OBJECT=>TT_TEMPL_VAL`).
Without it, all due objects of all processes are processed. Use the selection names of the retry job,
`ZCL_PRC_RETRY_JOB=>co_parameter` – the only part of this class that is public API:

| Constant | Selection name | Meaning |
| --- | --- | --- |
| `co_parameter-uuid` | `S_UUID` | UUIDs of processed objects |
| `co_parameter-process_name` | `S_PROC` | process names |
| `co_parameter-ignore_restart` | `P_IGNR` | process failed objects regardless of their retry time |

Fill `selname`, `sign`, `option` and `low`; for `P_IGNR` set `low = abap_true`:

```abap
zcl_prc_processing_api=>get_instance( )->process_asynchronously_bgpf(
  VALUE #( ( selname = zcl_prc_retry_job=>co_parameter-uuid sign = 'I' option = 'EQ' low = uuid ) ) ).
```

### RAP action createProcessedObject

Static factory action of the business object `ZR_PRC_ProcessedObjectTP`, parameter `ZA_PRC_CreateProcessedObject`
(fields as above). It creates one object in state `START`; processing follows by the retry job, which checks
`ZPRC_PROC` 16 of its user. `mapped-processedobject` returns the new object under the `%cid` of the caller.

The precheck rejects the call with `failed-processedobject` and the message in `reported-processedobject`:

- without authorization `ZPRC_PROC` activity 01 for the process: `ZPRC_PROCESS_MESSAGE/004` "No authorization to
  create processed objects for process '&1'". Not checked for callers with `PRIVILEGED`;
- with a `runUUID`, if the run does not exist or without authorization `ZPRC_RUN` activity 01 for its run name:
  `ZPRC_PROCESS_MESSAGE/031` "Run &1 does not exist or no authorization to add objects to it". Not checked for
  callers with `PRIVILEGED`;
- if the process class cannot be loaded: `ZPRC_PROCESS_MESSAGE/021` "Process class &1 cannot be loaded: &2&3&4", or
  `035` "Process class &1 is not released for ABAP Cloud: release it with C1". Also checked for callers with
  `PRIVILEGED`;
- if the process class belongs to another process: `ZPRC_PROCESS_MESSAGE/032` "Process class &1 belongs to process
  '&2', not to process '&3'". Also checked for callers with `PRIVILEGED`. Not checked if the class does not implement
  `get_process_name`.

However you create objects, a process class without `get_process_name` is not rejected. Each new object gets the warning
`ZPRC_PROCESS_MESSAGE/033` "Process class &1 returns no process name: implement GET_PROCESS_NAME". The app *Processed
Object* shows the warning under *Additional Messages*. It belongs to no step and does not count as an error: status,
retry, error mails and the counts of a run do not change.

## Processed objects in a host app

These CDS views are public API, so that a host app, the app of your business object, can include processed objects: show
them and resume them. How to: [Apps](apps.md#include-processed-objects-in-a-host-app).

| Object | Use |
| --- | --- |
| `ZR_PRC_ProcessedObjectTP` | business object: association target, EML for `createProcessedObject` and `resumeProcessing` |
| `ZC_PRC_ProcessedObject`, `ZC_PRC_ProcessedStep`, `ZC_PRC_ProcessedMessage` | projections for the service of your host app, with the texts of process and states (`ProcessNameText`, `StateText`, `StartStateText`, `EndStateText`) as virtual elements |
| `ZR_PRC_ProcessedObject` | read view; the parameters of the process interfaces are typed with its fields |
| `ZC_PRC_Run` | projection of the runs, public API for reading only; shows runs with `ZPRC_RUN` 03 |

The instance action `resumeProcessing` has no parameter. It resets the retry data and schedules the processing via bgPF
with the commit of the caller's LUW. It needs `ZPRC_PROC` 16 (not checked with `PRIVILEGED`) and is disabled for
`FINISHED` objects and while `DoNotProcessBefore` is in the future. If bgPF cannot be scheduled, the save fails.
The fields that ABAP-PRC sets cannot be changed without `PRIVILEGED` (`ZPRC_PROCESS_MESSAGE/034`).

## Run API

A run processes many objects of one process as a whole: one run, one log, one notification at the end. Your run job
class inherits from `ZCL_PRC_RUN_JOB`. Scheduling and monitoring: [Jobs](jobs.md#run-jobs).

### ZIF_PRC_RUN

| Name | Value | Meaning |
| --- | --- | --- |
| `ty_run_parameter` | `C LENGTH 8` | name of a job parameter |
| `ty_job_template_name` | `C LENGTH 30` | name of a job template |
| `co_execution_status-planned` | `'PL'` | run created, job not started yet |
| `co_execution_status-started` | `'ST'` | run job running |
| `co_execution_status-finished` | `'FI'` | run job ended; objects may have errors or still be open (*Process From* in the future, locked, waiting in a queue) |
| `co_execution_status-aborted` | `'AB'` | run job stopped; reason at the run and in the application log |
| `co_message_severity-…` | `neutral` 0, `error` 1, `warning` 2, `success` 3, `info` 5 | severity codes of runs |
| `co_parameter-p_uuid` | `'P_UUID'` | job parameter with the run UUID; declare it in your run job, `initiateRun` fills it |

### ZCL_PRC_RUN_JOB

Abstract class (`PUBLIC ABSTRACT CREATE PUBLIC`). It implements `IF_APJ_RT_EXEC_OBJECT` and `IF_APJ_DT_EXEC_OBJECT`
(all methods of `IF_APJ_DT_EXEC_OBJECT` abstract – define your job parameters in `get_parameters`). The entry point
is `IF_APJ_RT_EXEC_OBJECT~EXECUTE`. The class creates the run and its objects, processes them, closes the run and
notifies its creator.

The job is a LUW of its own and commits several times: do not call it from your own LUW. Before `select` it aborts the
run if the process class cannot be used (`ZPRC_PROCESS_MESSAGE/021`, `035`), belongs to another process (`032`) or does
not allow the simulation (`026`, `027`).

Public types:

| Type | Definition |
| --- | --- |
| `ty_string_range` | `RANGE OF string` |
| `tt_select_options` | sorted table of `name` (`ZIF_PRC_RUN=>ty_run_parameter`), `ranges` (`ty_string_range`), unique key `name` |
| `tt_parameter_values` | sorted table of `name`, `value` (`string`), unique key `name` |
| `ty_process` | `name` `ZPRC_PROCESS_NAME`, `factory_class` `ZPRC_PROCESS_IMPL_CLASS` |
| `tt_objects` | table of `ty_object`: `id`, `uuid`, `payload_json`, `queue_id`, `queue_position`, `do_not_process_before` (types of `ZA_PRC_CreateProcessedObject`) |

Public method for the apps:

| Method | Kind | Returns | Meaning |
| --- | --- | --- | --- |
| `get_application_name_text` | optional | `r_text` `string` | text of the run name for the apps, see [Texts for the apps](building-an-application.md#texts-for-the-apps); default: no text. A Standard ABAP class needs the release contract C1 for the text |

Protected methods:

| Method | Kind | Parameters | Returns | Raises | Meaning |
| --- | --- | --- | --- | --- | --- |
| `select` | **abstract** | `i_select_options` `tt_select_options`; `i_parameter_values` `tt_parameter_values` | `r_objects` `tt_objects` | `CX_APJ_RT_CONTENT` | the objects of the run |
| `get_process` | **abstract** | – | `r_process` `ty_process` | – | the one process of all objects of the job |
| `get_application_name` | **abstract** | – | `r_application_name` `ZPRC_RUN_APP_NAME` | – | run name: *Run Name* in the Run app, checked against `ZPRC_RUN` (field `ZPRCRUNAPP`) |
| `get_range` | static | `i_select_options` `tt_select_options`; `i_name` `ZIF_PRC_RUN=>ty_run_parameter`; EXPORTING `e_range` `ANY TABLE` | – | – | fills a typed range from a select option; empty (= all) if not supplied; no conversion exit |
| `notify_on_completion` | optional | – | `r_notify` `abap_bool` | – | notify the creator when the run ends (finished or aborted); default `abap_true` |
| `is_simulation` | optional | `i_select_options`; `i_parameter_values` | `r_simulation` `abap_boolean` | – | the run is a simulation; default `abap_false` |
| `abort_run` | `FINAL` | `i_message` `SYMSG` | – | `CX_APJ_RT_CONTENT` (always) | stops the run: discards open changes, writes the reason to the application log and the run (status aborted), notifies the creator |

Values arrive in `select` without conversion exit. Type each job parameter in `get_parameters` like the field it selects
(`ZCL_PRC_DEMO_ADJUST_RUN_JOB`: `C` length 10 for the contract ID), and convert in `select` where users enter external
formats (e.g. ALPHA).

Declare the parameter `P_UUID` (`ZIF_PRC_RUN=>co_parameter-p_uuid`, type `C` length 32) in `get_parameters` and in
the job template, and leave it empty. `initiateRun` fills it with the UUID of the run it created; the run job then
continues this run. Scheduled directly, the job creates a run of its own. Never fill `P_UUID` yourself: a run with
another run name is not continued, the job stops with `ZPRC_RUN/015` "Run &1 does not have the run name &2"
and leaves that run as it is.

The job user needs `ZPRC_RUN` activity 01 for the run name. Otherwise the run job stops with `ZPRC_RUN/014`
"No authorization to start runs with the run name &1" before anything is selected.

### RAP action initiateRun

Static factory action of the run business object `ZR_PRC_RunTP` and its only operation that is public API. The action
creates a run in status "planned" and schedules its job with the commit of the caller's LUW.

| Field of `ZA_PRC_InitiateRunParameter` | Type | Meaning |
| --- | --- | --- |
| `selectOptionString` | `string(100000)` | select options and parameters of the job as JSON, format: see [ZCL_PRC_RUN_INITIATOR](#zcl_prc_run_initiator) |
| `jobName` | `CHAR 120` | job text, shown in the Runs app |
| `jobTemplateName` | `CHAR 30` | job template of the run job |
| `applicationName` | `ZPRC_RUN_APP_NAME` | run name; the same name as `get_application_name` of the run job returns, otherwise the job stops with `ZPRC_RUN/015` and the run stays "planned" |

- `mapped-run` returns the new run under the `%cid` of the caller. The caller is the creator of the run
  (`CreatedBy`) and gets the run mail.
- The action adds `P_UUID` with the new run to the job parameters; do not pass it yourself. The job template must
  declare it (see [ZCL_PRC_RUN_JOB](#zcl_prc_run_job)).
- Rejections, each with `failed-run` and the message in `reported-run`; no run is created:

  | Message | Text |
  | --- | --- |
  | `ZPRC_PROCESS_MESSAGE/003` | No authorization to create runs with the run name '&1' (`ZPRC_RUN` 01; not checked for callers with `PRIVILEGED`) |
  | `ZPRC_RUN/010` | Job template &1 does not exist or you are not authorized to schedule it |
  | `ZPRC_RUN/001` | Parameter &1 is not defined in job &2 (not checked on SAP S/4HANA 2023: there the save fails with `ZPRC_RUN/009`) |
  | `ZPRC_RUN/011` | The run could not be created (run name &1) |
  | `ZPRC_RUN/017` | Operator &1 of select option &2 is not supported |

- If the job cannot be scheduled in the save, the save fails for the run (`failed-run`, `ZPRC_RUN/009` "Job template
  &1 could not be scheduled: &2&3&4" in `reported-run`) and the whole LUW is discarded – no run without its job.

### ZCL_PRC_RUN_INITIATOR

Calls `initiateRun` for your code, e.g. from an action of your own RAP BO. Get the instance with
`ZCL_PRC_RUN_INITIATOR=>get_instance( )`. No commit: the commit of your LUW saves the run and schedules the job.

**`schedule_run` does not check `ZPRC_RUN` 01.** Check the authorization in your app first: if the job user lacks it,
the run is created, `e_messages` is empty, and the run job aborts the run with `ZPRC_RUN/014`. A job that cannot be
scheduled fails your save (`ZPRC_RUN/009`).

| Method | Parameters | Returns | Meaning |
| --- | --- | --- | --- |
| `schedule_run` | `i_selection_json` `string`; `i_parameters` `tt_parameters` (`name` `ZIF_PRC_RUN=>ty_run_parameter`, `value` `string`); `i_application_name` `ZPRC_RUN_APP_NAME`; `i_job_name` `string`; `i_job_template_name` `ZIF_PRC_RUN=>ty_job_template_name`; EXPORTING `e_messages` `tt_messages` (table of `REF TO IF_ABAP_BEHV_MESSAGE`) | `r_run_uuid` `sysuuid_x16` | creates the run and schedules its job; initial UUID if rejected, the reasons are in `e_messages` – pass them on as `REPORTED` |

`i_selection_json` holds the select options of the job as `/ui2/cl_json` serializes
`CL_APJ_RT_API=>TT_JOB_PARAMETER_VALUE` – one entry per parameter name with its value table. A Fiori elements app passes
the filter values of its action in this format; `i_parameters` adds single values (sign `I`, option `EQ`), e.g. a
checkbox. Besides the select options of ABAP (`EQ`, `BT`, `CP`, …) the operators of UI5 filters are accepted:
`Contains`, `StartsWith`, `EndsWith` and their `Not…` forms become a pattern, e.g. `EndsWith` `Miller` becomes `CP`
`*Miller`. Example for the rate adjustment run of the demos – contracts 3000000001 to 3000000010, as a simulation:

```json
[ { "NAME": "S_CTR",
    "T_VALUE": [ { "SIGN": "I", "OPTION": "BT", "LOW": "3000000001", "HIGH": "3000000010" } ] } ]
```

with `i_parameters = VALUE #( ( name = 'P_SIM' value = 'X' ) )`.

## Test helpers

Both helpers are `FOR TESTING`: use them in test classes only.

### ZCL_PRC_TRANSITION_HANDLR_TEST

Abstract test base (`FOR TESTING RISK LEVEL HARMLESS DURATION SHORT`). A local test class inherits from it and runs
transitions like the engine – process instantiation, transition, end state rule, save simulation, step header –
without persistence, lock, commit, retry, session isolation and log. All members are protected. An error in the process
definition (`006` to `008`, `021`, `029`, `035`) fails the test instead of raising the exception.
For an end with an error the helper
does not add message `030`.

| Member | Kind | Parameters / type | Meaning |
| --- | --- | --- | --- |
| `initialize` | method | `i_process_class` `ZPRC_PROCESS_IMPL_CLASS`; `i_process_name` `ZPRC_PROCESS_NAME`; `i_processed_object_ext_id` OPTIONAL; `i_processed_object_ext_uuid` OPTIONAL; `i_payload_json` `ZPRC_PAYLOAD_JSON` OPTIONAL; `i_simulate_save` `abap_bool DEFAULT abap_true` | sets process and object for all following calls; usually in `setup` |
| `perform_transition` | method | `i_start_state` `ZIF_PRC_PROCESS=>ty_state`; returns `r_new_state`; raises `ZCX_PRC_UNIT_OF_WORK_FAILED` | one step like the engine; on failure `header` and `message_handler` are set before the exception |
| `get_message_prefix_for_log` | method | `i_start_state`; returns `r_message` `SYMSG` | log prefix as the engine reads it |
| `assert_header` | method | `i_msgid` `SYMSGID`; `i_msgty` `SYMSGTY`; `i_msgno` `SYMSGNO` | asserts the step header of the last call |
| `assert_message_exists` | method | `i_msgid`; `i_msgty`; `i_msgno` | asserts that the last call collected the message |
| `header` | attribute | `ZIF_PRC_MESSAGE_HANDLER=>ty_message_details` | step header of the last call |
| `message_handler` | attribute | `REF TO ZIF_PRC_MESSAGE_HANDLER` | messages of the last call |
| `transition` | attribute | `REF TO ZIF_PRC_TRANSITION_HANDLER` | handler of the last call |
| `payload_json` | attribute | `ZPRC_PAYLOAD_JSON` | payload; changed only by steps that do not fail, kept between calls |

Put `RISK LEVEL HARMLESS DURATION SHORT` on every test class of the hierarchy, also on abstract local intermediate
classes – otherwise ABAP Unit runs no tests and reports no error.

### ZCL_PRC_MSG_HANDLER_FOR_TEST

| Method | Returns | Meaning |
| --- | --- | --- |
| `create` (static) | `r_message_handler` `REF TO ZIF_PRC_MESSAGE_HANDLER` | a fresh, empty message handler – e.g. to call a transition handler directly |
