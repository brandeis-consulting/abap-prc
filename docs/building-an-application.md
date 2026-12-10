# Building an application

For ABAP developers who build their first own process on ABAP-PRC. It covers the process class, states and
transitions, messages, starting objects, a run job for mass processing, authorizations and unit tests. Try the
demos first: [Getting started](getting-started.md).

The examples are simplified from the demo classes named with each example. Objects with `ZMY_` / `ZCL_MY_` are
yours – replace them with your own names.

## What you build

The running example is the **equipment assignment** of the demos: when an equipment is created, a process assigns
it to the next free item of a service contract (process `DEMO_EQUI_ASSIGN_CONTRACT`, package
`ZABAP_PRC_DEMO_LOCAL_RAP_EVENT`). Mass processing uses the **rate adjustment run** of the service contracts
(application `DEMO_RATE_ADJUSTMENT`, package `ZABAP_PRC_DEMO_MASS`). Where a topic needs more – several steps, a
fork, a RAP save – this page names the demo that shows it and says why.

| Object | Required | Example in the demos |
| --- | --- | --- |
| Process class implementing `ZIF_PRC_PROCESS` | yes | `ZCL_PRC_DEMO_EQUI_ASSIGN_PROC` |
| One transition handler per start state, local classes of the process class | yes | `lcl_assign_to_srv_ctr` |
| Message class with your step messages | recommended | `ZPRC_DEMO_EVENT_EQUI` |
| Code that creates processed objects (API call, RAP event handler, RAP save) | yes | `ZCL_PRC_DEMO_EQUI_EVT_HDL` |
| Run job inheriting from `ZCL_PRC_RUN_JOB`, catalog entry and template | for mass runs | `ZCL_PRC_DEMO_ADJUST_RUN_JOB` |
| Unit tests based on `ZCL_PRC_TRANSITION_HANDLR_TEST` | recommended | `ZCL_PRC_DEMO_CREATE_EQUI_PROC` |

