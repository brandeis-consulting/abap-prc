# API reference

For developers who build processes on ABAP-PRC 0.2.0 or start them from their own code. This page lists every
public interface, class and RAP action with its signature. How to use them step by step:
[Building an application](building-an-application.md). Rules for the code of a transition:
[Golden rules](golden-rules.md).

Only the objects on this page are public API. Everything else in the repositories is internal and may change
without notice.

## Compatibility

- ABAP-PRC follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). While the major version is 0, a minor
  release may contain breaking changes.
- Every breaking change is listed in the section "Breaking changes" of the [changelog](../CHANGELOG.md). Read it for
  every version between yours and the target before you upgrade.
  From 0.1: [Migration 0.1 → 0.2](migration-0.1-to-0.2.md).
- With 1.0.0 the public API on this page is frozen: breaking changes then only come with a new major version.

## Overview

| Purpose | Object | Package |
| --- | --- | --- |
| Define a process | `ZIF_PRC_PROCESS` | `ZABAP_PRC_PROCESS_API` |
| Implement a transition | `ZIF_PRC_TRANSITION_HANDLER`, base class `ZCL_PRC_TRANSITION_HANDLR_BASE` | `ZABAP_PRC_PROCESS_API` |
| Report results and errors | `ZIF_PRC_MESSAGE_HANDLER`, exception `ZCX_PRC_UNIT_OF_WORK_FAILED` | `ZABAP_PRC_MESSAGE_HANDLER` |
| Create and process objects | `ZCL_PRC_PROCESSING_API`, RAP action `createProcessedObject` | `ZABAP_PRC_PROCESSING_API`, `ZABAP_PRC_PROCESSED_OBJECTS` |
| Build a run job | `ZCL_PRC_RUN_JOB`, `ZIF_PRC_RUN` | `ZABAP_PRC_RUN_API` |
| Start a run | RAP action `initiateRun`, `ZCL_PRC_RUN_INITIATOR` | `ZABAP_PRC_RUN_APP`, `ZABAP_PRC_RUN_API` |
| Test a transition | `ZCL_PRC_TRANSITION_HANDLR_TEST`, `ZCL_PRC_MSG_HANDLER_FOR_TEST` | `ZABAP_PRC_PROCESS_API`, `ZABAP_PRC_MESSAGE_HANDLER` |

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
| `ty_transition` | structure `start_state`, `end_state` (both `ty_state`) | one edge of the graph |
| `tt_transition` | sorted table of `ty_transition`, unique key `start_state end_state` | the graph |

### Methods

| Method | Parameters | Returns | Meaning |
| --- | --- | --- | --- |
| `get_transitions` | – | `r_transitions` `tt_transition` | all transitions from `START` to `FINISHED` |
| `get_transition_handler` | `i_start_state` `ty_state`; `i_processed_object` `ZR_PRC_ProcessedObject-ExternalProcessedObjectID` | `r_transition_handler` `REF TO ZIF_PRC_TRANSITION_HANDLER` | a **new** handler for the start state; unbound if the state has none |
| `get_url_for_processed_object` | `i_processed_object` `ZR_PRC_ProcessedObject-ExternalProcessedObjectID`; `i_processed_object_uuid` `ZR_PRC_ProcessedObject-ExternalProcessedObjectUUID` | `r_relative_url` `string` | relative URL (launchpad intent) to the business object, e.g. `#Equipment-display?Equipment=4711`; initial if none |
| `supports_simulation` | – (`DEFAULT IGNORE`, optional) | `r_result` `abap_bool` | `abap_true` if objects of the process may run in a simulation run; without an implementation: not allowed |

The engine checks the process definition at runtime. A violation fails the step:

| Message | Text |
| --- | --- |
| `ZPRC_PROCESS_MESSAGE/005` | Process class &1 cannot be instantiated |
| `ZPRC_PROCESS_MESSAGE/006` | Transition from &1 to &2 is not defined in process class &3 |
| `ZPRC_PROCESS_MESSAGE/007` | Process class &1 has no transition handler for state &2 |
| `ZPRC_PROCESS_MESSAGE/008` | Process class &1 needs a proposed end state after state &2 |
| `ZPRC_PROCESS_MESSAGE/026` | Process class &1 does not allow simulation; nothing was processed |
| `ZPRC_PROCESS_MESSAGE/027` | Simulation needs a process with the states START and FINISHED only (&1) |

