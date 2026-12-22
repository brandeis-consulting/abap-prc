CLASS ltc_result_message DEFINITION DEFERRED.
CLASS zcl_prc_cleanup_job DEFINITION LOCAL FRIENDS ltc_result_message.

"! The numbers in the job log; the clean-up itself: ZCL_PRC_TEST_CLEANUP
CLASS ltc_result_message DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS deleted   FOR TESTING.
    METHODS simulated FOR TESTING.

    METHODS message IMPORTING i_simulate       TYPE abap_bool
                    RETURNING VALUE(r_message) TYPE symsg.
ENDCLASS.


CLASS ltc_result_message IMPLEMENTATION.

  METHOD message.
    r_message = NEW zcl_prc_cleanup_job( )->_result_message( i_days     = 28
                                                             i_simulate = i_simulate
                                                             i_result   = VALUE #( objects = 5 runs = 2 ) ).
    cl_abap_unit_assert=>assert_equals( act = r_message-msgid exp = 'ZPRC_RUN' ).
    cl_abap_unit_assert=>assert_not_initial( act = r_message-msgv1 msg = 'Date of the retention period' ).
    cl_abap_unit_assert=>assert_equals( act = r_message-msgv2 exp = '28' ).
    cl_abap_unit_assert=>assert_equals( act = r_message-msgv3 exp = '5' ).
    cl_abap_unit_assert=>assert_equals( act = r_message-msgv4 exp = '2' ).
  ENDMETHOD.


  METHOD deleted.
    cl_abap_unit_assert=>assert_equals( act = message( abap_false )-msgno exp = '018' ).
  ENDMETHOD.


  METHOD simulated.
    cl_abap_unit_assert=>assert_equals( act = message( abap_true )-msgno exp = '019' ).
  ENDMETHOD.

ENDCLASS.
