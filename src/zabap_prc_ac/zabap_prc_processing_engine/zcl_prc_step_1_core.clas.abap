"! <p class="shorttext synchronized">ABAP-PRC: Step layer 1 - core</p>
"!
"! Runs the business logic: instantiates the process class, gets the transition
"! for the current state, performs it on a copy of the payload and determines
"! the end state. Hands the transition out by reference, also on failure.
"!
"! Violations of the process definition raise ZCX_PRC_PROCESS_DEFINITION, which
"! the layer for unexpected errors catches. In a simulation run this includes a
"! process that may not run in a simulation, in every run a process that may
"! not have a transition ending with an error (both ZCL_PRC_SIMULATION): the
"! transition is not called.
"!
"! A commit in the transition is reported with the warning
"! ZPRC_PROCESS_MESSAGE/036, once per step and also if the transition fails.
"! It changes neither the outcome nor the header of the step.
CLASS zcl_prc_step_1_core DEFINITION PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_prc_processing_step.

    "! @parameter i_commit_watch | Watch for a commit in the transition; unbound: not reported.
    METHODS constructor IMPORTING i_commit_watch TYPE REF TO zif_prc_commit_watch OPTIONAL.

  PROTECTED SECTION.
  PRIVATE SECTION.
    DATA commit_watch TYPE REF TO zif_prc_commit_watch.

    "! The reason for a failed creation comes from the process loader, e.g. a missing
    "! release (C1): the exception only says that the class does not exist.
    METHODS create_process IMPORTING i_state          TYPE zif_prc_processing_engine=>ty_state
                           RETURNING VALUE(r_process) TYPE REF TO zif_prc_process.

    "! Performs the transition and watches it for a commit.
    METHODS perform_transition IMPORTING i_transition       TYPE REF TO zif_prc_transition_handler
                                         i_start_state      TYPE zif_prc_process=>ty_state
                                         i_message_handler  TYPE REF TO zif_prc_message_handler
                               CHANGING  c_payload_json     TYPE zprc_payload_json
                               RETURNING VALUE(r_end_state) TYPE zif_prc_process=>ty_state
                               RAISING   zcx_prc_unit_of_work_failed.

    "! Ends watching and adds the warning if the transition committed.
    METHODS warn_on_commit IMPORTING i_message_handler TYPE REF TO zif_prc_message_handler.

    "! The end state is the unique target of the start state; with several
    "! targets the transition has to propose one of them.
    METHODS get_end_state IMPORTING i_process            TYPE REF TO zif_prc_process
                                    i_state              TYPE zif_prc_processing_engine=>ty_state
                                    i_proposed_end_state TYPE zif_prc_process=>ty_state
                          RETURNING VALUE(r_end_state)   TYPE zif_prc_process=>ty_state.
ENDCLASS.



