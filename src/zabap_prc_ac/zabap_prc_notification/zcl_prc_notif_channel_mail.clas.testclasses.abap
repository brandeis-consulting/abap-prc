"! Sender of the mail: default mail address of a user, read from I_User and
"! I_AddrCurDefaultEmailAddress (SQL test doubles)
CLASS ltc_sender DEFINITION FINAL FOR TESTING
  DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CONSTANTS co_user      TYPE syuname VALUE 'ZPRC_MAIL_USER'.
    CONSTANTS co_person_id TYPE c LENGTH 10 VALUE '9000000001'.
    CONSTANTS co_addr_id   TYPE c LENGTH 10 VALUE '9000000002'.

    CLASS-DATA environment TYPE REF TO if_osql_test_environment.
    DATA cut TYPE REF TO zcl_prc_notif_channel_mail.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.

    METHODS address_of_user     FOR TESTING.
    METHODS no_address_is_empty FOR TESTING.
    METHODS unknown_user        FOR TESTING.
ENDCLASS.


CLASS zcl_prc_notif_channel_mail DEFINITION LOCAL FRIENDS ltc_sender.


CLASS ltc_sender IMPLEMENTATION.
  METHOD class_setup.
    environment = cl_osql_test_environment=>create(
        i_dependency_list = VALUE #( ( 'I_USER' ) ( 'I_ADDRCURDEFAULTEMAILADDRESS' ) ) ).
  ENDMETHOD.

  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.

  METHOD setup.
    DATA users TYPE STANDARD TABLE OF i_user WITH EMPTY KEY.
    environment->clear_doubles( ).
    users = VALUE #( ( userid = co_user addresspersonid = co_person_id addressid = co_addr_id ) ).
    environment->insert_test_data( users ).
    cut = NEW #( ).
  ENDMETHOD.

  METHOD address_of_user.
    DATA addresses TYPE STANDARD TABLE OF i_addrcurdefaultemailaddress WITH EMPTY KEY.
    addresses = VALUE #( ( addresspersonid = co_person_id addressid = co_addr_id
                           emailaddress    = 'job.user@example.com' ) ).
    environment->insert_test_data( addresses ).

    cl_abap_unit_assert=>assert_equals( act = cut->_mail_address_of( co_user )
                                        exp = `job.user@example.com`
                                        msg = 'The sender is the default mail address of the user' ).
  ENDMETHOD.

  METHOD no_address_is_empty.
    cl_abap_unit_assert=>assert_initial( act = cut->_mail_address_of( co_user )
                                         msg = 'Without a mail address the sender stays empty' ).
  ENDMETHOD.

  METHOD unknown_user.
    cl_abap_unit_assert=>assert_initial( act = cut->_mail_address_of( 'ZPRC_NO_USER' )
                                         msg = 'An unknown user has no sender address' ).
  ENDMETHOD.
ENDCLASS.
