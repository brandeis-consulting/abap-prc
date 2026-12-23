"! <p class="shorttext synchronized">ABAP-PRC: Detects a commit in a transition</p>
"!
"! Standard ABAP, released (C1), created dynamically by the processing engine
"! via ZIF_PRC_COMMIT_WATCH=>CO_IMPLEMENTATION.
"!
"! CL_SYSTEM_TRANSACTION_STATE raises TRANSACTION_FINISHED at the end of every
"! SAP LUW of the session. The handler is registered between START and STOP
"! only, so the commits of the engine itself are never counted.
CLASS zcl_prc_commit_watch DEFINITION PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_prc_commit_watch.

  PROTECTED SECTION.
  PRIVATE SECTION.
    DATA committed TYPE abap_bool.

    METHODS on_transaction_finished FOR EVENT transaction_finished OF cl_system_transaction_state
      IMPORTING kind.
ENDCLASS.



CLASS zcl_prc_commit_watch IMPLEMENTATION.

  METHOD zif_prc_commit_watch~start.
    committed = abap_false.
    SET HANDLER on_transaction_finished ACTIVATION abap_true.
  ENDMETHOD.


  METHOD zif_prc_commit_watch~stop.
    SET HANDLER on_transaction_finished ACTIVATION abap_false.
    r_committed = committed.
  ENDMETHOD.


  METHOD on_transaction_finished.
    " Also raised for ROLLBACK WORK
    IF kind = cl_system_transaction_state=>commit_work.
      committed = abap_true.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
