"! <p class="shorttext synchronized">ABAP-PRC: Step layer 3 - write result</p>
"!
"! Decides what is persisted after a successful transition: new state, payload,
"! retry reset, the step, all messages of the handler and the step header.
"! Writes within the running LUW, the commit is the next layer.
"!
"! The step header is chosen here, where success is known (the save
"! simulation passed), by ZCL_PRC_STEP_HEADER=>FOR_SUCCESS. It is handed to the
"! step writer only, not to the message handler: it reaches the persistence
"! with the commit of the step. If the commit fails, it is rolled back with
"! the step and does not show up among the messages of the failed step.
"!
"! <h2>Findings</h2>
"! An error in the handler without a failure is a finding (I_FAIL_STEP =
"! ABAP_FALSE) - every other way of adding an error raises. A transition with
"! findings has to end in its start state (X -> X), otherwise the step fails
"! with ZPRC_PROCESS_MESSAGE/024 (HAS_FINDINGS, also used by
"! ZCL_PRC_TRANSITION_HANDLR_TEST). The step is written with the end state and
"! payload of the transition, the last error as header
"! (ZCL_PRC_STEP_HEADER=>FOR_FINDINGS) and the next retry data, and committed
"! with all changes of the transition. The retry data stop the step loop -
"! X -> X would run endlessly otherwise - and keep the object erroneous until
"! it is resumed.
"!
"! <h2>Simulation</h2>
"! In a simulation run (Simulation = X) the changes of the transition are
"! rolled back (ROLLBACK ENTITIES, ROLLBACK WORK) before the step is written:
"! the commit of the next layer saves the step only. The PRC persistence is
"! written directly, not through the RAP buffer or the update task, so the
"! step is not affected by the rollback. Findings end the object in FINISHED
"! (ZCL_PRC_STEP_WRITER->WITH_NEXT_RETRY).
"!
"! <h2>End with an error</h2>
"! A transition declared with ERRORS_ALLOWED
"! (ZIF_PRC_PROCESS=>TY_TRANSITION) may end in FINISHED with findings. It is
"! treated like a simulation: the changes are rolled back, the step is saved
"! with the last error as header, the object is FINISHED without retry data.
"! Its last message is the information ZPRC_PROCESS_MESSAGE/030, so nobody takes
"! the messages about the changes for saved ones. In a simulation 028 says it.
CLASS zcl_prc_step_3_result DEFINITION PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_prc_processing_step.

    METHODS constructor IMPORTING i_inner       TYPE REF TO zif_prc_processing_step
                                  i_step_writer TYPE REF TO zcl_prc_step_writer.

    "! Whether a transition that did not fail ended with findings. The one place
    "! of this rule, used by this layer and by ZCL_PRC_TRANSITION_HANDLR_TEST.
    "! Findings with another end state than the start state: the object ends with
    "! an error, the changes of the transition are not saved.
    "!
    "! @parameter i_class_name                | Class of the process.
    "! @parameter i_start_state               | Start state of the transition.
    "! @parameter i_end_state                 | End state of the transition.
    "! @parameter i_message_handler           | Handler of the step.
    "! @parameter r_has_findings              | ABAP_TRUE if the handler contains an error.
    "! @raising   zcx_prc_unit_of_work_failed | Findings, but neither back to the start state nor
    "!                                          a transition that may end with an error (024).
    CLASS-METHODS has_findings IMPORTING i_class_name          TYPE zprc_process_impl_class
                                         i_start_state         TYPE zif_prc_process=>ty_state
                                         i_end_state           TYPE zif_prc_process=>ty_state
                                         i_message_handler     TYPE REF TO zif_prc_message_handler
                               RETURNING VALUE(r_has_findings) TYPE abap_bool
                               RAISING   zcx_prc_unit_of_work_failed.

  PROTECTED SECTION.
  PRIVATE SECTION.
    DATA mo_inner       TYPE REF TO zif_prc_processing_step.
    DATA mo_step_writer TYPE REF TO zcl_prc_step_writer.

    "! Whether the process declares the transition with ERRORS_ALLOWED.
    CLASS-METHODS errors_allowed IMPORTING i_class_name    TYPE zprc_process_impl_class
                                               i_start_state   TYPE zif_prc_process=>ty_state
                                               i_end_state     TYPE zif_prc_process=>ty_state
                                     RETURNING VALUE(r_result) TYPE abap_bool.
ENDCLASS.



CLASS zcl_prc_step_3_result IMPLEMENTATION.

  METHOD constructor.
    mo_inner       = i_inner.
    mo_step_writer = i_step_writer.
  ENDMETHOD.


  METHOD has_findings.
    " The transition did not fail, so its errors are findings
    r_has_findings = i_message_handler->has_errors( ).

    " Only a transition back to its start state may end with findings, or one that is
    " declared to end with an error
    IF     r_has_findings = abap_true
       AND i_end_state   <> i_start_state
       AND errors_allowed( i_class_name  = i_class_name
                               i_start_state = i_start_state
                               i_end_state   = i_end_state ) = abap_false.
      MESSAGE e024(zprc_process_message) WITH i_start_state i_end_state
              INTO DATA(wrong_end_state) ##NEEDED.
      i_message_handler->add_message_from_sy( ).
    ENDIF.
  ENDMETHOD.


  METHOD errors_allowed.
    " The step has loaded the class already, so it is bound
    DATA(process) = zcl_prc_process_loader=>get_process( i_class_name ).
    IF process IS NOT BOUND.
      RETURN.
    ENDIF.
    DATA(transitions) = process->get_transitions( ).
    r_result = VALUE #( transitions[ start_state = i_start_state
                                     end_state   = i_end_state ]-errors_allowed OPTIONAL ).
  ENDMETHOD.


  METHOD zif_prc_processing_step~execute.
    r_state = mo_inner->execute( EXPORTING i_state           = i_state
                                           i_message_handler = i_message_handler
                                 IMPORTING e_transition      = e_transition ).

    DATA(findings) = has_findings( i_class_name      = i_state-FactoryClassName
                                   i_start_state     = i_state-State
                                   i_end_state       = r_state-State
                                   i_message_handler = i_message_handler ).

    DATA(ends_with_error) = xsdbool( findings = abap_true AND r_state-State <> i_state-State ).

    " Simulation or end with an error: only the step is saved, never the changes of the transition
    IF i_state-Simulation = abap_true OR ends_with_error = abap_true.
      ROLLBACK ENTITIES.
      ROLLBACK WORK.
    ENDIF.

    IF ends_with_error = abap_true AND i_state-Simulation = abap_false.
      " Changes of this step were rolled back
      MESSAGE i030(zprc_process_message) INTO DATA(rolled_back) ##NEEDED.
      i_message_handler->add_message_from_sy( ).
    ENDIF.

    IF findings = abap_true.
      r_state = mo_step_writer->write( i_start_state     = i_state-State
                                       i_state           = mo_step_writer->with_next_retry( r_state )
                                       i_header          = zcl_prc_step_header=>for_findings( i_message_handler )
                                       i_message_handler = i_message_handler ).
      RETURN.
    ENDIF.

    DATA(header) = zcl_prc_step_header=>for_success( i_transition      = e_transition
                                                     i_message_handler = i_message_handler ).

    r_state = mo_step_writer->write( i_start_state     = i_state-State
                                     i_state           = VALUE #( BASE r_state
                                                                  RetryCount    = 0
                                                                  RetryDateTime = 0 )
                                     i_header          = header
                                     i_message_handler = i_message_handler ).
  ENDMETHOD.

ENDCLASS.
