"! Operators of an app as operators of a range table
CLASS ltc_select_options DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS ends_with          FOR TESTING.
    METHODS starts_with        FOR TESTING.
    METHODS contains           FOR TESTING.
    METHODS not_contains       FOR TESTING.
    METHODS wildcard_in_value  FOR TESTING.
    METHODS range_unchanged    FOR TESTING.
    METHODS unknown_operator   FOR TESTING.
    METHODS empty_selection    FOR TESTING.

    METHODS assert_range IMPORTING i_operator TYPE string
                                   i_low      TYPE string DEFAULT `Wert`
                                   i_high     TYPE string OPTIONAL
                                   i_expected TYPE cl_apj_rt_api=>ty_value_range.
    METHODS json IMPORTING i_operator    TYPE string
                           i_low         TYPE string
                           i_high        TYPE string OPTIONAL
                 RETURNING VALUE(r_json) TYPE string.
ENDCLASS.


CLASS ltc_select_options IMPLEMENTATION.

  METHOD json.
    r_json = `[{"NAME":"S_ID","T_VALUE":[{"KIND":"","SIGN":"I","OPTION":"` && i_operator &&
             `","LOW":"` && i_low && `","HIGH":"` && i_high && `"}]}]`.
  ENDMETHOD.


  METHOD assert_range.
    zcl_prc_select_options=>to_job_parameters( EXPORTING i_json       = json( i_operator = i_operator
                                                                              i_low      = i_low
                                                                              i_high     = i_high )
                                               IMPORTING e_parameters = DATA(parameters)
                                                         e_error      = DATA(error) ).
    cl_abap_unit_assert=>assert_initial( error ).
    cl_abap_unit_assert=>assert_equals( act = parameters
                                        exp = VALUE cl_apj_rt_api=>tt_job_parameter_value(
                                                  ( name = 'S_ID' t_value = VALUE #( ( i_expected ) ) ) ) ).
  ENDMETHOD.


  METHOD ends_with.
    assert_range( i_operator = `EndsWith` i_expected = VALUE #( sign = 'I' option = 'CP' low = '*Wert' ) ).
  ENDMETHOD.


  METHOD starts_with.
    assert_range( i_operator = `StartsWith` i_expected = VALUE #( sign = 'I' option = 'CP' low = 'Wert*' ) ).
  ENDMETHOD.


  METHOD contains.
    assert_range( i_operator = `Contains` i_expected = VALUE #( sign = 'I' option = 'CP' low = '*Wert*' ) ).
  ENDMETHOD.


  METHOD not_contains.
    assert_range( i_operator = `NotContains` i_expected = VALUE #( sign = 'E' option = 'CP' low = '*Wert*' ) ).
  ENDMETHOD.


  METHOD wildcard_in_value.
    assert_range( i_operator = `EndsWith` i_low = `A*B`
                  i_expected = VALUE #( sign = 'I' option = 'CP' low = '*A#*B' ) ).
  ENDMETHOD.


  METHOD range_unchanged.
    assert_range( i_operator = `BT` i_low = `1` i_high = `5`
                  i_expected = VALUE #( sign = 'I' option = 'BT' low = '1' high = '5' ) ).
    assert_range( i_operator = `CP` i_low = `A*` i_expected = VALUE #( sign = 'I' option = 'CP' low = 'A*' ) ).
  ENDMETHOD.


  METHOD unknown_operator.
    zcl_prc_select_options=>to_job_parameters( EXPORTING i_json       = json( i_operator = `Any` i_low = `X` )
                                               IMPORTING e_parameters = DATA(parameters)
                                                         e_error      = DATA(error) ).
    cl_abap_unit_assert=>assert_initial( parameters ).
    cl_abap_unit_assert=>assert_equals( act = error-msgno exp = '017' ).
    cl_abap_unit_assert=>assert_equals( act = error-msgv1 exp = 'Any' ).
    cl_abap_unit_assert=>assert_equals( act = error-msgv2 exp = 'S_ID' ).
  ENDMETHOD.


  METHOD empty_selection.
    zcl_prc_select_options=>to_job_parameters( EXPORTING i_json       = ``
                                               IMPORTING e_parameters = DATA(parameters)
                                                         e_error      = DATA(error) ).
    cl_abap_unit_assert=>assert_initial( parameters ).
    cl_abap_unit_assert=>assert_initial( error ).
  ENDMETHOD.

ENDCLASS.
