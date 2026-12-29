# Building an application

For ABAP developers who build their first own process on ABAP-PRC. It covers the process class, states and
transitions, messages, starting objects, a run job for mass processing, authorizations and unit tests. Try the
demos first: [Getting started](getting-started.md).

The examples are objects of the demos with their real names. Open them in ADT beside this page, and use your own names
in your own application. The code is shortened: `...` marks what is left out.

## The smallest process

One class of the demos is the process, its only step and the start. Run `ZCL_PRC_DEMO_FIRST_PROCESS` with F9 in ADT, then
find the object `4711` in the app *Processed Object*. It needs no bgPF, and every run creates a new object.

```abap
CLASS zcl_prc_demo_first_process DEFINITION PUBLIC
  INHERITING FROM zcl_prc_transition_handlr_base FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_prc_process.
    INTERFACES if_oo_adt_classrun.

    CONSTANTS co_class_name   TYPE zprc_process_impl_class VALUE 'ZCL_PRC_DEMO_FIRST_PROCESS'.
    CONSTANTS co_process_name TYPE zprc_process_name       VALUE 'DEMO_FIRST_PROCESS'.

  PROTECTED SECTION.
    METHODS perform_transition REDEFINITION.
ENDCLASS.

CLASS zcl_prc_demo_first_process IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    " Creates the object, commits and processes it
    zcl_prc_processing_api=>get_instance( )->create_and_process(
        VALUE #( ( processName      = co_process_name
                   factoryClassName = co_class_name
                   processedObject  = '4711' ) ) ).
    out->write( 'Object 4711 processed - see the app Processed Object' ).
  ENDMETHOD.

  METHOD zif_prc_process~get_process_name.
    r_process_name = co_process_name.
  ENDMETHOD.

  METHOD zif_prc_process~get_process_name_text.
    " First Process
    MESSAGE s001(zprc_demo_first) INTO r_text.
  ENDMETHOD.

  METHOD zif_prc_process~get_transitions.
    r_transitions = VALUE #( ( start_state = zif_prc_process=>co_start
                               end_state   = zif_prc_process=>co_finished ) ).
  ENDMETHOD.

  METHOD zif_prc_process~get_transition_handler.
    r_transition_handler = NEW zcl_prc_demo_first_process( ).
  ENDMETHOD.

  METHOD zif_prc_process~get_url_for_processed_object.
    " No app for this object: no link
  ENDMETHOD.

  METHOD perform_transition.
    " Your logic goes here: EML or a released BAPI wrapper, no COMMIT WORK
  ENDMETHOD.

ENDCLASS.
```

`create_and_process` commits: use it only in a classrun or a report, never in a step or a RAP save. Your own class belongs
into a package of the same software component as ABAP-PRC, or is released with C1.

A real process has a class of its own for each step, messages and tests:

## What you build

The running example is the **equipment assignment** of the demos: when an equipment is created, a process assigns it to
the next free item of a service contract (process `DEMO_EQUI_ASSIGN_CONTRACT`, package
`ZABAP_PRC_DEMO_LOCAL_RAP_EVENT`). Mass processing uses the **rate adjustment run** of the service contracts
(run name `DEMO_RATE_ADJUSTMENT`, package `ZABAP_PRC_DEMO_MASS`). Where a topic needs more – several steps, a fork, a
RAP save – this page names the demo that shows it.

| Object | Required | Example in the demos |
| --- | --- | --- |
| Process class implementing `ZIF_PRC_PROCESS` | yes | `ZCL_PRC_DEMO_EQUI_ASSIGN_PROC` |
| One transition handler per start state, local classes of the process class | yes | `lcl_assign_to_srv_ctr` |
| Message class with your step messages | recommended | `ZPRC_DEMO_EVENT_EQUI` |
| Code that creates processed objects (API call, RAP event handler, RAP save) | yes | `ZCL_PRC_DEMO_EQUI_EVT_HDL` |
| Run job inheriting from `ZCL_PRC_RUN_JOB`, application job catalog entry and template | for mass runs | `ZCL_PRC_DEMO_ADJUST_RUN_JOB`, `ZAJC_PRC_DEMO_ADJUST_RUN`, `ZAJT_PRC_DEMO_ADJUST_RUN` |
| Unit tests based on `ZCL_PRC_TRANSITION_HANDLR_TEST` | recommended | test classes of `ZCL_PRC_DEMO_CREATE_EQUI_PROC` |

