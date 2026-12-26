"! ZCL_PRC_MESSAGE_MAPPER, FROM_TEXT: the message SY 499 reads like the original text
CLASS ltc_from_text DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS cut_between_words         FOR TESTING.
    METHODS empty_text                FOR TESTING.
    METHODS exactly_one_variable      FOR TESTING.
    METHODS space_behind_variable     FOR TESTING.
    METHODS word_longer_than_variable FOR TESTING.
    METHODS several_spaces            FOR TESTING.
    METHODS full_length_is_kept       FOR TESTING.
    METHODS longer_text_is_truncated  FOR TESTING.

    "! Text of the message as the apps show it
    METHODS message_text IMPORTING i_message     TYPE symsg
                         RETURNING VALUE(r_text) TYPE string.
ENDCLASS.


CLASS ltc_from_text IMPLEMENTATION.

  METHOD cut_between_words.
    DATA(text) = |An exception with the type CX_SY_ZERODIVIDE was raised, but was not | &&
                 |handled locally or declared in a RAISING clause.|.
    DATA(message) = zcl_prc_message_mapper=>from_text( text  = text
                                                       msgty = 'E' ).
    cl_abap_unit_assert=>assert_equals( act = message
                                        exp = VALUE symsg(
                                            msgty = 'E'
                                            msgid = 'SY'
                                            msgno = '499'
                                            msgv1 = 'An exception with the type CX_SY_ZERODIVIDE was'
                                            msgv2 = 'raised, but was not handled locally or declared in'
                                            msgv3 = 'a RAISING clause.' ) ).
    cl_abap_unit_assert=>assert_equals( act = message_text( message )
                                        exp = text ).
  ENDMETHOD.


  METHOD empty_text.
    DATA(empty) = VALUE symsg( msgty = 'I' msgid = 'SY' msgno = '499' ).
    cl_abap_unit_assert=>assert_equals( act = zcl_prc_message_mapper=>from_text( text  = ``
                                                                                 msgty = 'I' )
                                        exp = empty ).
    cl_abap_unit_assert=>assert_equals( act = zcl_prc_message_mapper=>from_text( text  = repeat( val = ` `
                                                                                                 occ = 60 )
                                                                                 msgty = 'I' )
                                        exp = empty ).
  ENDMETHOD.


  METHOD exactly_one_variable.
    DATA(text) = |{ repeat( val = 'a' occ = 45 ) } bcde|.
    DATA(message) = zcl_prc_message_mapper=>from_text( text  = text
                                                       msgty = 'E' ).
    cl_abap_unit_assert=>assert_equals( act = strlen( text ) exp = 50 ).
    cl_abap_unit_assert=>assert_equals( act = message-msgv1 exp = text ).
    cl_abap_unit_assert=>assert_initial( message-msgv2 ).
  ENDMETHOD.


  METHOD space_behind_variable.
    " The word ends with the variable
    DATA(word) = repeat( val = 'a' occ = 50 ).
    DATA(message) = zcl_prc_message_mapper=>from_text( text  = |{ word } next|
                                                       msgty = 'E' ).
    cl_abap_unit_assert=>assert_equals( act = message-msgv1 exp = word ).
    cl_abap_unit_assert=>assert_equals( act = message-msgv2 exp = 'next' ).
  ENDMETHOD.


  METHOD word_longer_than_variable.
    DATA(message) = zcl_prc_message_mapper=>from_text( text  = |See { repeat( val = 'a' occ = 60 ) } end|
                                                       msgty = 'E' ).
    cl_abap_unit_assert=>assert_equals( act = message-msgv1 exp = 'See' ).
    cl_abap_unit_assert=>assert_equals( act = message-msgv2 exp = repeat( val = 'a' occ = 50 ) ).
    cl_abap_unit_assert=>assert_equals( act = message-msgv3 exp = |{ repeat( val = 'a' occ = 10 ) } end| ).
    cl_abap_unit_assert=>assert_initial( message-msgv4 ).
  ENDMETHOD.


  METHOD several_spaces.
    " No variable starts with a space; spaces inside a variable stay
    DATA(first) = |a  { repeat( val = 'b' occ = 42 ) }|.
    DATA(message) = zcl_prc_message_mapper=>from_text( text  = |  { first }        next|
                                                       msgty = 'E' ).
    cl_abap_unit_assert=>assert_equals( act = message-msgv1 exp = first ).
    cl_abap_unit_assert=>assert_equals( act = message-msgv2 exp = 'next' ).
  ENDMETHOD.


  METHOD full_length_is_kept.
    " 200 characters: words are cut where the text would otherwise not fit
    DATA(text) = substring( val = repeat( val = `123456 `
                                          occ = 30 )
                            len = 200 ).
    DATA(message) = zcl_prc_message_mapper=>from_text( text  = text
                                                       msgty = 'E' ).
    DATA(kept) = |{ message-msgv1 }{ message-msgv2 }{ message-msgv3 }{ message-msgv4 }|.
    cl_abap_unit_assert=>assert_equals( act = condense( val = kept from = ` ` to = `` )
                                        exp = condense( val = text from = ` ` to = `` ) ).
  ENDMETHOD.


  METHOD longer_text_is_truncated.
    DATA(message) = zcl_prc_message_mapper=>from_text( text  = repeat( val = 'a'
                                                                       occ = 260 )
                                                       msgty = 'E' ).
    DATA(variable) = repeat( val = 'a' occ = 50 ).
    cl_abap_unit_assert=>assert_equals( act = message
                                        exp = VALUE symsg( msgty = 'E' msgid = 'SY' msgno = '499'
                                                           msgv1 = variable msgv2 = variable
                                                           msgv3 = variable msgv4 = variable ) ).
  ENDMETHOD.


  METHOD message_text.
    MESSAGE ID i_message-msgid TYPE 'S' NUMBER i_message-msgno
            WITH i_message-msgv1 i_message-msgv2 i_message-msgv3 i_message-msgv4
            INTO r_text.
  ENDMETHOD.

ENDCLASS.
