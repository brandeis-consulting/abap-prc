CLASS ltcl_timestamp_text DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS without_fractions     FOR TESTING.
    METHODS initial_is_empty      FOR TESTING.
    METHODS id_of_run_not_started FOR TESTING.
ENDCLASS.


CLASS ltcl_timestamp_text IMPLEMENTATION.

  METHOD without_fractions.
    cl_abap_unit_assert=>assert_equals(
        act = zcl_prc_notification=>timestamp_text( CONV #( '20261223092356.7241980' ) )
        exp = `2026-12-23T09:23:56 UTC` ).
  ENDMETHOD.


  METHOD initial_is_empty.
    cl_abap_unit_assert=>assert_initial( zcl_prc_notification=>timestamp_text( VALUE #( ) ) ).
  ENDMETHOD.


  METHOD id_of_run_not_started.
    DATA(objects) = zcl_prc_notif_run_proc=>create_notification( i_run_uuid         = VALUE #( )
                                                                 i_application_name = 'MY_APPLICATION'
                                                                 i_job_start        = VALUE #( ) ).

    cl_abap_unit_assert=>assert_equals( act = objects[ 1 ]-processedObject
                                        exp = 'MY_APPLICATION' ).
  ENDMETHOD.

ENDCLASS.
