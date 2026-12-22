"! <p class="shorttext synchronized">Select options of a run as JSON</p>
"!
"! Converts the selection of an app to the parameters of the run job. An app may send
"! the operators of a UI5 filter (e.g. EndsWith): they become patterns (CP). Unknown
"! operators are reported instead of being cut to the two characters of OPTION.
CLASS zcl_prc_select_options DEFINITION PUBLIC FINAL CREATE PRIVATE.

  PUBLIC SECTION.
    TYPES:
           "! Like CL_APJ_RT_API=>TT_JOB_PARAMETER_VALUE, but nothing is cut
           BEGIN OF ty_range,
             sign   TYPE string,
             option TYPE string,
             low    TYPE string,
             high   TYPE string,
           END OF ty_range,
           BEGIN OF ty_select_option,
             name    TYPE string,
             t_value TYPE STANDARD TABLE OF ty_range WITH EMPTY KEY,
           END OF ty_select_option,
           tt_select_options TYPE STANDARD TABLE OF ty_select_option WITH EMPTY KEY.

    "! Reads the JSON without checking the operators
    CLASS-METHODS read IMPORTING i_json                  TYPE string
                       RETURNING VALUE(r_select_options) TYPE tt_select_options.

    "! @parameter i_json       | Select options as JSON
    "! @parameter e_parameters | Parameters of the job
    "! @parameter e_error      | Operator that is not supported; then no parameters
    CLASS-METHODS to_job_parameters IMPORTING i_json       TYPE string
                                    EXPORTING e_parameters TYPE cl_apj_rt_api=>tt_job_parameter_value
                                              e_error      TYPE symsg.

  PROTECTED SECTION.
  PRIVATE SECTION.
    "! Operators of a range table; everything else is a UI5 operator or an error
    CONSTANTS co_options TYPE string VALUE `EQ NE BT NB LT LE GT GE CP NP`.

    "! UI5 operator as pattern
    "!
    "! @parameter c_range     | Range line, changed if the operator is a UI5 operator
    "! @parameter r_supported | False: unknown operator
    CLASS-METHODS convert CHANGING  c_range            TYPE ty_range
                          RETURNING VALUE(r_supported) TYPE abap_bool.
ENDCLASS.



CLASS zcl_prc_select_options IMPLEMENTATION.

  METHOD read.
    /ui2/cl_json=>deserialize( EXPORTING json = i_json
                               CHANGING  data = r_select_options ).
  ENDMETHOD.


  METHOD to_job_parameters.
    CLEAR: e_parameters, e_error.

    LOOP AT read( i_json ) INTO DATA(select_option).
      DATA(parameter) = VALUE cl_apj_rt_api=>ty_job_parameter_value( name = select_option-name ).
      LOOP AT select_option-t_value INTO DATA(range).
        DATA(operator) = range-option.
        IF convert( CHANGING c_range = range ) = abap_false.
          " Operator &1 of select option &2 is not supported
          e_error = VALUE #( msgty = 'E'
                             msgid = 'ZPRC_RUN'
                             msgno = '017'
                             msgv1 = operator
                             msgv2 = select_option-name ).
          CLEAR e_parameters.
          RETURN.
        ENDIF.
        APPEND VALUE #( sign   = range-sign
                        option = range-option
                        low    = range-low
                        high   = range-high ) TO parameter-t_value.
      ENDLOOP.
      APPEND parameter TO e_parameters.
    ENDLOOP.
  ENDMETHOD.


  METHOD convert.
    r_supported = abap_true.
    DATA(operator) = to_upper( condense( c_range-option ) ).

    " Initial: an empty line of a parameter without value
    IF operator IS INITIAL OR ( strlen( operator ) = 2 AND contains( val = co_options sub = operator ) ).
      c_range-option = operator.
      RETURN.
    ENDIF.

    " NotContains, NotStartsWith, NotEndsWith: the pattern is excluded
    IF strlen( operator ) > 3 AND substring( val = operator len = 3 ) = `NOT`.
      operator = substring( val = operator off = 3 ).
      c_range-sign = COND #( WHEN c_range-sign = `E` THEN `I` ELSE `E` ).
    ENDIF.

    " Characters of the value that have a meaning in a pattern
    DATA(value) = c_range-low.
    value = replace( val = value sub = `#` with = `##` occ = 0 ).
    value = replace( val = value sub = `*` with = `#*` occ = 0 ).
    value = replace( val = value sub = `+` with = `#+` occ = 0 ).

    CASE operator.
      WHEN `CONTAINS`.
        c_range-low = |*{ value }*|.
      WHEN `STARTSWITH`.
        c_range-low = |{ value }*|.
      WHEN `ENDSWITH`.
        c_range-low = |*{ value }|.
      WHEN OTHERS.
        r_supported = abap_false.
        RETURN.
    ENDCASE.
    c_range-option = `CP`.
    CLEAR c_range-high.
  ENDMETHOD.

ENDCLASS.