Write the process class in ABAP for Cloud Development; a Standard ABAP class needs a C1 release, too. Call BAPIs through a
released wrapper. See [Architecture](architecture.md#abap-cloud-and-standard-abap).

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

A chain of two BAPIs needs the commit in between, so it has two steps: BAPI A creates a document, BAPI B creates a
follow-up and reads the document from the database. Example: process `DEMO_BAPI_JOB`, class `ZCL_PRC_DEMO_BJ_PROC` (demo
*BAPIs in application jobs*):

| State | Its transition handler does | Next state on success |
| --- | --- | --- |
| `START` | `lcl_create_legacy`: calls BAPI A | `LEGACY_CREATED` |
| `LEGACY_CREATED` | `lcl_create_followup`: finds the document of BAPI A, calls BAPI B with its number | `FINISHED` |
| `FINISHED` | – (end state) | – |

If BAPI B fails, the object stays in `LEGACY_CREATED`; a resume or the retry job calls only BAPI B again. The code: [A
chain of two steps](#a-chain-of-two-steps).

Rules for the code of a step: [Golden rules](golden-rules.md).

## 2 Create the message class

Give your process these messages. The numbers are those of the demo message class `ZPRC_DEMO_EVENT_EQUI`:

| Message | Type | Demo |
| --- | --- | --- |
| success, one per transition | S | 001 "Equipment &1 assigned to service contract &2, item &3" |
| failure, phrased as intent | E | 002 "Equipment &1 could not be assigned to a service contract" |
| your own decisions to fail | E | 003 "No free item in an open or in-process service contract", 004 "Service contract &1 is locked - the assignment will be retried", 007 "Service contract &1 has changed - the assignment will be retried" |
| prefix for the application log | I | 005 "Equipment &1:" |
| text of the process for the apps | S | 006 "Assign Equipment to a Service Contract" |

The causes – EML or BAPI messages, exceptions you catch and pass on – arrive as detail messages; your failure message is
the header above them. An exception you do not catch is the header itself.

## 3 Create the process class

The process class of the equipment assignment:

```abap
CLASS zcl_prc_demo_equi_assign_proc DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_prc_process.

    ALIASES tt_transition FOR zif_prc_process~tt_transition.
    ...
    CONSTANTS co_class_name    TYPE zprc_process_impl_class VALUE 'ZCL_PRC_DEMO_EQUI_ASSIGN_PROC'.
    CONSTANTS co_process_name  TYPE zprc_process_name VALUE 'DEMO_EQUI_ASSIGN_CONTRACT'.
    ...
ENDCLASS.


CLASS zcl_prc_demo_equi_assign_proc IMPLEMENTATION.
  ...
  METHOD zif_prc_process~get_process_name.
    r_process_name = co_process_name.
  ENDMETHOD.

  METHOD zif_prc_process~get_process_name_text.
    " Assign Equipment to a Service Contract
    MESSAGE s006(zprc_demo_event_equi) INTO r_text.
  ENDMETHOD.

  METHOD zif_prc_process~get_transitions.
    r_transitions = VALUE tt_transition( ( start_state = zif_prc_process~co_start  end_state   = zif_prc_process~co_finished ) ).
  ENDMETHOD.

  METHOD zif_prc_process~get_transition_handler.
    CASE i_start_state.
      WHEN zif_prc_process~co_start.
        r_transition_handler = NEW lcl_assign_to_srv_ctr( ).
      ...
    ENDCASE.
  ENDMETHOD.

  METHOD zif_prc_process~get_url_for_processed_object.
    " The identifier filters the list, the complete key opens the page. Escaped twice: as
    " a parameter of the intent, and the intent as a part of the URL.
    DATA(identifier) = escape( val    = escape( val    = |{ i_processed_object }|
                                                format = cl_abap_format=>e_url_full )
                               format = cl_abap_format=>e_url_full ).
    r_relative_url = |#ABAP_PRC_Demo_Equipment-show?Identifier={ identifier }&IsActiveEntity=true|.
  ENDMETHOD.
ENDCLASS.
```

- `co_process_name` (up to 30 characters) is the name in the apps and in the authorization field `ZPRCNAME`. Do not start
  it with `PRC_`: these names are reserved for ABAP-PRC. The constant is only for your callers, ABAP-PRC never reads it.
  One class has one process name.
- `get_process_name` (optional, recommended) returns the process name. ABAP-PRC compares it with the process name of
  every object it creates and rejects a class of another process. Without the method nothing is compared, and each new
  object gets a warning. Return a fixed name only, and keep the constructor of the class free of database access and
  other logic.
- `co_class_name` is stored with every processed object; the engine creates the class by this name. **After go-live, do not
  rename the process, its class or a state while objects are open**, and keep the handler of an old state until no object
  waits in it: otherwise their next step fails.
- `get_transitions` returns the graph. The engine checks every step against the graph. For more states add a constant
  per state (`TYPE zif_prc_process=>ty_state`) and one line per edge. With `errors_allowed` an object can [end with an
  error](error-handling.md#end-with-an-error) instead of being retried.
- `get_transition_handler` returns a new instance per call. A state without a handler is an error of the process
  definition, reported at the object.
- `get_url_for_processed_object` returns a relative URL; leave the result empty if there is none. The apps show the URL
  as link to your business object, see [Link to your business object](#link-to-your-business-object).
- `get_process_name_text` and `get_state_text` (optional) return texts for the apps, see
  [Texts for the apps](#texts-for-the-apps).
- `supports_simulation` (optional) allows simulation runs. Return `abap_true` only for a process with the states
  `START` and `FINISHED` only, whose transition has no effect outside its LUW. Example: `ZCL_PRC_DEMO_ADJ_RUN_PROC`.

### Link to your business object

The link in the app *Processed Object* leads to your app, best to the page of exactly this business object. For a Fiori
elements app of your own ([SAP: Inbound
Navigation](https://help.sap.com/docs/ABAP_PLATFORM_NEW/468a97775123488ab3345a0c48cadd8f/c337d8bde8c544598969c8e4edaab262.html)):

- Pass **all** key fields. For an app with draft, `IsActiveEntity=true` is one of them.
- A hidden key such as a UUID opens the page, but does not filter the list: pass a readable field with a unique value as
  well. Convert a UUID to the format with hyphens first (`cl_system_uuid=>convert_uuid_x16_static`, `uuid_c36`).
- Escape values that can contain other characters than letters and digits **twice**: once as a parameter of the intent,
  once as a part of the URL. With one escape, values with `&`, `%` or `+` break the link.

Examples: `ZCL_PRC_DEMO_EQUI_ASSIGN_PROC` (app with draft), `ZCL_PRC_DEMO_BILLING_PROC` (readable field and UUID).

### Texts for the apps

The apps show the process name and the states of an object. Your process class can return a readable text for each.
ABAP-PRC has the texts of `START` and `FINISHED`; a process with only these two states does not need `get_state_text`.
`ZCL_PRC_DEMO_BJ_PROC` has a further state, `LEGACY_CREATED`, and one message per text in its message class:

```abap
METHOD zif_prc_process~get_process_name_text.
  " Legacy Posting of an Order
  MESSAGE s032(zprc_demo_bapi_job) INTO r_text.
ENDMETHOD.

METHOD zif_prc_process~get_state_text.
  CASE i_state.
    WHEN co_legacy_created.
      " Legacy Document Created
      MESSAGE s033(zprc_demo_bapi_job) INTO r_text.
  ENDCASE.
ENDMETHOD.
```

- Both methods are optional. Without a text the apps show the technical name only.
- Return a constant, translatable text, e.g. a message or a text symbol, in the logon language. At most 60 characters are
  shown.
- The methods are called while a list is read, once per process and state and request. Do not read the database in them,
  do not commit, and keep the constructor of the class free of logic.
- An exception in the method leaves the text empty. A runtime error that cannot be caught (short dump) ends the
  request, and the app shows an error instead of the list.
- Users filter and sort by the technical name, not by the text.

A run job returns the text of its run name in the same way: redefine `get_application_name_text` in the public section.
The class of the run job must be ABAP Cloud or released with C1, otherwise the app shows the run name only. The text
appears after the next start of the run job, then also for older runs.

## 4 Implement the transition handlers

Put the handlers into the local classes of the process class (*Local Types* / implementations include). Inherit
from `ZCL_PRC_TRANSITION_HANDLR_BASE`, not from `ZIF_PRC_TRANSITION_HANDLER` directly.

### A common root

With several handlers, a common root keeps what depends on the object only – here the log prefix. The local class
`lcl_root` of `ZCL_PRC_DEMO_EQUI_ASSIGN_PROC`:

```abap
CLASS lcl_root DEFINITION INHERITING FROM zcl_prc_transition_handlr_base ABSTRACT.
  PROTECTED SECTION.
    METHODS get_message_prefix_for_log REDEFINITION.
ENDCLASS.


CLASS lcl_root IMPLEMENTATION.

  METHOD get_message_prefix_for_log.
    " Equipment &1:
    MESSAGE i005(zprc_demo_event_equi) WITH i_processed_object_ext_id INTO DATA(message_prefix) ##NEEDED.
    r_message = sy_message( ).
  ENDMETHOD.

ENDCLASS.
```

### The step

The local class `lcl_assign_to_srv_ctr` of `ZCL_PRC_DEMO_EQUI_ASSIGN_PROC` does the assignment. It reads the free item
in the step that changes it and updates the contract item through the service contract business object. The payload holds
the statuses of the contracts that may get the equipment; the step adds the contract and the item it found
([Payload](#a-chain-of-two-steps)).

**Steps run in parallel: lock, then read, then change.** Two steps can find the same free item. The update locks the
contract, so the step then reads the item again from the database (`READ ENTITIES` would return its own update) and fails
if the item is taken; the retry job then looks for another one. If you know the object before you read it, lock it first
with `SET LOCKS`, as in `ZCL_PRC_DEMO_CONS_CHECK_PROC`.

```abap
CLASS lcl_assign_to_srv_ctr DEFINITION INHERITING FROM lcl_root.
  PROTECTED SECTION.
    METHODS get_success_message REDEFINITION.
    METHODS get_failure_message REDEFINITION.
    METHODS perform_transition REDEFINITION.

  PRIVATE SECTION.
    " For the messages, without leading zeros
    DATA mv_equipment_id TYPE string.
    DATA mv_contract_id  TYPE c LENGTH 10.
    DATA mv_item_number  TYPE c LENGTH 6.
ENDCLASS.


CLASS lcl_assign_to_srv_ctr IMPLEMENTATION.
  METHOD perform_transition.
    mv_equipment_id = |{ i_processed_object_ext_id ALPHA = OUT }|.

    DATA(payload) = zcl_prc_demo_equi_assign_proc=>from_payload( c_payload_json ).
    DATA statuses TYPE RANGE OF zprc_demo_lifecycle_status.
    ... " fills statuses from the payload

    SELECT FROM zr_prc_demo_servicecontractitm AS item
             INNER JOIN zr_prc_demo_servicecontract AS contract ON contract~UUID = item~ParentUUID
           FIELDS item~UUID, item~ItemNumber, contract~ServiceContractID
           WHERE item~EquipmentId         = @space
             AND contract~LifecycleStatus IN @statuses
           ORDER BY contract~ServiceContractID, item~ItemNumber
           INTO TABLE @DATA(lt_free_items)
           UP TO 1 ROWS.

    IF lt_free_items IS INITIAL.
      " No free item in an open or in-process service contract
      MESSAGE e003(zprc_demo_event_equi) INTO DATA(lv_dummy_message) ##NEEDED.
      get_message_handler( )->add_message_from_sy( ).
    ENDIF.

    DATA(ls_free_item) = lt_free_items[ 1 ].
    mv_contract_id = |{ ls_free_item-ServiceContractID ALPHA = OUT }|.
    mv_item_number = |{ ls_free_item-ItemNumber ALPHA = OUT }|.

    MODIFY ENTITIES OF zr_prc_demo_servicecontract
           ENTITY ServiceContractItem
           UPDATE FIELDS ( EquipmentId )
           WITH VALUE #( ( UUID = ls_free_item-UUID EquipmentId = i_processed_object_ext_id ) )
           FAILED DATA(ls_failed)
           REPORTED DATA(ls_reported).

    IF line_exists( ls_failed-servicecontractitem[ %fail-cause = if_abap_behv=>cause-locked ] ).
      " Service contract &1 is locked - the step fails, the retry job tries again later.
      " The readable message instead of the technical lock message of the BO.
      MESSAGE e004(zprc_demo_event_equi) WITH mv_contract_id INTO lv_dummy_message ##NEEDED.
      get_message_handler( )->add_message_from_sy( ).
    ENDIF.
    " FAILED or an error in REPORTED fails the step
    get_message_handler( )->add_eml_modify_result( i_failed   = ls_failed
                                                   i_reported = ls_reported ).

    " The contract is locked now: is the item still free?
    SELECT SINGLE FROM zprc_demo_sc_itm AS item
             INNER JOIN zprc_demo_srvctr AS contract ON contract~uuid = item~parent_uuid
           FIELDS @abap_true
           WHERE item~uuid                 = @ls_free_item-UUID
             AND item~equipment_id         = @space
             AND contract~lifecycle_status IN @statuses
           INTO @DATA(lv_still_free) ##NEEDED.
    IF sy-subrc <> 0.
      " Service contract &1 has changed - the step fails, the retry job looks for another item
      MESSAGE e007(zprc_demo_event_equi) WITH mv_contract_id INTO lv_dummy_message ##NEEDED.
      get_message_handler( )->add_message_from_sy( ).
    ENDIF.

    " Shown in the app Processed Object. If the step fails, the payload stays as it was.
    payload-assigned_to = VALUE #( contract_id = ls_free_item-ServiceContractID
                                   item_number = ls_free_item-ItemNumber ).
    c_payload_json = zcl_prc_demo_equi_assign_proc=>to_payload( payload ).
  ENDMETHOD.

  METHOD get_failure_message.
    " Equipment &1 could not be assigned to a service contract
    MESSAGE e002(zprc_demo_event_equi) WITH mv_equipment_id INTO DATA(lv_dummy_message) ##NEEDED.
    r_message = sy_message( ).
  ENDMETHOD.

  METHOD get_success_message.
    " Equipment &1 assigned to service contract &2, item &3
    MESSAGE s001(zprc_demo_event_equi) WITH mv_equipment_id mv_contract_id mv_item_number
            INTO DATA(lv_dummy_message) ##NEEDED.
    r_message = sy_message( ).
  ENDMETHOD.
ENDCLASS.
```

- `add_message_from_sy` raises `ZCX_PRC_UNIT_OF_WORK_FAILED`: the code after it runs only if a free item exists.
- There is no `COMMIT ENTITIES`: ABAP-PRC commits.

What each method does: [API reference](api-reference.md#zcl_prc_transition_handlr_base). `get_failure_message` must not use
results of the step.

### Report results to the message handler

A step fails only if the message handler knows about the error. Every method in the table below raises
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

`perform_transition` gets the object's payload in `c_payload_json` and may change it; the next step gets the changed
payload. Pass only keys, never data you read – the next step reads the data itself. If the step fails, the payload
change is discarded. `to_payload` and `from_payload` in the demos are static methods of the process class that convert
the payload structure with `XCO_CP_JSON`; copy them from `ZCL_PRC_DEMO_EQUI_ASSIGN_PROC`.

Everybody who may display the object sees its payload in the app *Processed Object* ([Payload](apps.md#payload)). Store
only the keys the steps need, and no personal data where a key is enough. Keys that identify a person, e.g. a personnel
number, can be personal data, too.

The BAPI chain of [section 1](#when-you-need-more-than-one-state), from the local classes of `ZCL_PRC_DEMO_BJ_PROC`.
`ZCL_PRC_DEMO_BJ_BAPI_WRAP` is the released wrapper of the BAPIs; it returns their return tables.

```abap
CLASS lcl_create_legacy IMPLEMENTATION.

  METHOD perform_transition.
    ... " reads the order

    zcl_prc_demo_bj_bapi_wrap=>create(
      EXPORTING i_data     = VALUE #( ref_order_uuid = i_processed_object_ext_uuid
                                      ... )
      IMPORTING e_order_id = order_id
                e_return   = DATA(messages) ).

    " Error -> step fails. No COMMIT WORK - the engine commits.
    get_message_handler( )->add_bapi_result( messages ).
  ENDMETHOD.
  ...
ENDCLASS.


CLASS lcl_create_followup IMPLEMENTATION.

  METHOD perform_transition.
    " Committed by step 1 - read via the released view
    SELECT OrderID FROM zi_prc_demo_bj_legacydoc
      WHERE RefOrderUUID = @i_processed_object_ext_uuid
      ORDER BY OrderID DESCENDING
      INTO @order_id
      UP TO 1 ROWS.
    ENDSELECT.

    IF order_id IS INITIAL.
      ... " adds message e004: no legacy document found for the order; the step fails
    ENDIF.

    get_message_handler( )->add_bapi_result(
        zcl_prc_demo_bj_bapi_wrap=>followup(
          i_order_id   = order_id
          i_error_mode = zcl_prc_demo_bj_proc=>from_payload( c_payload_json )-mode_b ) ).
  ENDMETHOD.
  ...
ENDCLASS.
```

The second step finds the document because it carries the UUID of its order (`RefOrderUUID`). If your document has no
such reference, put its number into the payload in the first step. The payload of this demo holds only the errors that
the job provokes on purpose (`mode_a`, `mode_b`).

### A fork

If a start state has more than one end state, the handler returns the end state in `r_new_state`. Declare every edge in
`get_transitions`. From the local class `lcl_check_install` of `ZCL_PRC_DEMO_CREATE_EQUI_PROC` (demo *RFC inbound*):

```abap
" Called by perform_transition, which reads the record first
METHOD process_record.
  r_new_state = COND #( WHEN record-SuperordinateEquipment IS NOT INITIAL
                        THEN zcl_prc_demo_create_equi_proc=>co_install_equi
                        ELSE zif_prc_process=>co_finished ).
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
| `doNotProcessBefore` | earliest start (UTC), optional; the retry job then processes the object |
| `queueID`, `queuePosition` | queue within the process: an object runs only when all its predecessors are finished, optional. Positions must differ and ascend |
| `runUUID` | leave empty; the run job fills it |

**ABAP-PRC does not check whether an object for the same business object already exists.** If the same one can come twice,
e.g. because a run job is scheduled again, let the step check after locking whether its work is already done. In a run
job, let `select` also leave out what is done or still open.

The equipment assignment starts from a local RAP event handler, `ZCL_PRC_DEMO_EQUI_EVT_HDL`. The handler passes the
assignment to bgPF, so the user's save of the equipment neither waits for the assignment nor fails on it (no free item,
contract locked):

```abap
METHOD on_equipment_created.
  cl_abap_tx=>save( ).

  " The equipment itself is not copied: the step gets its key
  DATA(payload_json) = zcl_prc_demo_equi_assign_proc=>to_payload(
                           zcl_prc_demo_equi_assign_proc=>get_initial_payload( ) ).

  TRY.
      zcl_prc_processing_api=>get_instance( )->create_and_schedule_bgpf(
        VALUE #( FOR k IN equipment_created
                 ( processedObject  = k-Identifier
                   processName      = zcl_prc_demo_equi_assign_proc=>co_process_name
                   factoryClassName = zcl_prc_demo_equi_assign_proc=>co_class_name
                   payloadJson      = payload_json ) ) ).
    CATCH cx_bgmc ##NO_HANDLER.
      " The equipment is saved already, so the objects are kept. They stay in their
      " start state and the retry job assigns the equipment later.
  ENDTRY.
ENDMETHOD.
```

From the save of a RAP business object, call `create_and_schedule_bgpf` in `save_modified`: the RAP commit saves the
objects and starts the processing. Examples: saver of `ZBP_R_PRC_DEMO_INBOUNDEQUI` (demo *RFC inbound*: every new record
gets its processed object) and of `ZBP_R_PRC_DEMO_BR_PPPRC` (demo *BAPIs in RAP*: an action starts the process).

`ZCL_PRC_PROCESSING_API` checks no authorization when it creates objects or processes them directly or via bgPF.
With `create` or `create_and_schedule_job` the retry job processes them and checks `ZPRC_PROC` 16 of its user. The
RAP action `createProcessedObject` of the processed object business object checks `ZPRC_PROC` 01 – use it if your
caller should be checked.

## 6 Build a run job for mass processing

A run processes many objects of one process as a whole: one run, one log, one mail at the end, monitored in the
app *Processing Center – Run*. You implement the selection; `ZCL_PRC_RUN_JOB` creates the run and its objects,
processes them and closes the run. Background: [Jobs – Run jobs](jobs.md#run-jobs).

The run job of the rate adjustment, `ZCL_PRC_DEMO_ADJUST_RUN_JOB`, shown with one of its five select options. Its
process class `ZCL_PRC_DEMO_ADJ_RUN_PROC` (process `DEMO_SRV_CTR_ADJ_RUN`) is built like the one in section 3, with one
step that adjusts one service contract.

```abap
CLASS zcl_prc_demo_adjust_run_job DEFINITION
  PUBLIC
  INHERITING FROM zcl_prc_run_job FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    METHODS if_apj_dt_exec_object~get_parameters REDEFINITION.

    "! Application of the runs (Runs app, authorization ZPRC_RUN-ZPRCRUNAPP)
    CONSTANTS co_application_name  TYPE zprc_run_app_name                 VALUE 'DEMO_RATE_ADJUSTMENT'.
    "! Job template that schedules this job
    CONSTANTS co_job_template_name TYPE zif_prc_run=>ty_job_template_name VALUE 'ZAJT_PRC_DEMO_ADJUST_RUN'.

    CONSTANTS: BEGIN OF co_parameter,
                 contract_id        TYPE zif_prc_run=>ty_run_parameter VALUE 'S_CTR',
                 ...
               END OF co_parameter.
    ...
  PROTECTED SECTION.
    METHODS get_application_name REDEFINITION.
    METHODS get_process          REDEFINITION.
    METHODS select               REDEFINITION.
    ...
ENDCLASS.


CLASS zcl_prc_demo_adjust_run_job IMPLEMENTATION.

  METHOD if_apj_dt_exec_object~get_parameters.
    et_parameter_def = VALUE #(
        changeable_ind = abap_true
        ( selname    = co_parameter-contract_id
          kind       = if_apj_dt_exec_object=>select_option
          datatype   = 'C'
          length     = 10
          param_text = 'Service Contract' )
        ...
        ( selname    = zif_prc_run=>co_parameter-p_uuid
          kind       = if_apj_dt_exec_object=>parameter
          datatype   = 'C'
          length     = 32
          param_text = 'Run UUID' ) ).
  ENDMETHOD.


  METHOD select.
    " Ranges typed like the fields they select
    DATA contracts        TYPE RANGE OF ZI_PRC_Demo_SrvCtrItemSel-ServiceContractID.
    ...
    get_range( EXPORTING i_select_options = i_select_options
                         i_name           = co_parameter-contract_id
               IMPORTING e_range          = contracts ).
    ...
    SELECT DISTINCT ServiceContractID, ContractUUID
      FROM ZI_PRC_Demo_SrvCtrItemSel
      WHERE ServiceContractID IN @contracts
        ...
      INTO TABLE @DATA(selected).

    r_objects = VALUE #( FOR s IN selected ( id   = s-ServiceContractID
                                             uuid = s-ContractUUID ) ).
  ENDMETHOD.


  METHOD get_process.
    r_process = VALUE #( name          = zcl_prc_demo_adj_run_proc=>co_process_name
                         factory_class = zcl_prc_demo_adj_run_proc=>co_class_name ).
  ENDMETHOD.


  METHOD get_application_name.
    r_application_name = co_application_name.
  ENDMETHOD.
  ...
ENDCLASS.
```

- `select`, `get_process`, `get_application_name` and `if_apj_dt_exec_object~get_parameters` are required.
- `get_range` fills a range typed like your field from a select option.
- Declare the parameter `P_UUID` (`zif_prc_run=>co_parameter-p_uuid`) and leave it empty: a run started from an app
  passes its UUID in this parameter.
- Optional: `get_application_name_text` (public; text of the run name for the apps, same rules as in [Texts for the
  apps](#texts-for-the-apps)), `notify_on_completion` (run mail, default on), `is_simulation` (default no; the demo
  reads the checkbox `P_SIM`), `abort_run` to stop the run with a reason from `select`.
- An object in `r_objects` may also carry `payload_json`, `queue_id`, `queue_position` and
  `do_not_process_before`.

Then create an application job catalog entry for the class (demo: `ZAJC_PRC_DEMO_ADJUST_RUN`) and an application job
template for the catalog entry (demo: `ZAJT_PRC_DEMO_ADJUST_RUN`), both with the parameter `P_UUID`.

Start the run in one of two ways:

- Schedule the template in the app *Application Jobs*.
- From your own app: the action `initiateRun` of the run business object, or `ZCL_PRC_RUN_INITIATOR`. From the action
  `adjustViaSelectOptions` of `ZBP_PRC_DEMO_SERVICECONTRACT`:

  ```abap
  DATA(run_uuid) = zcl_prc_run_initiator=>get_instance( )->schedule_run(
    EXPORTING
      i_selection_json    = keys[ 1 ]-%param-selectoptions
      i_parameters        = VALUE #(
          ...
          ( name = zcl_prc_demo_adjust_run_job=>co_parameter-simulation         value = keys[ 1 ]-%param-Simulation ) )
      i_application_name  = zcl_prc_demo_adjust_run_job=>co_application_name
      i_job_name          = job_name
      i_job_template_name = zcl_prc_demo_adjust_run_job=>co_job_template_name
    IMPORTING
      e_messages          = messages ).

  " Run rejected (e.g. unknown parameter): show the reasons, no run is created
  IF run_uuid IS INITIAL.
    ... " passes messages on in failed and reported
  ENDIF.
  ```

  The job is scheduled with the commit of your LUW. Format of the selection JSON: [API
  reference](api-reference.md#zcl_prc_run_initiator).

## 7 Give authorizations

An application brings its process names (`ZPRC_PROC`, field `ZPRCNAME`) and run names (`ZPRC_RUN`, field `ZPRCRUNAPP`)
into the roles; here the processes `DEMO_EQUI_ASSIGN_CONTRACT` and `DEMO_SRV_CTR_ADJ_RUN` and the run name
`DEMO_RATE_ADJUSTMENT`. What you maintain in SU24 and what the administrator does with the names: [Authorizations –
Example 1](authorizations.md#2-example-1-a-new-process) and [Example
2](authorizations.md#3-example-2-a-new-run-with-a-fiori-app).

### What your own code needs

You need this table only if your code does more than the two examples. Maintain the values as SU24 default values of
your app's service group (`R3TR` `G4BA`), with concrete names. `S_START` for a job comes from the job in the role menu.

| Your code | Authorization of the user |
| --- | --- |
| `create`, `create_and_process`, `create_and_schedule_bgpf` of `ZCL_PRC_PROCESSING_API`, also the deprecated `create_processed_objects` (with `appl_job_execution` as in the third row, but a scheduling error is ignored) | none – check your own business authorization before the call |
| `process_synchronously`, `process_asynchronously_bgpf` | none – with empty parameters, every due object of every process is processed under the caller |
| `create_and_schedule_job`, `process_asynchronously_job` | `ZPRC_PROC`: `ACTVT` 16, `ZPRCNAME` = your process; `S_START`: `AUTHPGMID` `R3TR`, `AUTHOBJTYP` `SAJC`, `AUTHOBJNAM` `ZAJC_PRC_RETRY_JOB`. The retry job runs under the caller; without 16 it processes nothing, and new objects wait for the periodic retry job |
| RAP action `createProcessedObject` | `ZPRC_PROC`: `ACTVT` 01, `ZPRCNAME` = your process; for objects of a run also `ZPRC_RUN`: `ACTVT` 01, `ZPRCRUNAPP` = the run name of the run |
| show processed objects (`ZC_PRC_ProcessedObject`) | `ZPRC_PROC`: `ACTVT` 03, `ZPRCNAME` = your process – without it the list is empty, with no message |
| show runs (`ZC_PRC_Run`) | `ZPRC_RUN`: `ACTVT` 03, `ZPRCRUNAPP` = your run name – without it the list is empty, with no message |
| start a run with the action `initiateRun` | `ZPRC_RUN`: `ACTVT` 01, `ZPRCRUNAPP` = your run name |
| change or delete objects or runs by EML | `ACTVT` 02 (change of your extension fields, `triggerChangedEvent`; the fields that ABAP-PRC sets are rejected with `ZPRC_PROCESS_MESSAGE/034`) or 06 (delete): `ZPRC_PROC` for the process, `ZPRC_RUN` for the run name; deleting a run also needs `ZPRC_PROC` 06 for the processes of its objects |
| resume through `ZC_PRC_ProcessedObject` | `ZPRC_PROC`: `ACTVT` 03 and 16, `ZPRCNAME` = your process |

- **`PRIVILEGED`:** EML on the business objects processed object and run with `PRIVILEGED` skips these checks. One
  stays: deleting a run with objects checks `ZPRC_PROC` 06 for their processes. The business object of the processed
  messages has no privileged mode: its resume always checks `ZPRC_PROC` 16. Check your own authorization first.
- **Grant `ZPRC_PROC` 01 only to users and code you trust:** the creator passes the input data and the mail address, and
  the process runs with them under the user who processes the object, e.g. the job user. Implement `get_process_name` in
  every process class: only then ABAP-PRC checks that the class belongs to the process name
  ([API reference](api-reference.md)).
- **Start of a run:** the action `initiateRun` rejects a user without `ZPRC_RUN` 01 (`ZPRC_PROCESS_MESSAGE/003`).
  Through `ZCL_PRC_RUN_INITIATOR` the run is created, your app shows no error, and the run job aborts the run
  (`ZPRC_RUN/014`). If the job template does not exist, both ways report `ZPRC_RUN/010`; a missing `S_START` for the run
  job can have the same effect. Test the start with a user without `SAP_ALL`.

## 8 Test your transitions

`ZCL_PRC_TRANSITION_HANDLR_TEST` runs one step like the engine – your transition and the save simulation – without
persistence. Inherit your local test class from it. The example is from the test classes of
`ZCL_PRC_DEMO_CREATE_EQUI_PROC` (demo *RFC inbound*), here shortened to one class:

```abap
CLASS ltc_steps DEFINITION INHERITING FROM zcl_prc_transition_handlr_test FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    ...
    CLASS-DATA sql_double TYPE REF TO if_osql_test_environment.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS validated              FOR TESTING RAISING zcx_prc_unit_of_work_failed.
    METHODS no_serial_number_fails FOR TESTING.
ENDCLASS.


CLASS ltc_steps IMPLEMENTATION.
  METHOD class_setup.
    " The steps read test data instead of the database
    sql_double = cl_osql_test_environment=>create( VALUE #( ( 'ZR_PRC_DEMO_INBOUNDEQUIPMENT' )
                                                            ... ) ).
  ENDMETHOD.

  METHOD class_teardown.
    sql_double->destroy( ).
  ENDMETHOD.

  METHOD setup.
    ... " fills record, a correct record, and inserts it with given_records( )
    initialize( i_process_class             = zcl_prc_demo_create_equi_proc=>co_class_name
                i_process_name              = zcl_prc_demo_create_equi_proc=>co_process_name
                i_processed_object_ext_id   = CONV #( co_number )
                i_processed_object_ext_uuid = co_record ).
  ENDMETHOD.

  METHOD validated.
    cl_abap_unit_assert=>assert_equals( exp = zcl_prc_demo_create_equi_proc=>co_create_equi
                                        act = perform_transition( zif_prc_process=>co_start ) ).
    assert_header( i_msgid = co_msgid i_msgty = 'S' i_msgno = '002' ).
  ENDMETHOD.

  METHOD no_serial_number_fails.
    CLEAR record-SerialNumber.
    given_records( ).
    TRY.
        perform_transition( zif_prc_process=>co_start ).
        cl_abap_unit_assert=>fail( `The step must fail` ).
      CATCH zcx_prc_unit_of_work_failed.
        " Header: the failure message of the transition - the cause stays a detail
        assert_header( i_msgid = co_msgid i_msgty = 'E' i_msgno = '010' ).
        assert_message_exists( i_msgid = co_msgid i_msgty = 'E' i_msgno = '001' ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
```

- If the step uses EML, call `ROLLBACK ENTITIES` in `teardown`, as in the tests of `ZCL_PRC_DEMO_EQUI_ASSIGN_PROC`.
- Put `RISK LEVEL HARMLESS DURATION SHORT` on every test class of the hierarchy, otherwise ABAP Unit runs no tests and
  reports no error.
- Hide randomness and waiting behind test seams (`TEST-SEAM` in the handler, `TEST-INJECTION` in the test).

All methods and attributes: [API reference](api-reference.md#zcl_prc_transition_handlr_test).

## Checklist

- [ ] States only where a commit or a fork needs them.
- [ ] No `COMMIT WORK`, `COMMIT ENTITIES`, `ROLLBACK WORK` or new sessions in a transition
  ([Golden rules](golden-rules.md)).
- [ ] Only keys in the payload: everybody who may display the object sees the payload.
- [ ] Every step reads the data it changes, after locking it.
- [ ] The same business object twice does no harm.
- [ ] Every result goes to the message handler.
- [ ] Success and failure messages phrased for the business user.
- [ ] Objects created with the right API method for the caller.
- [ ] Authorizations with concrete process and run names.
- [ ] One unit test per transition, success and failure.

### Before go-live

- [ ] Process and run names, SU24 values and catalog handed to the basis admin
  ([Authorizations](authorizations.md)).
- [ ] The production system is set up ([Follow-on systems](installation.md#3-follow-on-systems)).
- [ ] Jobs scheduled for your processes; their user may do what the steps do ([Set up the
  jobs](authorizations.md#5-set-up-the-jobs)).
- [ ] Errors reach somebody: `mailAddress` filled, or the apps checked daily ([Monitoring
  routine](operations.md#monitoring-routine)).
- [ ] Payload and retention period agreed with data protection ([Personal data](operations.md#personal-data)).
- [ ] Support knows who resumes and who deletes ([Failed objects](operations.md#failed-objects)).
- [ ] Tested without `SAP_ALL` ([Check that it works](authorizations.md#6-check-that-it-works)).
