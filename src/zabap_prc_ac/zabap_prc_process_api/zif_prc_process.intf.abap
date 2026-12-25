"! <p class="shorttext synchronized">A process: its state graph and its transitions</p>
"!
"! Implemented by one class per process; the class name is registered with the
"! processed objects of the process. The class describes the process as a
"! state graph from START to FINISHED and hands out one transition handler per
"! start state. Metadata (graph) and runtime (handler) are kept apart on
"! purpose: a start state with several end states (fork) has one handler that
"! returns the end state.
"!
"! The processing engine checks at runtime that a handler exists for the start
"! state (ZPRC_PROCESS_MESSAGE/007), that the reached transition is part of the
"! graph (006) and that a fork returns an end state (008).
INTERFACE zif_prc_process
  PUBLIC.

  "! State of a processed object
  TYPES ty_state TYPE zprc_state.
  "! First state of every processed object
  CONSTANTS co_start     TYPE ty_state VALUE 'START'.
  "! Final state; a processed object in this state is not processed any more
  CONSTANTS co_finished  TYPE ty_state VALUE 'FINISHED'.
  "! Retry count of an object whose automatic retries are used up. A failed step
  "! is retried after 5 min, 55 min, 23 h and 6 days; after that the object keeps
  "! this value and is processed again only when it is resumed or when the
  "! retry scheduling is ignored.
  CONSTANTS co_max_retry TYPE int4     VALUE 99999.

  "! Relative URL (FLP intent) to the business object behind a processed
  "! object - shown as link in the Processing Center and used in notifications.
  "!
  "! @parameter i_processed_object      | External ID of the processed object.
  "! @parameter i_processed_object_uuid | External UUID of the processed object.
  "! @parameter r_relative_url          | Relative URL, e.g. #Equipment-display?Equipment=4711; initial if none.
  METHODS get_url_for_processed_object IMPORTING i_processed_object      TYPE ZR_PRC_ProcessedObject-ExternalProcessedObjectID
                                                 i_processed_object_uuid TYPE ZR_PRC_ProcessedObject-ExternalProcessedObjectUUID
                                       RETURNING VALUE(r_relative_url)   TYPE string.

  " One edge of the state graph; the graph is the sorted table of all edges
  TYPES: BEGIN OF ty_transition,
           start_state    TYPE zif_prc_process=>ty_state,
           end_state      TYPE zif_prc_process=>ty_state,
           "! Only errors added with I_FAIL_STEP = ABAP_FALSE are allowed; every other error
           "! fails the step, with retry and resume. For START to FINISHED: the transition may
           "! be performed although the handler has such an error. The object ends in FINISHED
           "! with the last error as header; the changes of the transition are rolled back,
           "! there is no retry and no resume. Without the flag, the step fails
           "! (ZPRC_PROCESS_MESSAGE/024). Allowed only for a process with the states START and
           "! FINISHED only (029).
           errors_allowed TYPE abap_bool,
         END OF ty_transition,
         tt_transition TYPE SORTED TABLE OF ty_transition WITH UNIQUE KEY start_state end_state.

  "! Returns the state graph of the process: all transitions from START to
  "! FINISHED. Also used to calculate the remaining steps of an object.
  "!
  "! @parameter r_transitions | All transitions of the process.
  METHODS get_transitions RETURNING VALUE(r_transitions) TYPE tt_transition.

  "! Returns a new transition handler for the given start state.
  "!
  "! Called once per transition of one object; return a fresh instance every
  "! time (lifetime = one transition). Usually a CASE over the start state.
  "!
  "! @parameter i_start_state        | Start state of the transition to perform.
  "! @parameter i_processed_object   | External ID of the processed object.
  "! @parameter r_transition_handler | New handler; unbound if the state has none (error 007).
  METHODS get_transition_handler IMPORTING i_start_state               TYPE zif_prc_process=>ty_state
                                           i_processed_object          TYPE ZR_PRC_ProcessedObject-ExternalProcessedObjectID
                                 RETURNING VALUE(r_transition_handler) TYPE REF TO zif_prc_transition_handler.

  "! Whether the objects of this process may run in a simulation (run with
  "! Simulation = X): the transition is performed, its changes are rolled back
  "! and only the step is saved. Optional: without an implementation the
  "! result is initial and a simulation is not allowed.
  "!
  "! Return ABAP_TRUE only if the transition has no effect outside its LUW (no
  "! COMMIT WORK, no remote call, mail or bgPF of its own). Allowed only for a
  "! process with the states START and FINISHED only (ZCL_PRC_SIMULATION).
  "!
  "! @parameter r_result | ABAP_TRUE if a simulation is allowed.
  METHODS supports_simulation DEFAULT IGNORE
                              RETURNING VALUE(r_result) TYPE abap_bool.

  "! Name of the process this class belongs to. Optional, but recommended: with it, an
  "! object, or a run, with this class and another process name is rejected when it is
  "! created (ZPRC_PROCESS_MESSAGE/032). Without an implementation the result is initial:
  "! nothing is compared, and each new object gets the warning 033.
  "!
  "! Return a constant. The method is called when objects are created, outside the
  "! isolated step session.
  "!
  "! @parameter r_process_name | Process name; the same as in the processed objects.
  METHODS get_process_name DEFAULT IGNORE
                           RETURNING VALUE(r_process_name) TYPE zprc_process_name.

  "! Short text of the process in the logon language, shown in the apps next to the process
  "! name. Optional: without an implementation, or with an initial result, the apps show the
  "! process name only.
  "!
  "! Return a constant translatable text, e.g. a text symbol or a message, at most 60
  "! characters (the rest is cut off). The method is called while a list is read: no database
  "! access, no COMMIT. An exception is ignored, a runtime error ends the request.
  "!
  "! @parameter r_text | Text of the process, e.g. Create Equipment.
  METHODS get_process_name_text DEFAULT IGNORE
                                RETURNING VALUE(r_text) TYPE string.

  "! Short text of a state in the logon language, shown in the apps next to the state.
  "! Optional, with the same rules as GET_PROCESS_NAME_TEXT. Not called for START and
  "! FINISHED: ABAP-PRC has the texts of these states.
  "!
  "! @parameter i_state | State of this process; can be one that is no longer in the graph.
  "! @parameter r_text  | Text of the state; initial if unknown.
  METHODS get_state_text DEFAULT IGNORE
                         IMPORTING i_state       TYPE ty_state
                         RETURNING VALUE(r_text) TYPE string.

ENDINTERFACE.
