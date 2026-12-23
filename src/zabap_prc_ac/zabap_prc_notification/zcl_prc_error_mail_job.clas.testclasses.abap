" Further tests of this job: ZCL_PRC_TEST_ERROR_MAIL_JOB, ZCL_PRC_TEST_NOTIF_SEND (repository abap-prc-test)

"! Parameter names in the job app: translated texts in the logon language
CLASS ltc_parameter_texts DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS logon_language FOR TESTING.
ENDCLASS.


CLASS ltc_parameter_texts IMPLEMENTATION.
  METHOD logon_language.
    DATA(texts) = NEW zcl_prc_texts( ).

    CAST if_apj_dt_exec_object( NEW zcl_prc_error_mail_job( ) )->get_parameters(
      IMPORTING et_parameter_def = DATA(parameters) ).

    cl_abap_unit_assert=>assert_equals(
        act = VALUE string_table( FOR parameter IN parameters ( CONV #( parameter-param_text ) ) )
        exp = VALUE string_table( ( texts->get( zcl_prc_texts=>co_text-process_name ) ) ) ).
  ENDMETHOD.
ENDCLASS.
