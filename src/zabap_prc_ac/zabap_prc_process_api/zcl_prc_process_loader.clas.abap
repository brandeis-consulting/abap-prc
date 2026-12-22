"! <p class="shorttext synchronized">Loads process classes without short dumps</p>
"!
"! Every place outside the step session that needs an instance of a process class
"! (main session of the engine, DB writer, apps, precheck on create) gets it here.
"!
"! A syntax error in the process class - or in a transition handler local to it - is
"! the runtime error SYNTAX_ERROR on CREATE OBJECT, which cannot be caught and would
"! abort the whole session: a processing run with the objects of all processes, or
"! the list of an app. RTTI reports the same error as the catchable exception
"! CX_SY_RTTI_SYNTAX_ERROR, so the class is described first and only created if
"! that works. A class that is neither ABAP Cloud nor released (C1) is reported in the
"! same way. The result is buffered per session and class.
"!
"! A transition handler in a global class of its own is not covered: RTTI on the
"! process class does not know it. Load it only where the step session already did.
CLASS zcl_prc_process_loader DEFINITION
  PUBLIC
  FINAL
  CREATE PRIVATE.

  PUBLIC SECTION.
    "! Returns a new instance of the process class.
    "!
    "! @parameter i_class_name | Process class (factory class name of the processed object).
    "! @parameter e_error      | ZPRC_PROCESS_MESSAGE/021 with the reason; initial if loaded.
    "! @parameter r_process    | New instance; unbound if the class cannot be loaded.
    CLASS-METHODS get_process
      IMPORTING i_class_name     TYPE csequence
      EXPORTING e_error          TYPE symsg
      RETURNING VALUE(r_process) TYPE REF TO zif_prc_process.

    "! Checks that a process class belongs to a process: its public constant
    "! CO_PROCESS_NAME is the process name. A data check of every way to create processed
    "! objects (BO action, processing API, run job), not an authorization check.
    "!
    "! @parameter i_class_name   | Process class (factory class name of the processed object).
    "! @parameter i_process_name | Name of the process.
    "! @parameter r_error        | ZPRC_PROCESS_MESSAGE/032 or 033; initial if they match, and
    "!                             for a class that cannot be loaded (see GET_PROCESS).
    CLASS-METHODS check_process_name
      IMPORTING i_class_name   TYPE csequence
                i_process_name TYPE csequence
      RETURNING VALUE(r_error) TYPE symsg.

  PROTECTED SECTION.
  PRIVATE SECTION.
    TYPES: BEGIN OF ty_check,
             class_name   TYPE string,
             error        TYPE symsg,
             "! Value of the constant CO_PROCESS_NAME; initial if the class has none
             process_name TYPE string,
           END OF ty_check.

    "! Checked classes of this session: initial ERROR = loadable
    CLASS-DATA gt_checked TYPE HASHED TABLE OF ty_check WITH UNIQUE KEY class_name.

    "! Result of CHECK, buffered. The class name may have lower case letters and blanks.
    CLASS-METHODS get_check
      IMPORTING i_class_name   TYPE csequence
      RETURNING VALUE(r_check) TYPE ty_check.

    CLASS-METHODS check
      IMPORTING i_class_name   TYPE string
      RETURNING VALUE(r_check) TYPE ty_check.

    CLASS-METHODS read_process_name
      IMPORTING i_class               TYPE REF TO cl_abap_classdescr
                i_class_name          TYPE string
      RETURNING VALUE(r_process_name) TYPE string.

    CLASS-METHODS error_message
      IMPORTING i_class_name   TYPE string
                i_reason       TYPE string
      RETURNING VALUE(r_error) TYPE symsg.
ENDCLASS.



