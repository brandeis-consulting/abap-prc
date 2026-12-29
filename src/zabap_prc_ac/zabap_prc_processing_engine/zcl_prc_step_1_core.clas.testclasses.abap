"! A process class that cannot be created: the message names the reason
CLASS ltc_create_process DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    METHODS not_released_names_c1 FOR TESTING.
    METHODS unknown_names_reason  FOR TESTING.

    METHODS assert_fails_with IMPORTING i_class_name TYPE zprc_process_impl_class
                                        i_msgno      TYPE symsgno.
ENDCLASS.


CLASS ltc_create_process IMPLEMENTATION.

  METHOD not_released_names_c1.
    " An existing class that may not be used from ABAP Cloud
    assert_fails_with( i_class_name = 'CL_GUI_FRONTEND_SERVICES' i_msgno = '035' ).
  ENDMETHOD.


  METHOD unknown_names_reason.
    assert_fails_with( i_class_name = 'ZCL_PRC_DOES_NOT_EXIST' i_msgno = '021' ).
  ENDMETHOD.


  METHOD assert_fails_with.
    " The step fails before it uses the message handler
    DATA message_handler TYPE REF TO zif_prc_message_handler.
    DATA(step) = CAST zif_prc_processing_step( NEW zcl_prc_step_1_core( ) ).
    TRY.
        step->execute( i_state           = VALUE #( FactoryClassName = i_class_name
                                                    State            = zif_prc_process=>co_start )
                       i_message_handler = message_handler ).
        cl_abap_unit_assert=>fail( 'The step must fail' ).
      CATCH zcx_prc_process_definition INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgid exp = 'ZPRC_PROCESS_MESSAGE' ).
        cl_abap_unit_assert=>assert_equals( act = error->if_t100_message~t100key-msgno exp = i_msgno ).
        cl_abap_unit_assert=>assert_true( act = xsdbool( error->get_text( ) CS i_class_name )
                                          msg = 'The message names the class' ).
      CATCH zcx_prc_unit_of_work_failed cx_abap_lock_failure.
        cl_abap_unit_assert=>fail( 'A violated process definition, no failed transition' ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
