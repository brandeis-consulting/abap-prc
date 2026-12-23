"! Standard ABAP statements that end the SAP LUW, and those that only commit the database
CLASS ltc_watch DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    DATA watch TYPE REF TO zif_prc_commit_watch.

    METHODS setup.
    METHODS teardown.

    METHODS no_commit               FOR TESTING.
    METHODS commit_work             FOR TESTING.
    METHODS commit_work_and_wait    FOR TESTING.
    METHODS bapi_transaction_commit FOR TESTING.
    METHODS two_commits             FOR TESTING.
    METHODS rollback_only           FOR TESTING.
    METHODS commit_then_rollback    FOR TESTING.
    METHODS outside_of_the_window   FOR TESTING.
    METHODS start_again             FOR TESTING.
    METHODS database_commits        FOR TESTING.
ENDCLASS.


CLASS ltc_watch IMPLEMENTATION.

  METHOD setup.
    " Created like in the engine
    watch = zcl_prc_step_factory=>create_commit_watch( ).
    cl_abap_unit_assert=>assert_bound( act = watch
                                       msg = 'Implementation not found' ).
  ENDMETHOD.


  METHOD teardown.
    watch->stop( ).
  ENDMETHOD.


  METHOD no_commit.
    watch->start( ).
    cl_abap_unit_assert=>assert_false( act = watch->stop( )
                                       msg = 'No commit' ).
  ENDMETHOD.


  METHOD commit_work.
    watch->start( ).
    COMMIT WORK.
    cl_abap_unit_assert=>assert_true( act = watch->stop( )
                                      msg = 'COMMIT WORK' ).
  ENDMETHOD.


  METHOD commit_work_and_wait.
    watch->start( ).
    COMMIT WORK AND WAIT.
    cl_abap_unit_assert=>assert_true( act = watch->stop( )
                                      msg = 'COMMIT WORK AND WAIT' ).
  ENDMETHOD.


  METHOD bapi_transaction_commit.
    watch->start( ).
    CALL FUNCTION 'BAPI_TRANSACTION_COMMIT' EXPORTING wait = abap_true.
    cl_abap_unit_assert=>assert_true( act = watch->stop( )
                                      msg = 'BAPI_TRANSACTION_COMMIT' ).
  ENDMETHOD.


  METHOD two_commits.
    watch->start( ).
    COMMIT WORK.
    COMMIT WORK.
    cl_abap_unit_assert=>assert_true( act = watch->stop( )
                                      msg = 'Two commits' ).
  ENDMETHOD.


  METHOD rollback_only.
    watch->start( ).
    ROLLBACK WORK.
    cl_abap_unit_assert=>assert_false( act = watch->stop( )
                                       msg = 'A rollback is no commit' ).
  ENDMETHOD.


  METHOD commit_then_rollback.
    watch->start( ).
    COMMIT WORK.
    ROLLBACK WORK.
    cl_abap_unit_assert=>assert_true( act = watch->stop( )
                                      msg = 'The rollback does not undo the commit' ).
  ENDMETHOD.


  METHOD outside_of_the_window.
    " Commits of the engine before and after the transition
    COMMIT WORK.
    watch->start( ).
    cl_abap_unit_assert=>assert_false( act = watch->stop( )
                                       msg = 'Commit before START' ).
    COMMIT WORK.
    cl_abap_unit_assert=>assert_false( act = watch->stop( )
                                       msg = 'Commit after STOP' ).
  ENDMETHOD.


  METHOD start_again.
    watch->start( ).
    COMMIT WORK.
    watch->stop( ).
    watch->start( ).
    cl_abap_unit_assert=>assert_false( act = watch->stop( )
                                       msg = 'Result of the first use' ).
  ENDMETHOD.


  METHOD database_commits.
    " Known limit: they do not end the SAP LUW
    watch->start( ).
    CALL FUNCTION 'DB_COMMIT'.
    WAIT UP TO 1 SECONDS.
    CALL FUNCTION 'RFC_PING' DESTINATION 'NONE' EXCEPTIONS OTHERS = 1 ##FM_SUBRC_OK.
    cl_abap_unit_assert=>assert_false( act = watch->stop( )
                                       msg = 'No end of the SAP LUW' ).
  ENDMETHOD.

ENDCLASS.