Write the process class in ABAP for Cloud Development, or release it (C1): ABAP-PRC creates it dynamically by
name. Call BAPIs through a released wrapper. See [Architecture](architecture.md#abap-cloud-and-standard-abap).

## 1 Design the states

A processed object moves from `START` to `FINISHED`. Both states exist already
(`zif_prc_process=>co_start`, `zif_prc_process=>co_finished`). Each transition is one step: one unit of work, one
commit. A state is where the object waits; the transition handler of that state does the work.

The equipment assignment has one step:

| State | Its transition handler does | Next state on success |
| --- | --- | --- |
| `START` | `lcl_assign_to_srv_ctr`: finds the next free contract item, assigns the equipment | `FINISHED` |
| `FINISHED` | – (end state) | – |

If the step fails – no free item, contract locked – the object stays in `START`; the retry job or a resume runs it
again.

### When you need more than one state

Add a state only if

- a change needs the committed result of the previous change (BAPI B reads the document of BAPI A from the
  database), or
- the process forks: one start state with several end states.

Do not split "evaluate" and "change" into two steps. If the change fails and runs again days later, the
evaluation is outdated.

A chain of two BAPIs – BAPI A creates a document, BAPI B creates a follow-up and reads the document from the
database – needs the commit in between, so it has two steps (demo `ZCL_PRC_DEMO_BJ_PROC`, *BAPIs in application
jobs*):

| State | Its transition handler does | Next state on success |
| --- | --- | --- |
| `START` | `lcl_call_bapi_a`: calls BAPI A, passes the document number in the payload | `A_CREATED` |
| `A_CREATED` | `lcl_call_bapi_b`: calls BAPI B with the document number from the payload | `FINISHED` |
| `FINISHED` | – (end state) | – |

If BAPI B fails, the object stays in `A_CREATED`; a resume or the retry job calls only BAPI B again. The code:
[A chain of two steps](#a-chain-of-two-steps).

Rules for the code of a step: [Golden rules](golden-rules.md).

## 2 Create the message class

Create a message class, e.g. `ZMY_EQUI` (demo: `ZPRC_DEMO_EVENT_EQUI`), with:

- one success message (S) per transition, e.g. 001 "Equipment &1 assigned to service contract &2, item &3",
- one failure message (E) for the process, phrased as intent, e.g. 002 "Equipment &1 could not be assigned to a
  service contract",
- error messages (E) for your own decisions to fail, e.g. 003 "No free item in an open or in-process service
  contract",
- one prefix message (I) for the application log, e.g. 004 "Equipment &1:".

The causes – EML or BAPI messages, exceptions – arrive as detail messages; your failure message is the header above
them.

## 3 Create the process class

Simplified from `ZCL_PRC_DEMO_EQUI_ASSIGN_PROC`:

```abap
CLASS zcl_my_equi_assign_proc DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_prc_process.

    ALIASES tt_transition FOR zif_prc_process~tt_transition.

    CONSTANTS co_process_name TYPE zprc_process_name       VALUE 'MY_EQUI_ASSIGN'.
    CONSTANTS co_class_name   TYPE zprc_process_impl_class VALUE 'ZCL_MY_EQUI_ASSIGN_PROC'.
ENDCLASS.


CLASS zcl_my_equi_assign_proc IMPLEMENTATION.

  METHOD zif_prc_process~get_transitions.
    r_transitions = VALUE tt_transition(
        ( start_state = zif_prc_process~co_start end_state = zif_prc_process~co_finished ) ).
  ENDMETHOD.

  METHOD zif_prc_process~get_transition_handler.
    CASE i_start_state.
      WHEN zif_prc_process~co_start.
        r_transition_handler = NEW lcl_assign_to_srv_ctr( ).
    ENDCASE.
  ENDMETHOD.

  METHOD zif_prc_process~get_url_for_processed_object.
    " Launchpad intent of your business object
    r_relative_url = |#MyEquipment-display?Equipment={ i_processed_object }|.
  ENDMETHOD.

ENDCLASS.
```

- `co_process_name` (up to 30 characters) is the name in the apps and in the authorization field `ZPRCNAME`. It is a
  convention of the demos, not part of `ZIF_PRC_PROCESS`; any constant or literal works.
- `co_class_name` is stored with every processed object; the engine creates the class by this name.
- `get_transitions` returns the graph. The engine checks every step against it. For more states add a constant per
  state (`TYPE zif_prc_process=>ty_state`) and one line per edge.
- `get_transition_handler` returns a new instance per call. A state without a handler is an error of the process
  definition, reported at the object.
- `get_url_for_processed_object` (optional) returns a relative URL. The apps show it as link to your business
  object, and the error mail uses it.
- `supports_simulation` (optional) allows simulation runs. Return `abap_true` only for a process with the states
  `START` and `FINISHED` only, whose transition has no effect outside its LUW. Example: `ZCL_PRC_DEMO_ADJ_RUN_PROC`.

## 4 Implement the transition handlers

Put the handlers into the local classes of the process class (*Local Types* / implementations include). Inherit
from `ZCL_PRC_TRANSITION_HANDLR_BASE`, not from `ZIF_PRC_TRANSITION_HANDLER` directly.

### A common root

With several handlers, a common root keeps what depends on the object only – here the log prefix. From the local
class `lcl_root` of `ZCL_PRC_DEMO_EQUI_ASSIGN_PROC`:

```abap
CLASS lcl_root DEFINITION INHERITING FROM zcl_prc_transition_handlr_base ABSTRACT.
  PROTECTED SECTION.
    METHODS get_message_prefix_for_log REDEFINITION.
ENDCLASS.


CLASS lcl_root IMPLEMENTATION.

  METHOD get_message_prefix_for_log.
    " Equipment &1:
    MESSAGE i004(zmy_equi) WITH i_processed_object_ext_id INTO DATA(dummy) ##NEEDED.
    r_message = sy_message( ).
  ENDMETHOD.

ENDCLASS.
```

### The step

Simplified from the local class `lcl_assign_to_srv_ctr` of `ZCL_PRC_DEMO_EQUI_ASSIGN_PROC`. It reads the free item
in the step that changes it and updates the contract item through the service contract business object:

```abap
CLASS lcl_assign_to_srv_ctr DEFINITION INHERITING FROM lcl_root.
  PROTECTED SECTION.
    METHODS perform_transition  REDEFINITION.
    METHODS get_success_message REDEFINITION.
    METHODS get_failure_message REDEFINITION.
  PRIVATE SECTION.
    DATA contract_id TYPE string.
    DATA item_number TYPE string.
ENDCLASS.


CLASS lcl_assign_to_srv_ctr IMPLEMENTATION.

  METHOD perform_transition.
    " Read the data you change in the step that changes it
    SELECT FROM zr_prc_demo_servicecontractitm AS item
             INNER JOIN zr_prc_demo_servicecontract AS contract ON contract~UUID = item~ParentUUID
           FIELDS item~UUID, item~ItemNumber, contract~ServiceContractID
           WHERE item~EquipmentId         = @space
             AND contract~LifecycleStatus IN ( 'A', 'B' )   " open, in process
           ORDER BY contract~ServiceContractID, item~ItemNumber
           INTO TABLE @DATA(free_items)
           UP TO 1 ROWS.

    IF free_items IS INITIAL.
      " Own decision to fail: MESSAGE e... INTO, then add_message_from_sy
      MESSAGE e003(zmy_equi) INTO DATA(dummy) ##NEEDED.
      get_message_handler( )->add_message_from_sy( ).
    ENDIF.

    DATA(free_item) = free_items[ 1 ].
    contract_id = |{ free_item-ServiceContractID ALPHA = OUT }|.
    item_number = |{ free_item-ItemNumber ALPHA = OUT }|.

    MODIFY ENTITIES OF zr_prc_demo_servicecontract
           ENTITY ServiceContractItem
           UPDATE FIELDS ( EquipmentId )
           WITH VALUE #( ( UUID = free_item-UUID EquipmentId = i_processed_object_ext_id ) )
           FAILED DATA(failed)
           REPORTED DATA(reported).

    " FAILED or an error in REPORTED fails the step. No COMMIT ENTITIES - ABAP-PRC commits.
    get_message_handler( )->add_eml_modify_result( i_failed   = failed
                                                   i_reported = reported ).
  ENDMETHOD.

  METHOD get_success_message.
    " Equipment &1 assigned to service contract &2, item &3 - called after the step succeeded,
    " so it may use results of the run
    MESSAGE s001(zmy_equi) WITH i_processed_object_ext_id contract_id item_number INTO DATA(dummy) ##NEEDED.
    r_message = sy_message( ).
  ENDMETHOD.

  METHOD get_failure_message.
    " Equipment &1 could not be assigned to a service contract - no results of the run here
    get_processed_object( IMPORTING e_processed_object_ext_id = DATA(equipment_id) ).
    MESSAGE e002(zmy_equi) WITH equipment_id INTO DATA(dummy) ##NEEDED.
    r_message = sy_message( ).
  ENDMETHOD.

ENDCLASS.
```

`add_message_from_sy` raises `ZCX_PRC_UNIT_OF_WORK_FAILED`, so the code after it runs only if a free item exists.
A lock of the service contract makes the step fail; the retry job processes it again later. The demo additionally
reports its own message e004 "Service contract &1 is locked - the assignment will be retried" instead of the
technical lock message.

What each method does:

| Method of `ZCL_PRC_TRANSITION_HANDLR_BASE` | Redefine | Rule |
| --- | --- | --- |
| `perform_transition` | always | Does the work. Feed every result into `get_message_handler( )`. No commit, no rollback. |
| `get_success_message` | recommended | Header of a successful step: type S, I or W. Without it the header is "Step processed successfully". |
| `get_failure_message` | recommended | Header of a failed step. May be called without the transition having run, so it must not depend on the run. Use `get_processed_object( )` for the object ID. Without it the header is the last error. |
| `get_message_prefix_for_log` | optional | Prefix of every entry in the application log. Depends on the object only. |
| `get_message_handler`, `get_processed_object`, `sy_message` | final | Helpers. `sy_message( )` returns the message of the last `MESSAGE … INTO`. |

### Report results to the message handler

A step fails only if the message handler knows about the error. Every method raises
`ZCX_PRC_UNIT_OF_WORK_FAILED` on an error, so you do not need to check anything in between.

| Result | Method |
| --- | --- |
| BAPI return table | `add_bapi_result( i_bapiret = … )` |
| EML response | `add_eml_modify_result( i_failed = … i_reported = … )` |
| Own message, own decision to fail | `MESSAGE e… INTO DATA(dummy)`, then `add_message_from_sy( )` |
| Caught exception | `add_exception( i_exception = … )` |
| Text without message class (not translatable) | `add_message_from_text( i_message_text = … i_message_severity = … )` |

Every E, A or X fails the step, and so does a non-initial `FAILED` of EML. Every method has `i_fail_step`: with
`abap_false` an error is a *finding* – recorded, but the step goes on and is committed. Findings, headers and the
apps' view of an error: [Error handling](error-handling.md).

### A chain of two steps

`perform_transition` gets the object's payload in `c_payload_json` and may change it; the next step gets the
changed payload. Pass only keys, never data you read – the next step reads the data itself. If the step fails, the
payload change is discarded.

The BAPI chain of [section 1](#when-you-need-more-than-one-state), simplified from the local classes
`lcl_create_legacy` and `lcl_create_followup` of `ZCL_PRC_DEMO_BJ_PROC`. `zcl_my_bapi_wrapper` stands for your
released wrapper of the BAPIs; it returns the BAPI return table typed `zif_prc_message_handler=>tt_bapiret2`.
`to_payload` / `from_payload` are static methods of your process class `zcl_my_order_proc` that convert its payload
structure with `XCO_CP_JSON` – copy them from `ZCL_PRC_DEMO_BJ_PROC`.

```abap
CLASS lcl_call_bapi_a DEFINITION INHERITING FROM zcl_prc_transition_handlr_base.
  PROTECTED SECTION.
    METHODS perform_transition REDEFINITION.
ENDCLASS.


CLASS lcl_call_bapi_a IMPLEMENTATION.

  METHOD perform_transition.
    zcl_my_bapi_wrapper=>create_document( EXPORTING i_order_id    = i_processed_object_ext_id
                                          IMPORTING e_document_id = DATA(document_id)
                                                    e_return      = DATA(return) ).

    " An error fails the step. No COMMIT WORK - ABAP-PRC commits.
    get_message_handler( )->add_bapi_result( return ).

    " Only the key goes to the next step
    c_payload_json = zcl_my_order_proc=>to_payload( VALUE #( document_id = document_id ) ).
  ENDMETHOD.

ENDCLASS.


CLASS lcl_call_bapi_b DEFINITION INHERITING FROM zcl_prc_transition_handlr_base.
  PROTECTED SECTION.
    METHODS perform_transition REDEFINITION.
ENDCLASS.


CLASS lcl_call_bapi_b IMPLEMENTATION.

  METHOD perform_transition.
    " The document is committed by the previous step; BAPI B reads it from the database
    DATA(document_id) = zcl_my_order_proc=>from_payload( c_payload_json )-document_id.

    IF document_id IS INITIAL.
      " Document of order &1 not found (message class of this process)
      MESSAGE e004(zmy_order) WITH i_processed_object_ext_id INTO DATA(dummy) ##NEEDED.
      get_message_handler( )->add_message_from_sy( ).
    ENDIF.

    get_message_handler( )->add_bapi_result( zcl_my_bapi_wrapper=>create_followup( document_id ) ).
  ENDMETHOD.

ENDCLASS.
```

The demo finds the document by another key instead: the document carries the UUID of its order, so
`lcl_create_followup` selects it from `ZI_PRC_DEMO_BJ_LEGACYDOC`; its payload carries the error modes of the job.
Either way the next step gets a key and reads the data fresh.

### A fork

If a start state has more than one end state, the handler returns the end state in `r_new_state`. Declare every
edge in `get_transitions`. From the local class `lcl_check_install` of `ZCL_PRC_DEMO_CREATE_EQUI_PROC` (RFC inbound
demo, the demo process with a fork):

```abap
METHOD perform_transition.
  " ... decide whether an installation is required
  IF lv_install_required = abap_true.
    r_new_state = zcl_prc_demo_create_equi_proc=>co_install_equi.
  ELSE.
    r_new_state = zif_prc_process=>co_finished.
  ENDIF.
ENDMETHOD.
```

Without a fork, leave `r_new_state` empty: the engine takes the only end state of the graph.

## 5 Create processed objects

Processed objects are created with `ZCL_PRC_PROCESSING_API`. Choose the method by where you call it:

| Method | Commits | Processing | Use it in |
| --- | --- | --- | --- |
| `create` | no | later, by the retry job | your own LUW, a transition |
| `create_and_process` | yes | now, in this session | a classrun, a report – **never** in a RAP save or a transition |
| `create_and_schedule_bgpf` | no | bgPF, started by the commit of your LUW | RAP save, RAP event handler, a transition |
| `create_and_schedule_job` | no | application job, released by the commit of your LUW | RAP save, a transition |

`create_and_schedule_bgpf` raises `CX_BGMC`, `create_and_schedule_job` raises `CX_APJ_RT` if the processing cannot be
scheduled. The objects are written anyway: report the error or keep the objects for the retry job. Full
signatures: [API reference](api-reference.md).

Each object is a line of `ZA_PRC_CreateProcessedObject`:

| Field | Meaning |
| --- | --- |
| `processName` | `co_process_name` of your process class – required |
| `factoryClassName` | `co_class_name` of your process class – required |
| `processedObject` | readable ID of your business object, shown in the apps (up to 50 characters) |
| `processedObjectUUID` | UUID of your business object, optional |
| `payloadJson` | payload for the first step, optional |
| `mailAddress` | recipient of the error mail, optional |
| `doNotProcessBefore` | earliest start, optional |
| `queueID`, `queuePosition` | queue: an object runs only when all its predecessors are finished, optional |
| `runUUID` | leave empty; the run job fills it |

The equipment assignment starts from a local RAP event handler – simplified from `ZCL_PRC_DEMO_EQUI_EVT_HDL`. It
hands the assignment to bgPF, so the user's save of the equipment neither waits for the assignment nor fails on it
(no free item, contract locked):

```abap
METHOD on_equipment_created.
  cl_abap_tx=>save( ).

  TRY.
      zcl_prc_processing_api=>get_instance( )->create_and_schedule_bgpf(
        VALUE #( FOR k IN equipment_created
                 ( processedObject  = k-Identifier
                   processName      = zcl_my_equi_assign_proc=>co_process_name
                   factoryClassName = zcl_my_equi_assign_proc=>co_class_name ) ) ).
    CATCH cx_bgmc.
      " The equipment is saved already: keep the objects in their start state,
      " the retry job processes them later
  ENDTRY.
ENDMETHOD.
```

From a classrun or a report, `create_and_process` creates and processes in one call – pattern of
`ZCL_PRC_DEMO_CREATE_EQUI_INIT` (RFC inbound demo, it creates its objects from a classrun):

```abap
METHOD if_oo_adt_classrun~main.
  zcl_prc_processing_api=>get_instance( )->create_and_process(
      VALUE #( ( processName      = zcl_my_equi_assign_proc=>co_process_name
                 factoryClassName = zcl_my_equi_assign_proc=>co_class_name
                 processedObject  = '10000001' ) ) ).
ENDMETHOD.
```

From the save of a RAP business object, call `create_and_schedule_bgpf` in `save_modified`: the RAP commit saves the
objects and starts the processing. Example: saver of `ZBP_R_PRC_DEMO_BR_PPPRC` (demo *BAPIs in RAP*, the demo that
creates objects in a RAP save).

`ZCL_PRC_PROCESSING_API` checks no authorization when it creates objects or processes them directly or via bgPF.
With `create` or `create_and_schedule_job` the retry job processes them and checks `ZPRC_PROC` 16 of its user. The
RAP action `createProcessedObject` of the processed object business object checks `ZPRC_PROC` 01 – use it if your
caller should be checked.

## 6 Build a run job for mass processing

A run processes many objects of one application as a whole: one run, one log, one mail at the end, monitored in the
app *Processing Center – Run*. You implement the selection; `ZCL_PRC_RUN_JOB` creates the run and its objects,
processes them and closes the run. Background: [Jobs – Run jobs](jobs.md#run-jobs).

Simplified from `ZCL_PRC_DEMO_ADJUST_RUN_JOB` (one select option instead of five). `zcl_my_rate_adj_proc` is a
process class like the one in section 3, with one step that adjusts one service contract (demo:
`ZCL_PRC_DEMO_ADJ_RUN_PROC`).

```abap
CLASS zcl_my_rate_adj_job DEFINITION PUBLIC INHERITING FROM zcl_prc_run_job FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS if_apj_dt_exec_object~get_parameters REDEFINITION.

    "! Application of the runs: Run app and authorization field ZPRCRUNAPP
    CONSTANTS co_application_name TYPE zprc_run_app_name VALUE 'MY_RATE_ADJUSTMENT'.
    CONSTANTS: BEGIN OF co_parameter,
                 contract_id TYPE zif_prc_run=>ty_run_parameter VALUE 'S_CTR',
               END OF co_parameter.

  PROTECTED SECTION.
    METHODS select               REDEFINITION.
    METHODS get_process          REDEFINITION.
    METHODS get_application_name REDEFINITION.
ENDCLASS.


CLASS zcl_my_rate_adj_job IMPLEMENTATION.

  METHOD if_apj_dt_exec_object~get_parameters.
    et_parameter_def = VALUE #(
        changeable_ind = abap_true
        ( selname = co_parameter-contract_id kind = if_apj_dt_exec_object=>select_option
          datatype = 'C' length = 10 param_text = 'Service Contract' )
        ( selname = zif_prc_run=>co_parameter-p_uuid kind = if_apj_dt_exec_object=>parameter
          datatype = 'C' length = 32 param_text = 'Run UUID' ) ).
  ENDMETHOD.

  METHOD select.
    DATA contracts TYPE RANGE OF zmy_contracts-contract_id.
    get_range( EXPORTING i_select_options = i_select_options
                         i_name           = co_parameter-contract_id
               IMPORTING e_range          = contracts ).

    SELECT contract_id, contract_uuid FROM zmy_contracts
      WHERE contract_id IN @contracts
      INTO TABLE @DATA(selected).

    r_objects = VALUE #( FOR s IN selected ( id = s-contract_id uuid = s-contract_uuid ) ).
  ENDMETHOD.

  METHOD get_process.
    r_process = VALUE #( name          = zcl_my_rate_adj_proc=>co_process_name
                         factory_class = zcl_my_rate_adj_proc=>co_class_name ).
  ENDMETHOD.

  METHOD get_application_name.
    r_application_name = co_application_name.
  ENDMETHOD.

ENDCLASS.
```

- `select`, `get_process`, `get_application_name` and `if_apj_dt_exec_object~get_parameters` are required.
- `get_range` fills a range typed like your field from a select option.
- Declare the parameter `P_UUID` (`zif_prc_run=>co_parameter-p_uuid`): a run started from an app passes its run in it.
- Optional: `notify_on_completion` (run mail, default on), `is_simulation` (default no; example
  `ZCL_PRC_DEMO_ADJUST_RUN_JOB` reads a checkbox `P_SIM`), `abort_run` to stop the run with a reason from `select`.
- An object in `r_objects` may also carry `payload_json`, `queue_id`, `queue_position` and
  `do_not_process_before`.

Then create in ADT, like for any application job:

1. An **application job catalog entry** for your class, e.g. `ZAJC_MY_RATE_ADJ` (demo: `ZAJC_PRC_DEMO_ADJUST_RUN`).
2. An **application job template** for the catalog entry, e.g. `ZAJT_MY_RATE_ADJ` (demo: `ZAJT_PRC_DEMO_ADJUST_RUN`).

Start the run in one of two ways:

- Schedule the template in the app *Application Jobs*.
- From your own app: the action `initiateRun` of the run business object, or `ZCL_PRC_RUN_INITIATOR`. Simplified
  from the action `adjustViaSelectOptions` of `ZBP_PRC_DEMO_SERVICECONTRACT`:

  ```abap
  DATA(run_uuid) = zcl_prc_run_initiator=>get_instance( )->schedule_run(
    EXPORTING i_selection_json    = keys[ 1 ]-%param-selectoptions
              i_parameters        = VALUE #( )
              i_application_name  = zcl_my_rate_adj_job=>co_application_name
              i_job_name          = |Rate adjustment { cl_abap_context_info=>get_system_date( ) }|
              i_job_template_name = 'ZAJT_MY_RATE_ADJ'
    IMPORTING e_messages          = DATA(messages) ).

  IF run_uuid IS INITIAL.
    " Rejected (e.g. unknown parameter or template): pass MESSAGES on as REPORTED
  ENDIF.
  ```

  The job is scheduled with the commit of your LUW. Format of the selection JSON: [API reference](api-reference.md#zcl_prc_run_initiator).

## 7 Give authorizations

| Who | Object | Value | Activities |
| --- | --- | --- | --- |
| Users who monitor and resume | `ZPRC_PROC` | `ZPRCNAME` = `MY_EQUI_ASSIGN` | 03, 16 |
| Support who also deletes | `ZPRC_PROC` | `ZPRCNAME` = `MY_EQUI_ASSIGN` | 03, 06, 16 |
| Retry job user | `ZPRC_PROC` | `ZPRCNAME` = `MY_EQUI_ASSIGN` | 16 |
| Run job user and users who start runs | `ZPRC_RUN` | `ZPRCRUNAPP` = `MY_RATE_ADJUSTMENT` | 01 |
| Users of the Run app | `ZPRC_RUN` | `ZPRCRUNAPP` = `MY_RATE_ADJUSTMENT` | 03 |

Always grant concrete names, never `*`. Without `ZPRC_RUN` 01 the run job is aborted before it selects anything.
Complete list, roles and SU24 values: [Authorizations](authorizations.md).

## 8 Test your transitions

`ZCL_PRC_TRANSITION_HANDLR_TEST` runs one step like the engine – your transition and the save simulation – without
persistence. Inherit your local test class from it. The equipment assignment demo has no transition tests, so the
example comes from the test classes of `ZCL_PRC_DEMO_CREATE_EQUI_PROC` (RFC inbound demo, it tests success and
failure of each step), shortened:

```abap
CLASS ltc_validate DEFINITION INHERITING FROM zcl_prc_transition_handlr_test FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS setup.
    METHODS success_reports_validation FOR TESTING RAISING zcx_prc_unit_of_work_failed.
    METHODS failure_reports_intent     FOR TESTING.
ENDCLASS.


CLASS ltc_validate IMPLEMENTATION.

  METHOD setup.
    initialize( i_process_class           = zcl_prc_demo_create_equi_proc=>co_class_name
                i_process_name            = zcl_prc_demo_create_equi_proc=>co_process_name
                i_processed_object_ext_id = 'EQUI001' ).
    TEST-INJECTION simulated_error.
      r_result = abap_false.
    END-TEST-INJECTION.
  ENDMETHOD.

  METHOD success_reports_validation.
    DATA(new_state) = perform_transition( zif_prc_process=>co_start ).

    cl_abap_unit_assert=>assert_equals( exp = zcl_prc_demo_create_equi_proc=>co_create_equi
                                        act = new_state ).
    assert_header( i_msgid = 'ZPRC_DEMO_API_EQUI' i_msgty = 'S' i_msgno = '002' ).
  ENDMETHOD.

  METHOD failure_reports_intent.
    TEST-INJECTION simulated_error.
      r_result = abap_true.
    END-TEST-INJECTION.

    TRY.
        perform_transition( zif_prc_process=>co_start ).
        cl_abap_unit_assert=>fail( `Transition should have failed` ).
      CATCH zcx_prc_unit_of_work_failed.
        " Header: the failure message of the transition - the cause stays a detail
        assert_header( i_msgid = 'ZPRC_DEMO_API_EQUI' i_msgty = 'E' i_msgno = '010' ).
        assert_message_exists( i_msgid = 'ZPRC_DEMO_API_EQUI' i_msgty = 'E' i_msgno = '001' ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
```

- `initialize` sets process and object for all following calls; optional `i_payload_json` and
  `i_simulate_save` (default `abap_true`).
- `perform_transition( start_state )` returns the end state as the engine determines it, or raises
  `ZCX_PRC_UNIT_OF_WORK_FAILED`.
- After the call, `header` is the step header as the engine writes it, `message_handler` holds the messages,
  `payload_json` the payload.
- `get_message_prefix_for_log( start_state )` returns the log prefix.
- Hide randomness and waiting behind test seams (`TEST-SEAM` in the handler, `TEST-INJECTION` in the test).
- Risk level and duration of the test hierarchy: [API reference](api-reference.md#zcl_prc_transition_handlr_test).

## Checklist

- [ ] States only where a commit or a fork needs them.
- [ ] No `COMMIT WORK`, `COMMIT ENTITIES`, `ROLLBACK WORK` or new sessions in a transition
  ([Golden rules](golden-rules.md)).
- [ ] Only keys in the payload; every step reads the data it changes.
- [ ] Every result goes to the message handler.
- [ ] Success and failure messages phrased for the business user.
- [ ] Objects created with the right API method for the caller.
- [ ] Authorizations with concrete process and application names.
- [ ] One unit test per transition, success and failure.
- [ ] Retry job scheduled for your process ([Jobs](jobs.md)).

## More

- [Golden rules](golden-rules.md) – rules for the code of a transition
- [Error handling](error-handling.md) – failures, findings, headers, retry and resume
- [Transactional model](transactional-model.md) – what the engine does around your step
- [API reference](api-reference.md) – all public interfaces and methods
- [Jobs](jobs.md) · [Authorizations](authorizations.md) · [Operations](operations.md) · [Apps](apps.md)
