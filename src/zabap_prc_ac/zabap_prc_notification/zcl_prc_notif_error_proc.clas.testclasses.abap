"! The complete error mail per language; the objects come from a test double
CLASS ltc_error_mail DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    CONSTANTS co_process TYPE zprc_process_name VALUE 'TEST_MAIL'.
    CONSTANTS co_mail    TYPE string            VALUE `r@example.com`.

    CLASS-DATA environment TYPE REF TO if_osql_test_environment.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.

    METHODS english                    FOR TESTING.
    METHODS german                     FOR TESTING.
    METHODS other_language_is_english  FOR TESTING.
    METHODS message_in_logon_language  FOR TESTING.
    METHODS free_text_as_stored        FOR TESTING.

    "! Objects with errors, each with a header message
    METHODS insert_objects IMPORTING i_count         TYPE i
                                     i_message_class TYPE symsgid DEFAULT 'SY'
                                     i_number        TYPE symsgno DEFAULT '499'.

    "! Prepare step in the given language; returns the notification
    METHODS prepare IMPORTING i_language            TYPE spras
                    RETURNING VALUE(r_notification) TYPE zcl_prc_notification=>ty_payload-notification.
ENDCLASS.


CLASS ltc_error_mail IMPLEMENTATION.

  METHOD class_setup.
    environment = cl_osql_test_environment=>create(
        i_dependency_list = VALUE #( ( 'ZI_PRC_PROCESSEDOBJECT' ) ( 'ZI_PRC_PROCESSEDMESSAGE' ) ) ).
  ENDMETHOD.


  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.


  METHOD setup.
    environment->clear_doubles( ).
  ENDMETHOD.


  METHOD insert_objects.
    DATA objects  TYPE STANDARD TABLE OF zi_prc_processedobject WITH EMPTY KEY.
    DATA messages TYPE STANDARD TABLE OF zi_prc_processedmessage WITH EMPTY KEY.

    DO i_count TIMES.
      DATA(step) = xco_cp=>uuid( )->value.
      INSERT VALUE #( uuid                      = xco_cp=>uuid( )->value
                      lateststepuuid            = step
                      processname               = co_process
                      mailaddress               = co_mail
                      externalprocessedobjectid = |OBJECT{ sy-index }|
                      state                     = zif_prc_process=>co_start
                      messageseverity           = 'E'
                      messagetext               = 'Stored text' ) INTO TABLE objects.
      INSERT VALUE #( uuid              = xco_cp=>uuid( )->value
                      processedstepuuid = step
                      isheader          = abap_true
                      messageclass      = i_message_class
                      messagenumber     = i_number
                      messageseverity   = 'E'
                      messagetext       = 'Stored text' ) INTO TABLE messages.
    ENDDO.
    environment->insert_test_data( objects ).
    environment->insert_test_data( messages ).
  ENDMETHOD.


  METHOD prepare.
    DATA payload TYPE zcl_prc_notification=>ty_payload.

    DATA(payload_json) = zcl_prc_notification=>payload_to_json( VALUE #( process_name = co_process
                                                                         mail_address = co_mail ) ).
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


  METHOD english.
    insert_objects( zcl_prc_notification=>co_max_rows + 1 ).

    DATA(mail) = prepare( 'E' ).

    cl_abap_unit_assert=>assert_equals( act = mail-subject
                                        exp = `ABAP Processing Center: 51 objects of process TEST_MAIL with errors` ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*<h2>Errors in process TEST_MAIL</h2>*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*of process <strong>TEST_MAIL</strong> could not*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*<th>Last processed</th>*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*... and 1 more.*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*Show all objects with errors*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*<strong>Action required:</strong>*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*Please do not reply.*' ).
  ENDMETHOD.


  METHOD german.
    insert_objects( zcl_prc_notification=>co_max_rows + 1 ).

    DATA(mail) = prepare( 'D' ).

    cl_abap_unit_assert=>assert_equals( act = mail-subject
                                        exp = `ABAP Processing Center: 51 Objekte von Prozess TEST_MAIL mit Fehlern` ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*<h2>Fehler in Prozess TEST_MAIL</h2>*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*von Prozess <strong>TEST_MAIL</strong> konnten*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*<th>Zuletzt verarbeitet</th>*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*... und 1 weitere.*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*Alle Objekte mit Fehlern*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*<strong>Aktion erforderlich:</strong>*' ).
    cl_abap_unit_assert=>assert_char_cp( act = mail-body_html exp = '*Bitte nicht antworten.*' ).
  ENDMETHOD.


  METHOD other_language_is_english.
    insert_objects( 1 ).

    cl_abap_unit_assert=>assert_equals( act = prepare( 'F' ) exp = prepare( 'E' ) ).
  ENDMETHOD.


  METHOD message_in_logon_language.
    " Notification could not be sent, stored in another language than the one of the reader
    insert_objects( i_count         = 1
                    i_message_class = 'ZPRC_NOTIFICATION'
                    i_number        = '006' ).
    MESSAGE e006(zprc_notification) INTO DATA(text).

    DATA(body) = prepare( sy-langu )-body_html.

    cl_abap_unit_assert=>assert_true( xsdbool( body CS |<td>{ text }</td>| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( body CS 'Stored text' ) ).
  ENDMETHOD.


  METHOD free_text_as_stored.
    insert_objects( 1 ).

    cl_abap_unit_assert=>assert_true( xsdbool( prepare( 'D' )-body_html CS '<td>Stored text</td>' ) ).
  ENDMETHOD.
ENDCLASS.