CLASS zcl_prc_step_1_core IMPLEMENTATION.

  METHOD constructor.
    commit_watch = i_commit_watch.
  ENDMETHOD.


  METHOD zif_prc_processing_step~execute.
    CLEAR e_transition.
    r_state = i_state.

    DATA(process) = create_process( i_state ).

    " A process that does not allow simulation is never called in one: its transition
    " could have effects outside the LUW that no rollback undoes. The same for a graph in
    " which no transition may end with an error
    DATA(not_allowed) = COND symsg( WHEN i_state-Simulation = abap_true
                                    THEN zcl_prc_simulation=>check( i_process    = process
                                                                    i_class_name = i_state-FactoryClassName )
                                    ELSE zcl_prc_simulation=>check_end_with_error(
                                             i_process    = process
                                             i_class_name = i_state-FactoryClassName ) ).
    IF not_allowed IS NOT INITIAL.
      RAISE EXCEPTION TYPE zcx_prc_process_definition
            MESSAGE ID not_allowed-msgid TYPE 'E' NUMBER not_allowed-msgno
            WITH not_allowed-msgv1 not_allowed-msgv2 not_allowed-msgv3 not_allowed-msgv4.
    ENDIF.

    e_transition = process->get_transition_handler( i_start_state      = i_state-State
                                                    i_processed_object = i_state-ExternalProcessedObjectID ).
    IF e_transition IS NOT BOUND.
      RAISE EXCEPTION TYPE zcx_prc_process_definition
            MESSAGE e007(zprc_process_message) WITH i_state-FactoryClassName i_state-State.
    ENDIF.

    e_transition->initialize( i_process_name              = i_state-ProcessName
                              i_message_handler           = i_message_handler
                              i_processed_object_ext_id   = i_state-ExternalProcessedObjectID
                              i_processed_object_ext_uuid = i_state-ExternalProcessedObjectUUID ).

    " The transition works on a copy of the payload: taken over only if it succeeds
    DATA(payload_json) = i_state-PayloadJson.
    DATA(proposed_end_state) = perform_transition( EXPORTING i_transition      = e_transition
                                                             i_start_state     = i_state-State
                                                             i_message_handler = i_message_handler
                                                   CHANGING  c_payload_json    = payload_json ).

    r_state-PayloadJson = payload_json.
    r_state-State       = get_end_state( i_process            = process
                                         i_state              = i_state
                                         i_proposed_end_state = proposed_end_state ).
  ENDMETHOD.


  METHOD perform_transition.
    IF commit_watch IS BOUND.
      commit_watch->start( ).
    ENDIF.
    TRY.
        r_end_state = i_transition->perform_transition( EXPORTING i_start_state  = i_start_state
                                                        CHANGING  c_payload_json = c_payload_json ).
      CLEANUP.
        " A failed transition: the exception goes on to the outer layers
        warn_on_commit( i_message_handler ).
    ENDTRY.
    warn_on_commit( i_message_handler ).
  ENDMETHOD.


  METHOD warn_on_commit.
    IF commit_watch IS NOT BOUND.
      RETURN.
    ENDIF.
    IF commit_watch->stop( ) = abap_false.
      RETURN.
    ENDIF.
    TRY.
        " COMMIT in the step: changes made before it cannot be rolled back
        MESSAGE w036(zprc_process_message) INTO DATA(text) ##NEEDED.
        i_message_handler->add_message_from_sy( ).
      CATCH zcx_prc_unit_of_work_failed ##NO_HANDLER.
        " A warning never fails the step
    ENDTRY.
  ENDMETHOD.


  METHOD create_process.
    TRY.
        CREATE OBJECT r_process TYPE (i_state-FactoryClassName).
      CATCH cx_sy_create_object_error INTO DATA(error).
        zcl_prc_process_loader=>get_process( EXPORTING i_class_name = i_state-FactoryClassName
                                             IMPORTING e_error      = DATA(reason) ).
        IF reason IS NOT INITIAL.
          RAISE EXCEPTION TYPE zcx_prc_process_definition
                MESSAGE ID reason-msgid TYPE 'E' NUMBER reason-msgno
                WITH reason-msgv1 reason-msgv2 reason-msgv3 reason-msgv4.
        ENDIF.
        RAISE EXCEPTION TYPE zcx_prc_process_definition
              MESSAGE e005(zprc_process_message) WITH i_state-FactoryClassName
              EXPORTING previous = error.
    ENDTRY.
  ENDMETHOD.


  METHOD get_end_state.
    DATA(transitions) = i_process->get_transitions( ).
    DATA(targets) = VALUE zif_prc_process=>tt_transition( FOR t IN transitions WHERE ( start_state = i_state-State )
                                                          ( t ) ).

    IF lines( targets ) = 1.
      r_end_state = targets[ 1 ]-end_state.
      IF i_proposed_end_state IS NOT INITIAL AND i_proposed_end_state <> r_end_state.
        RAISE EXCEPTION TYPE zcx_prc_process_definition
              MESSAGE e006(zprc_process_message) WITH i_state-State i_proposed_end_state i_state-FactoryClassName.
      ENDIF.
      RETURN.
    ENDIF.

    IF i_proposed_end_state IS INITIAL.
      RAISE EXCEPTION TYPE zcx_prc_process_definition
            MESSAGE e008(zprc_process_message) WITH i_state-FactoryClassName i_state-State.
    ENDIF.
    " Few targets per state: a sequential read is fine
    IF NOT line_exists( targets[ end_state = i_proposed_end_state ] ). "#EC CI_SORTSEQ
      RAISE EXCEPTION TYPE zcx_prc_process_definition
            MESSAGE e006(zprc_process_message) WITH i_state-State i_proposed_end_state i_state-FactoryClassName.
    ENDIF.
    r_end_state = i_proposed_end_state.
  ENDMETHOD.

ENDCLASS.
