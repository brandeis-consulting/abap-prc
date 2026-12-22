"! <p class="shorttext synchronized">ABAP-PRC: Rule for simulation runs</p>
"!
"! The rules for processes whose objects are over after one step, whatever its
"! result: in a simulation, or with a transition that may end with an error.
"! Both need a process with the states START and FINISHED only.
"!
"! <h2>Simulation</h2>
"! CHECK is the one place of the rule whether a process may run in a simulation: the
"! process allows it (ZIF_PRC_PROCESS~SUPPORTS_SIMULATION) and knows no states
"! but START and FINISHED - one step, START to FINISHED, or START to START with
"! findings. A simulation is over after one step, so a process with further
"! states would never reach its end.
"!
"! Used before the first object exists (ZCL_PRC_RUN_JOB, run aborted) and by
"! the engine before a transition is performed (step FINISHED with error, the
"! transition is not called).
"!
"! <h2>End with an error</h2>
"! CHECK_END_WITH_ERROR is the rule for ERRORS_ALLOWED of a transition
"! (ZIF_PRC_PROCESS=>TY_TRANSITION). With further states, an object could end with
"! an error although the changes of its earlier steps are saved. Used by the engine
"! before a transition is performed: a program error of the process, the step fails.
CLASS zcl_prc_simulation DEFINITION PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    "! Why the process may not run in a simulation.
    "!
    "! @parameter i_process    | The process.
    "! @parameter i_class_name | Class of the process, for the message.
    "! @parameter r_message    | Reason (ZPRC_PROCESS_MESSAGE/026 or 027); initial if allowed.
    CLASS-METHODS check IMPORTING i_process        TYPE REF TO zif_prc_process
                                  i_class_name     TYPE zprc_process_impl_class
                        RETURNING VALUE(r_message) TYPE symsg.

    "! Why the process may not have a transition that may end with an error.
    "!
    "! @parameter i_process    | The process.
    "! @parameter i_class_name | Class of the process, for the message.
    "! @parameter r_message    | Reason (ZPRC_PROCESS_MESSAGE/029); initial if allowed or
    "!                           if no transition may end with an error.
    CLASS-METHODS check_end_with_error IMPORTING i_process        TYPE REF TO zif_prc_process
                                                 i_class_name     TYPE zprc_process_impl_class
                                       RETURNING VALUE(r_message) TYPE symsg.

  PROTECTED SECTION.
  PRIVATE SECTION.
    "! Whether the graph has states besides START and FINISHED.
    CLASS-METHODS has_further_states IMPORTING i_transitions   TYPE zif_prc_process=>tt_transition
                                     RETURNING VALUE(r_result) TYPE abap_bool.
ENDCLASS.



CLASS zcl_prc_simulation IMPLEMENTATION.

  METHOD check.
    IF i_process IS NOT BOUND OR i_process->supports_simulation( ) = abap_false.
      " Process class &1 does not allow simulation; nothing was processed
      MESSAGE e026(zprc_process_message) WITH i_class_name INTO DATA(not_allowed) ##NEEDED.
      r_message = VALUE #( msgid = sy-msgid msgty = sy-msgty msgno = sy-msgno msgv1 = sy-msgv1 ).
      RETURN.
    ENDIF.

    IF has_further_states( i_process->get_transitions( ) ) = abap_true.
      " Simulation needs a process with the states START and FINISHED only (&1)
      MESSAGE e027(zprc_process_message) WITH i_class_name INTO DATA(more_states) ##NEEDED.
      r_message = VALUE #( msgid = sy-msgid msgty = sy-msgty msgno = sy-msgno msgv1 = sy-msgv1 ).
    ENDIF.
  ENDMETHOD.


  METHOD check_end_with_error.
    DATA(transitions) = i_process->get_transitions( ).
    IF line_exists( transitions[ errors_allowed = abap_true ] ) "#EC CI_SORTSEQ
       AND has_further_states( transitions ) = abap_true.
      " Ending with an error needs the states START and FINISHED only (&1)
      MESSAGE e029(zprc_process_message) WITH i_class_name INTO DATA(more_states) ##NEEDED.
      r_message = VALUE #( msgid = sy-msgid msgty = sy-msgty msgno = sy-msgno msgv1 = sy-msgv1 ).
    ENDIF.
  ENDMETHOD.


  METHOD has_further_states.
    " Few transitions per process: a sequential read is fine
    LOOP AT i_transitions TRANSPORTING NO FIELDS
         WHERE    start_state <> zif_prc_process=>co_start
               OR (     end_state <> zif_prc_process=>co_start
                    AND end_state <> zif_prc_process=>co_finished ). "#EC CI_SORTSEQ
      r_result = abap_true.
      RETURN.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
