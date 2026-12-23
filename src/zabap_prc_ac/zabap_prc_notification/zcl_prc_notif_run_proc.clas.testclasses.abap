"! The complete run mail per language; run and user come from a test double
CLASS ltc_run_mail DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    CONSTANTS co_user      TYPE syuname VALUE 'PRC_TEST_USR'.
    CONSTANTS co_person_id TYPE c LENGTH 10 VALUE '9999999911'.
    CONSTANTS co_addr_id   TYPE c LENGTH 10 VALUE '9999999912'.

    CLASS-DATA environment TYPE REF TO if_osql_test_environment.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.

    METHODS successful_english        FOR TESTING.
    METHODS successful_german         FOR TESTING.
    METHODS with_errors               FOR TESTING.
    METHODS aborted_simulation        FOR TESTING.
    METHODS other_language_is_english FOR TESTING.

    "! Prepare step for the run in the given language; returns the notification
    METHODS prepare IMPORTING i_run                 TYPE zi_prc_run
                              i_language            TYPE spras
                    RETURNING VALUE(r_notification) TYPE zcl_prc_notification=>ty_payload-notification.
ENDCLASS.


CLASS ltc_run_mail IMPLEMENTATION.

  METHOD class_setup.
    environment = cl_osql_test_environment=>create(
        i_dependency_list = VALUE #( ( 'ZI_PRC_RUN' ) ( 'I_USER' ) ( 'I_ADDRCURDEFAULTEMAILADDRESS' ) ) ).
  ENDMETHOD.


  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.


  METHOD setup.
    DATA users TYPE STANDARD TABLE OF i_user WITH EMPTY KEY.
    DATA mails TYPE STANDARD TABLE OF i_addrcurdefaultemailaddress WITH EMPTY KEY.

    environment->clear_doubles( ).
    users = VALUE #( ( userid = co_user addresspersonid = co_person_id addressid = co_addr_id ) ).
    mails = VALUE #( ( addressid = co_addr_id addresspersonid = co_person_id emailaddress = 'r@example.com' ) ).
    environment->insert_test_data( users ).
    environment->insert_test_data( mails ).
  ENDMETHOD.


  METHOD prepare.
    DATA runs    TYPE STANDARD TABLE OF zi_prc_run WITH EMPTY KEY.
    DATA payload TYPE zcl_prc_notification=>ty_payload.

    DATA(run) = i_run.
    run-uuid            = xco_cp=>uuid( )->value.
    run-applicationname = 'MY_APP'.
    run-createdby       = co_user.
    runs = VALUE #( ( run ) ).
    environment->insert_test_data( runs ).

    DATA(payload_json) = zcl_prc_notification=>payload_to_json( VALUE #( run_uuid = run-uuid ) ).
    DATA(transition) = CAST zif_prc_transition_handler( NEW lcl_prepare( i_language ) ).
    transition->initialize( i_process_name              = 'TEST'
                            i_processed_object_ext_id   = 'TEST'
                            i_processed_object_ext_uuid = VALUE #( )
                            i_message_handler           = zcl_prc_msg_handler_for_test=>create( ) ).
    TRY.
        transition->perform_transition( EXPORTING i_start_state  = zif_prc_process=>co_start
                                        CHANGING  c_payload_json = payload_json ).
      CATCH zcx_prc_unit_of_work_failed INTO DATA(error).
        cl_abap_unit_assert=>fail( msg = |Prepare failed: { error->get_text( ) }| ).
    ENDTRY.
    zcl_prc_notification=>payload_from_json( EXPORTING i_json    = payload_json
                                             IMPORTING e_payload = payload ).
    r_notification = payload-notification.
  ENDMETHOD.


  METHOD successful_english.
    DATA(mail) = prepare( i_run      = VALUE #( executionstatus = zif_prc_run=>co_execution_status-finished )
                          i_language = 'E' ).

    cl_abap_unit_assert=>assert_equals( act = mail-subject
                                        exp = `ABAP Processing Center: run of MY_APP completed successfully` ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html
                                         exp = '*application <strong>MY_APP</strong> completed successfully.*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*<th>Started</th><th>Ended</th>*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*Show the run in the Processing Center*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*Please do not reply.*' ).
  ENDMETHOD.


  METHOD successful_german.
    DATA(mail) = prepare( i_run      = VALUE #( executionstatus = zif_prc_run=>co_execution_status-finished )
                          i_language = 'D' ).

    cl_abap_unit_assert=>assert_equals( act = mail-subject
                                        exp = `ABAP Processing Center: Lauf von MY_APP wurde erfolgreich beendet` ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html
                                         exp = '*Anwendung <strong>MY_APP</strong> wurde erfolgreich beendet.*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*<th>Gestartet</th><th>Beendet</th>*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*Lauf im Processing Center anzeigen*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*Bitte nicht antworten.*' ).
  ENDMETHOD.


  METHOD with_errors.
    DATA(run) = VALUE zi_prc_run( executionstatus = zif_prc_run=>co_execution_status-finished
                                  numberoferrors  = 1 ).

    cl_abap_unit_assert=>assert_char_cp( act = prepare( i_run = run i_language = 'E' )-subject
                                         exp = '*MY_APP completed with errors' ).
    cl_abap_unit_assert=>assert_char_cp( act = prepare( i_run = run i_language = 'D' )-subject
                                         exp = '*MY_APP wurde mit Fehlern beendet' ).
  ENDMETHOD.


  METHOD aborted_simulation.
    DATA(mail) = prepare( i_run      = VALUE #( executionstatus = zif_prc_run=>co_execution_status-aborted
                                                simulation      = abap_true
                                                messagetext     = 'Cause & effect' )
                          i_language = 'D' ).

    cl_abap_unit_assert=>assert_equals(
        act = mail-subject
        exp = `[SIMULATION] ABAP Processing Center: Lauf von MY_APP wurde abgebrochen` ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*<p>Grund: Cause &amp; effect</p>*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*Es wurde nichts gespeichert.*' ).
  ENDMETHOD.


  METHOD other_language_is_english.
    " Without link: the mails of two runs differ in the UUID
    DATA(run) = VALUE zi_prc_run( executionstatus = zif_prc_run=>co_execution_status-aborted
                                  simulation      = abap_true ).

    cl_abap_unit_assert=>assert_equals( act = prepare( i_run = run i_language = 'F' )-subject
                                        exp = prepare( i_run = run i_language = 'E' )-subject ).
    cl_abap_unit_assert=>assert_char_cp( act = prepare( i_run = run i_language = 'F' )-body_html
                                         exp = '*Please do not reply.*' ).
  ENDMETHOD.
ENDCLASS.