CLASS zcl_prc_process_loader IMPLEMENTATION.

  METHOD get_process.
    CLEAR: e_error, r_process.
    DATA(ls_check) = get_check( i_class_name ).
    IF ls_check-error IS NOT INITIAL.
      e_error = ls_check-error.
      RETURN.
    ENDIF.

    TRY.
        CREATE OBJECT r_process TYPE (ls_check-class_name).
      CATCH cx_sy_create_object_error INTO DATA(lx_create).
        " E.g. abstract or not instantiable from here
        e_error = error_message( i_class_name = ls_check-class_name
                                 i_reason     = lx_create->get_text( ) ).
        CLEAR r_process.
    ENDTRY.
  ENDMETHOD.


  METHOD check_process_name.
    DATA(ls_check) = get_check( i_class_name ).
    IF ls_check-error IS NOT INITIAL.
      RETURN.
    ENDIF.

    IF ls_check-process_name IS INITIAL.
      " Process class &1 needs a public constant CO_PROCESS_NAME
      r_error = VALUE #( msgty = 'E'
                         msgid = 'ZPRC_PROCESS_MESSAGE'
                         msgno = '033'
                         msgv1 = ls_check-class_name ).
    ELSEIF ls_check-process_name <> i_process_name.
      " Process class &1 belongs to process '&2', not to process '&3'
      r_error = VALUE #( msgty = 'E'
                         msgid = 'ZPRC_PROCESS_MESSAGE'
                         msgno = '032'
                         msgv1 = ls_check-class_name
                         msgv2 = ls_check-process_name
                         msgv3 = i_process_name ).
    ENDIF.
  ENDMETHOD.


  METHOD get_check.
    DATA(lv_class_name) = to_upper( condense( CONV string( i_class_name ) ) ).

    READ TABLE gt_checked WITH TABLE KEY class_name = lv_class_name INTO r_check.
    IF sy-subrc <> 0.
      r_check = check( lv_class_name ).
      INSERT r_check INTO TABLE gt_checked.
    ENDIF.
  ENDMETHOD.


  METHOD check.
    DATA lo_descr TYPE REF TO cl_abap_typedescr.

    r_check-class_name = i_class_name.

    IF i_class_name IS INITIAL.
      r_check-error = error_message( i_class_name = i_class_name
                                     i_reason     = `No class name` ).
      RETURN.
    ENDIF.

    TRY.
        cl_abap_typedescr=>describe_by_name( EXPORTING  p_name         = i_class_name
                                             RECEIVING  p_descr_ref    = lo_descr
                                             EXCEPTIONS type_not_found = 1
                                                        OTHERS         = 2 ).
        IF sy-subrc <> 0 OR lo_descr IS NOT BOUND OR lo_descr->kind <> cl_abap_typedescr=>kind_class.
          r_check-error = error_message( i_class_name = i_class_name
                                         i_reason     = `Class does not exist` ).
          RETURN.
        ENDIF.

        DATA(lo_class) = CAST cl_abap_classdescr( lo_descr ).
        DATA(lt_interfaces) = lo_class->interfaces.
        IF NOT line_exists( lt_interfaces[ name = 'ZIF_PRC_PROCESS' ] ).
          r_check-error = error_message( i_class_name = i_class_name
                                         i_reason     = `ZIF_PRC_PROCESS is not implemented` ).
          RETURN.
        ENDIF.

        r_check-process_name = read_process_name( i_class      = lo_class
                                                  i_class_name = i_class_name ).

      CATCH cx_sy_rtti_syntax_error cx_sy_rtti_type_not_released INTO DATA(lx_rtti).
        " The class pool has a syntax error (also in a local transition handler), or the class
        " may not be used from ABAP Cloud (Standard ABAP without release contract C1)
        r_check-error = error_message( i_class_name = i_class_name
                                       i_reason     = lx_rtti->get_text( ) ).
    ENDTRY.
  ENDMETHOD.


  METHOD read_process_name.
    DATA(lt_attributes) = i_class->attributes.
    DATA(ls_attribute) = VALUE #( lt_attributes[ name = 'CO_PROCESS_NAME' ] OPTIONAL ).
    IF    ls_attribute-is_constant = abap_false
       OR ls_attribute-visibility <> cl_abap_objectdescr=>public
       OR (     ls_attribute-type_kind <> cl_abap_typedescr=>typekind_char
            AND ls_attribute-type_kind <> cl_abap_typedescr=>typekind_string ).
      RETURN.
    ENDIF.

    ASSIGN (i_class_name)=>('CO_PROCESS_NAME') TO FIELD-SYMBOL(<lv_process_name>).
    IF sy-subrc = 0.
      r_process_name = <lv_process_name>.
    ENDIF.
  ENDMETHOD.


  METHOD error_message.
    " Reason up to 150 characters, spread over the variables 2 to 4
    DATA lv_reason TYPE c LENGTH 150.
    lv_reason = i_reason.
    r_error = VALUE #( msgty = 'E'
                       msgid = 'ZPRC_PROCESS_MESSAGE'
                       msgno = '021'
                       msgv1 = i_class_name
                       msgv2 = lv_reason+0(50)
                       msgv3 = lv_reason+50(50)
                       msgv4 = lv_reason+100(50) ).
  ENDMETHOD.

ENDCLASS.

