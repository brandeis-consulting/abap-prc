CLASS ltc_result_message DEFINITION DEFERRED.
CLASS ltc_check_days DEFINITION DEFERRED.
CLASS zcl_prc_cleanup_job DEFINITION LOCAL FRIENDS ltc_result_message ltc_check_days.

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


"! The shortest retention period is one day
CLASS ltc_check_days DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS zero_rejected     FOR TESTING.
    METHODS negative_rejected FOR TESTING.
    METHODS one_day_accepted  FOR TESTING.
ENDCLASS.


CLASS ltc_check_days IMPLEMENTATION.

  METHOD zero_rejected.
    cl_abap_unit_assert=>assert_equals( act = NEW zcl_prc_cleanup_job( )->_check_days( 0 )
                                        exp = VALUE symsg( msgid = 'ZPRC_RUN' msgno = '020' msgv1 = '0' ) ).
  ENDMETHOD.


  METHOD negative_rejected.
    cl_abap_unit_assert=>assert_equals( act = NEW zcl_prc_cleanup_job( )->_check_days( -5 )
                                        exp = VALUE symsg( msgid = 'ZPRC_RUN' msgno = '020' msgv1 = '-5' ) ).
  ENDMETHOD.


  METHOD one_day_accepted.
    cl_abap_unit_assert=>assert_initial( NEW zcl_prc_cleanup_job( )->_check_days( 1 ) ).
  ENDMETHOD.

ENDCLASS.


"! Parameter names in the job app: translated texts in the logon language
CLASS ltc_parameter_texts DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS logon_language FOR TESTING.
ENDCLASS.


CLASS ltc_parameter_texts IMPLEMENTATION.
  METHOD logon_language.
    DATA(texts) = NEW zcl_prc_texts( ).

    CAST if_apj_dt_exec_object( NEW zcl_prc_cleanup_job( ) )->get_parameters(
      IMPORTING et_parameter_def = DATA(parameters) ).

    cl_abap_unit_assert=>assert_equals(
        act = VALUE string_table( FOR parameter IN parameters ( CONV #( parameter-param_text ) ) )
        exp = VALUE string_table( ( texts->get( zcl_prc_texts=>co_text-retention_days ) )
                                  ( texts->get( zcl_prc_texts=>co_text-simulate ) )
                                  ( texts->get( zcl_prc_texts=>co_text-process_name ) ) ) ).
  ENDMETHOD.
ENDCLASS.
