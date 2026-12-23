CLASS ltc_search_start DEFINITION DEFERRED.
CLASS zcl_prc_dump_finder DEFINITION LOCAL FRIENDS ltc_search_start.

"! Start of the dump search: always a valid time stamp, a minute before the step
CLASS ltc_search_start DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS within_a_minute       FOR TESTING RAISING cx_static_check.
    METHODS last_half_second      FOR TESTING RAISING cx_static_check.
    METHODS last_half_of_hour     FOR TESTING RAISING cx_static_check.
    METHODS last_half_of_day      FOR TESTING RAISING cx_static_check.
    METHODS crosses_hour_and_day  FOR TESTING RAISING cx_static_check.

    METHODS assert_start IMPORTING i_started_at TYPE string
                                   i_expected   TYPE string
                         RAISING   cx_static_check.
ENDCLASS.


CLASS ltc_search_start IMPLEMENTATION.

  METHOD within_a_minute.
    assert_start( i_started_at = `20261223203012.2500000`
                  i_expected   = `20261223202912` ).
    " Last value that rounding would keep
    assert_start( i_started_at = `20261223203059.4999999`
                  i_expected   = `20261223202959` ).
  ENDMETHOD.


  METHOD last_half_second.
    assert_start( i_started_at = `20261223203059.5000000`
                  i_expected   = `20261223202959` ).
    assert_start( i_started_at = `20261223203059.9999999`
                  i_expected   = `20261223202959` ).
  ENDMETHOD.


  METHOD last_half_of_hour.
    assert_start( i_started_at = `20261223205959.7500000`
                  i_expected   = `20261223205859` ).
  ENDMETHOD.


  METHOD last_half_of_day.
    assert_start( i_started_at = `20261223235959.7500000`
                  i_expected   = `20261223235859` ).
  ENDMETHOD.


  METHOD crosses_hour_and_day.
    " First minute of the hour and of the year: the search starts in the one before
    assert_start( i_started_at = `20261223200059.7500000`
                  i_expected   = `20261223195959` ).
    assert_start( i_started_at = `20270101000059.7500000`
                  i_expected   = `20261231235959` ).
  ENDMETHOD.


  METHOD assert_start.
    cl_abap_unit_assert=>assert_equals( act = NEW zcl_prc_dump_finder( )->search_start( CONV #( i_started_at ) )
                                        exp = CONV timestamp( i_expected )
                                        msg = `Start of the search for ` && i_started_at ).
  ENDMETHOD.
ENDCLASS.