When a process may allow simulation: [Transactional model – Simulation runs](transactional-model.md#simulation-runs).

## ZIF_PRC_TRANSITION_HANDLER

Executes one transition of one object as a unit of work. The engine creates one instance per transition, hands it a
fresh message handler and reads the outcome only from that handler. Inherit from
[`ZCL_PRC_TRANSITION_HANDLR_BASE`](#zcl_prc_transition_handlr_base) instead of implementing the interface directly.

| Method | Parameters | Returns | Raises | Meaning |
| --- | --- | --- | --- | --- |
| `initialize` | `i_process_name` `ZPRC_PROCESS_NAME`; `i_processed_object_ext_id` `ZI_PRC_ProcessedObject-ExternalProcessedObjectID`; `i_processed_object_ext_uuid` `ZI_PRC_ProcessedObject-ExternalProcessedObjectUUID`; `i_message_handler` `REF TO ZIF_PRC_MESSAGE_HANDLER` | – | – | called by the engine right after creation |
| `perform_transition` | `i_start_state` `ZIF_PRC_PROCESS=>ty_state`; CHANGING `c_payload_json` `ZPRC_PAYLOAD_JSON` | `r_new_state` `ZIF_PRC_PROCESS=>ty_state` | `ZCX_PRC_UNIT_OF_WORK_FAILED` | runs the transition; `r_new_state` is needed only if the start state has more than one transition (fork) |
| `get_success_message` | – | `r_message` `SYMSG` | – | step header on success; type S, I or W; initial: `ZPRC_PROCESS_MESSAGE/017` |
| `get_failure_message` | – | `r_message` `SYMSG` | – | step header on failure; initial if none |
| `get_message_prefix_for_log` | – | `r_message` `SYMSG` | – | prefix of every message of this transition in the application log; initial: process, object and states |

Rules the engine relies on:

- No commit or rollback in a transition: [golden rules](golden-rules.md#commit-work--commit-entities).
- `get_success_message` is called only after the transition and the save simulation passed. It may refer to results
  of the transition, e.g. a document number.
- `get_failure_message` may be called at any time, also if the failure happened in the save. It must not depend on
  results of the transition.
- `get_message_prefix_for_log` is called in a session of its own, without the transition having run. It may depend
  on the processed object only.

## ZCL_PRC_TRANSITION_HANDLR_BASE

Abstract base class for transition handlers (`PUBLIC ABSTRACT CREATE PUBLIC`). It implements
`ZIF_PRC_TRANSITION_HANDLER`. Redefine `perform_transition`; everything else is optional.

| Method | Kind | Parameters | Returns | Raises | Meaning |
| --- | --- | --- | --- | --- | --- |
| `perform_transition` | protected, **abstract** | `i_start_state` `ZIF_PRC_PROCESS=>ty_state`; `i_processed_object_ext_id` `ZR_PRC_ProcessedObject-ExternalProcessedObjectID`; `i_processed_object_ext_uuid` `ZR_PRC_ProcessedObject-ExternalProcessedObjectUUID`; CHANGING `c_payload_json` `ZPRC_PAYLOAD_JSON` | `r_new_state` `ZIF_PRC_PROCESS=>ty_state` | `ZCX_PRC_UNIT_OF_WORK_FAILED` | the work of the transition |
| `get_success_message` | protected, optional | `i_processed_object_ext_id`, `i_processed_object_ext_uuid` (types as above) | `r_message` `SYMSG` | – | success header, type S, I or W; default initial (engine uses 017) |
| `get_failure_message` | protected, optional | – | `r_message` `SYMSG` | – | failure header; default initial (header is the last error) |
| `get_message_prefix_for_log` | protected, optional | `i_processed_object_ext_id`, `i_processed_object_ext_uuid` | `r_message` `SYMSG` | – | log prefix, e.g. "Equipment 70000678:"; default initial |
| `get_message_handler` | protected, `FINAL` | – | `r_message_handler` `REF TO ZIF_PRC_MESSAGE_HANDLER` | – | handler of the running transition; do not keep the reference |
| `get_processed_object` | protected, `FINAL` | EXPORTING `e_processed_object_ext_id`, `e_processed_object_ext_uuid` | – | – | ID and UUID of the object, for helper methods |
| `sy_message` | protected, `FINAL` | – | `r_message` `SYMSG` | – | `SY-MSGTY`, `SY-MSGID`, `SY-MSGNO`, `SY-MSGV1` … `SY-MSGV4` as `SYMSG` |

Use `sy_message( )` right after `MESSAGE … INTO DATA(dummy)` to return a header:

```abap
METHOD get_success_message.
  MESSAGE s006(zmy_messages) WITH i_processed_object_ext_id INTO DATA(dummy).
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
  goes on. What the engine does with findings: [Error handling – Findings](error-handling.md#findings).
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
| `has_failed` | – | returns `r_has_failed` `abap_bool`: the step has failed (an error added with `i_fail_step = abap_true`). Findings do not count. Inside a transition never `abap_true` – the failure has left it as exception. |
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
`ZCL_PRC_PROCESSING_API=>get_instance( )`.

### Create objects

All create methods take `i_objects` of type `tt_create_processed_objects` (standard table of
`ZA_PRC_CreateProcessedObject`). Every object is created in state `START`.

| Field of `ZA_PRC_CreateProcessedObject` | Type | Meaning |
| --- | --- | --- |
| `processName` | `ZPRC_PROCESS_NAME` | name of the process; required |
| `factoryClassName` | `ZPRC_PROCESS_IMPL_CLASS` | process class (implements `ZIF_PRC_PROCESS`); required |
| `processedObject` | `CHAR 50` | external ID, e.g. the document number |
| `processedObjectUUID` | `SYSUUID_X16` | external UUID, e.g. the key of a RAP BO |
| `payloadJson` | `ZPRC_PAYLOAD_JSON` | payload passed to every transition |
| `mailAddress` | `ZPRC_MAIL_ADDRESS` | recipient of the error notification; without it the object is not reported |
| `doNotProcessBefore` | `TZNTSTMPL` | earliest processing time; initial = at once |
| `queueID` | `CHAR 50` | queue; objects of one queue run in order |
| `queuePosition` | `INT8` | position in the queue |
| `runUUID` | `SYSUUID_X16` | run the object belongs to; set by the run job |

| Method | Raises | Commits | Meaning |
| --- | --- | --- | --- |
| `create` | – | no | creates the objects; the commit of your LUW saves them; the retry job processes them |
| `create_and_process` | – | **yes** | creates, commits and processes them in this session. Never call it in a transition or another foreign LUW (e.g. a RAP save). |
| `create_and_schedule_bgpf` | `CX_BGMC` | no | creates and schedules processing via bgPF; the commit of your LUW saves the objects and starts bgPF |
| `create_and_schedule_job` | `CX_APJ_RT` | no | creates and schedules processing as application job; the commit of your LUW saves the objects and releases the job |
| `create_processed_objects` | – | optional | **deprecated** – will be removed in a later version. Parameters `i_create_processed_objects`, `i_perform_commit` `abap_bool DEFAULT abap_false`, `i_trigger_processing` `ty_execution_mode DEFAULT ''`. Scheduling errors are ignored; the objects wait for the retry job. |

If `CX_BGMC` or `CX_APJ_RT` is raised, the objects are written but not committed. Decide whether your LUW is
committed (the retry job processes the objects later) or rolled back. In a transition report the exception with
`add_exception` – the step fails and nothing is created.

The API does not check whether the process class can be loaded. An object of a broken process class is created;
its first step fails with the reason, and the retry job processes it once the class is corrected.

### Process existing objects

| Method | Parameters | Raises | Meaning |
| --- | --- | --- | --- |
| `process_synchronously` | `i_parameters` OPTIONAL | – | processes the due objects of the selection in this session |
| `process_asynchronously_bgpf` | `i_parameters` OPTIONAL | `CX_BGMC` | schedules processing via bgPF; no commit |
| `process_asynchronously_job` | `i_parameters` OPTIONAL | `CX_APJ_RT` | schedules processing as application job (template `ZAJT_PRC_RETRY_JOB`); no commit |

`i_parameters` has the type of the parameter table of application jobs (`IF_APJ_RT_EXEC_OBJECT=>TT_TEMPL_VAL`).
Use the selection names of the retry job, `ZCL_PRC_RETRY_JOB=>co_parameter`:

| Constant | Selection name | Meaning |
| --- | --- | --- |
| `co_parameter-uuid` | `S_UUID` | UUIDs of processed objects |
| `co_parameter-process_name` | `S_PROC` | process names |
| `co_parameter-ignore_restart` | `P_IGNR` | process failed objects regardless of their retry time |

### RAP action createProcessedObject

Static factory action of the business object `ZR_PRC_ProcessedObjectTP`, parameter `ZA_PRC_CreateProcessedObject`
(fields as above). It creates one object in state `START`; processing follows by the retry job, which checks
`ZPRC_PROC` 16 of its user. The precheck rejects
the call:

- without authorization `ZPRC_PROC` activity 01 for the process: `ZPRC_PROCESS_MESSAGE/004` "No authorization to
  create processed objects for process '&1'";
- if the process class cannot be loaded: `ZPRC_PROCESS_MESSAGE/021` "Process class &1 cannot be loaded: &2&3&4".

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
| `co_execution_status-finished` | `'FI'` | all objects processed, each successfully or not |
| `co_execution_status-aborted` | `'AB'` | run job stopped; reason at the run and in the application log |
| `co_message_severity-…` | `neutral` 0, `error` 1, `warning` 2, `success` 3, `info` 5 | severity codes of runs |
| `co_parameter-p_uuid` | `'P_UUID'` | job parameter with the run UUID; declare it in your run job, `initiateRun` fills it |

### ZCL_PRC_RUN_JOB

Abstract class (`PUBLIC ABSTRACT CREATE PUBLIC`). It implements `IF_APJ_RT_EXEC_OBJECT` and `IF_APJ_DT_EXEC_OBJECT`
(all methods of `IF_APJ_DT_EXEC_OBJECT` abstract – define your job parameters in `get_parameters`). The entry point
is `IF_APJ_RT_EXEC_OBJECT~EXECUTE`. The class creates the run and its objects, processes them, closes the run and
notifies its creator.

Public types:

| Type | Definition |
| --- | --- |
| `ty_string_range` | `RANGE OF string` |
| `tt_select_options` | sorted table of `name` (`ZIF_PRC_RUN=>ty_run_parameter`), `ranges` (`ty_string_range`), unique key `name` |
| `tt_parameter_values` | sorted table of `name`, `value` (`string`), unique key `name` |
| `ty_process` | `name` `ZPRC_PROCESS_NAME`, `factory_class` `ZPRC_PROCESS_IMPL_CLASS` |
| `tt_objects` | table of `ty_object`: `id`, `uuid`, `payload_json`, `queue_id`, `queue_position`, `do_not_process_before` (types of `ZA_PRC_CreateProcessedObject`) |

Protected methods:

| Method | Kind | Parameters | Returns | Raises | Meaning |
| --- | --- | --- | --- | --- | --- |
| `select` | **abstract** | `i_select_options` `tt_select_options`; `i_parameter_values` `tt_parameter_values` | `r_objects` `tt_objects` | `CX_APJ_RT_CONTENT` | the objects of the run |
| `get_process` | **abstract** | – | `r_process` `ty_process` | – | the one process of all objects of the job |
| `get_application_name` | **abstract** | – | `r_application_name` `ZPRC_RUN_APP_NAME` | – | application of the run; shown in the Runs app, checked against `ZPRC_RUN` |
| `get_range` | static | `i_select_options` `tt_select_options`; `i_name` `ZIF_PRC_RUN=>ty_run_parameter`; EXPORTING `e_range` `ANY TABLE` | – | – | fills a typed range from a select option; empty (= all) if not supplied; no conversion exit |
| `notify_on_completion` | optional | – | `r_notify` `abap_bool` | – | notify the creator when the run ends (finished or aborted); default `abap_true` |
| `is_simulation` | optional | `i_select_options`; `i_parameter_values` | `r_simulation` `abap_boolean` | – | the run is a simulation; default `abap_false` |
| `abort_run` | `FINAL` | `i_message` `SYMSG` | – | `CX_APJ_RT_CONTENT` (always) | stops the run: discards open changes, writes the reason to the application log and the run (status aborted), notifies the creator |

Values arrive in `select` without conversion exit. Type each job parameter in `get_parameters` like the field it
selects (the demo: `C` length 10 for the contract ID), and convert in `select` where users enter external formats
(e.g. ALPHA).

Declare the parameter `P_UUID` (`ZIF_PRC_RUN=>co_parameter-p_uuid`, type `C` length 32) in `get_parameters` and in
the job template, and leave it empty. `initiateRun` fills it with the UUID of the run it created; the run job then
continues this run. Scheduled directly, the job creates a run of its own. Never fill `P_UUID` yourself.

The job user needs `ZPRC_RUN` activity 01 for the application. Otherwise the run job stops with `ZPRC_RUN/014`
"No authorization to start runs of application &1" before anything is selected.

### RAP action initiateRun

Static factory action of the run business object `ZR_PRC_RunTP`. It creates a run in status "planned" and schedules
its job with the commit of the caller's LUW.

| Field of `ZA_PRC_InitiateRunParameter` | Type | Meaning |
| --- | --- | --- |
| `selectOptionString` | `string(100000)` | select options and parameters of the job as JSON |
| `jobName` | `CHAR 120` | job text, shown in the Runs app |
| `jobTemplateName` | `CHAR 30` | job template of the run job |
| `applicationName` | `ZPRC_RUN_APP_NAME` | application of the run |

- `mapped-run` returns the new run under the `%cid` of the caller.
- The action adds `P_UUID` with the new run to the job parameters; do not pass it yourself. The job template must
  declare it (see [ZCL_PRC_RUN_JOB](#zcl_prc_run_job)).
- Rejections, each with `failed-run` and the message in `reported-run`; no run is created:

  | Message | Text |
  | --- | --- |
  | `ZPRC_PROCESS_MESSAGE/003` | No authorization to create runs for application '&1' |
  | `ZPRC_RUN/010` | Job template &1 does not exist or you are not authorized to schedule it |
  | `ZPRC_RUN/001` | Parameter &1 is not defined in job &2 (not checked on S/4HANA 2023: there the save fails with `ZPRC_RUN/009`) |
  | `ZPRC_RUN/011` | The run could not be created for application &1 |

- If the job cannot be scheduled in the save, the save fails for the run (`failed-run`, `ZPRC_RUN/009` "Job template
  &1 could not be scheduled: &2&3&4" in `reported-run`) and the whole LUW is discarded – no run without its job.

### ZCL_PRC_RUN_INITIATOR

Calls `initiateRun` for host applications, e.g. from an action of your own RAP BO. Get the instance with
`ZCL_PRC_RUN_INITIATOR=>get_instance( )`. No commit: the commit of your LUW saves the run and schedules the job.

| Method | Parameters | Returns | Meaning |
| --- | --- | --- | --- |
| `schedule_run` | `i_selection_json` `string`; `i_parameters` `tt_parameters` (`name` `ZIF_PRC_RUN=>ty_run_parameter`, `value` `string`); `i_application_name` `ZPRC_RUN_APP_NAME`; `i_job_name` `string`; `i_job_template_name` `ZIF_PRC_RUN=>ty_job_template_name`; EXPORTING `e_messages` `tt_messages` (table of `REF TO IF_ABAP_BEHV_MESSAGE`) | `r_run_uuid` `ZPRC_RUN-UUID` | creates the run and schedules its job; initial UUID if rejected, the reasons are in `e_messages` – pass them on as `REPORTED` |

`i_selection_json` holds the select options of the job as `/ui2/cl_json` serializes `CL_APJ_RT_API=>TT_JOB_PARAMETER_VALUE`
– one entry per parameter name with its value table. A Fiori elements app passes the filter values of its action in
this format; `i_parameters` adds single values (sign `I`, option `EQ`), e.g. a checkbox. Example for the rate
adjustment run – contracts 3000000001 to 3000000010, as a simulation:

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
without persistence, lock, commit, retry, session isolation and log.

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
