CLASS ltc_texts DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS every_text_in_both_languages FOR TESTING.
    METHODS german                       FOR TESTING.
    METHODS other_language_is_english    FOR TESTING.
    METHODS logon_language_is_default    FOR TESTING.
    METHODS value_with_placeholder       FOR TESTING.
ENDCLASS.


CLASS ltc_texts IMPLEMENTATION.

  METHOD every_text_in_both_languages.
    DATA(english) = NEW zcl_prc_texts( 'E' ).
    DATA(german)  = NEW zcl_prc_texts( 'D' ).
    DATA(french)  = NEW zcl_prc_texts( 'F' ).
    DATA text_id TYPE zcl_prc_texts=>ty_text_id.

    DO.
      ASSIGN COMPONENT sy-index OF STRUCTURE zcl_prc_texts=>co_text TO FIELD-SYMBOL(<id>).
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
      text_id = <id>.
      cl_abap_unit_assert=>assert_not_initial( act = english->get( text_id ) msg = |English: { text_id }| ).
      cl_abap_unit_assert=>assert_not_initial( act = german->get( text_id ) msg = |German: { text_id }| ).
      cl_abap_unit_assert=>assert_equals( act = french->get( text_id )
                                          exp = english->get( text_id )
                                          msg = |French falls back to English: { text_id }| ).
      " 'Job' is the same word in both languages
      IF text_id <> zcl_prc_texts=>co_text-job.
        cl_abap_unit_assert=>assert_differs( act = german->get( text_id )
                                             exp = english->get( text_id )
                                             msg = |Not translated: { text_id }| ).
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD german.
    cl_abap_unit_assert=>assert_equals(
        act = NEW zcl_prc_texts( 'D' )->get( i_text   = zcl_prc_texts=>co_text-error_subject
                                             i_value1 = `2`
                                             i_value2 = `MY_PROCESS` )
        exp = `ABAP Processing Center: 2 Objekte von Prozess MY_PROCESS mit Fehlern` ).
  ENDMETHOD.


  METHOD other_language_is_english.
    cl_abap_unit_assert=>assert_equals(
        act = NEW zcl_prc_texts( 'F' )->get( i_text   = zcl_prc_texts=>co_text-error_subject
                                             i_value1 = `2`
                                             i_value2 = `MY_PROCESS` )
        exp = `ABAP Processing Center: 2 objects of process MY_PROCESS with errors` ).
  ENDMETHOD.


  METHOD logon_language_is_default.
    cl_abap_unit_assert=>assert_equals(
        act = NEW zcl_prc_texts( )->get( zcl_prc_texts=>co_text-footer )
        exp = NEW zcl_prc_texts( sy-langu )->get( zcl_prc_texts=>co_text-footer ) ).
  ENDMETHOD.


  METHOD value_with_placeholder.
    cl_abap_unit_assert=>assert_equals(
        act = NEW zcl_prc_texts( 'E' )->get( i_text   = zcl_prc_texts=>co_text-run_reason
                                             i_value1 = `Message &2 of &1` )
        exp = `Reason: Message &2 of &1` ).
  ENDMETHOD.
ENDCLASS.
