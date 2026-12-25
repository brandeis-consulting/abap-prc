"! <p class="shorttext synchronized">ABAP-PRC: Texts of technical names (calc. exit)</p>
"!
"! Calculated elements with the short text of a process, a state or a run name in the logon
"! language. The texts come from the class of the consumer (ZIF_PRC_PROCESS~GET_PROCESS_NAME_TEXT
"! and ~GET_STATE_TEXT, ZCL_PRC_RUN_JOB->GET_APPLICATION_NAME_TEXT), the ones of START and
"! FINISHED from ABAP-PRC. Without a text the element is initial and the apps show the
"! technical name only.
"!
"! Where a row does not name the class, it is read: for a step from its object, for a
"! process name or run name from the newest object or run with this name.
"! Each text is requested once per session, not per row.
"!
"! Deliberately without static dependencies on other ABAP-PRC objects (built-in types,
"! dynamic calls and SELECTs): abapGit activates CDS views before classes, so this class is
"! pulled first on its own and must activate without the rest of ABAP-PRC.
CLASS zcl_prc_name_text DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_sadl_exit_calc_element_read.

  PRIVATE SECTION.
    CONSTANTS co_start    TYPE string VALUE `START`.
    CONSTANTS co_finished TYPE string VALUE `FINISHED`.
    CONSTANTS co_run_job  TYPE string VALUE `ZCL_PRC_RUN_JOB`.

    "! Kind of a technical name = method that returns its text
    CONSTANTS: BEGIN OF co_method,
                 process TYPE string VALUE `ZIF_PRC_PROCESS~GET_PROCESS_NAME_TEXT`,
                 state   TYPE string VALUE `ZIF_PRC_PROCESS~GET_STATE_TEXT`,
                 run     TYPE string VALUE `GET_APPLICATION_NAME_TEXT`,
               END OF co_method.

    TYPES: BEGIN OF ty_text,
             class_name TYPE string,
             method     TYPE string,
             state      TYPE string,
             text       TYPE string,
           END OF ty_text.
    TYPES: BEGIN OF ty_class,
             method     TYPE string,
             name       TYPE string,
             class_name TYPE string,
           END OF ty_class.
    TYPES: BEGIN OF ty_object_class,
             uuid       TYPE sysuuid_x16,
             class_name TYPE c LENGTH 30,
           END OF ty_object_class,
           tt_object_classes TYPE HASHED TABLE OF ty_object_class WITH UNIQUE KEY uuid.

    "! Texts already requested in this session, also the missing ones
    CLASS-DATA texts   TYPE HASHED TABLE OF ty_text WITH UNIQUE KEY class_name method state.
    "! Classes of the process and run names already read in this session
    CLASS-DATA classes TYPE HASHED TABLE OF ty_class WITH UNIQUE KEY method name.

    "! Text of a process, a state or a run name; initial if there is none.
    CLASS-METHODS get_text IMPORTING i_class_name  TYPE csequence
                                     i_method      TYPE string
                                     i_state       TYPE csequence OPTIONAL
                           RETURNING VALUE(r_text) TYPE string.

    "! Calls the class of the consumer; errors are caught.
    CLASS-METHODS request_text IMPORTING i_class_name  TYPE string
                                         i_method      TYPE string
                                         i_state       TYPE string
                               RETURNING VALUE(r_text) TYPE string.

    "! New instance of a process class; unbound if it cannot be loaded.
    CLASS-METHODS load_process IMPORTING i_class_name     TYPE string
                               RETURNING VALUE(r_process) TYPE REF TO object.

    "! New instance of a run job class; unbound if it cannot be loaded or is no run job.
    CLASS-METHODS load_run_job IMPORTING i_class_name     TYPE string
                               RETURNING VALUE(r_run_job) TYPE REF TO object.

    "! Class of a process name or run name, from the newest object or run with this name.
    CLASS-METHODS get_class IMPORTING i_method            TYPE string
                                      i_name              TYPE csequence
                            RETURNING VALUE(r_class_name) TYPE string.

    "! Process classes of the processed objects the steps belong to
    CLASS-METHODS read_object_classes IMPORTING i_steps          TYPE STANDARD TABLE
                                      RETURNING VALUE(r_classes) TYPE tt_object_classes.

    "! Value of a field; initial if the row does not have it.
    CLASS-METHODS get_value IMPORTING i_row          TYPE any
                                      i_field        TYPE string
                            RETURNING VALUE(r_value) TYPE string.
ENDCLASS.



CLASS zcl_prc_name_text IMPLEMENTATION.

  METHOD if_sadl_exit_calc_element_read~get_calculation_info.
    CASE iv_entity.
      WHEN 'ZC_PRC_PROCESSEDOBJECT' OR 'ZC_PRC_PROCESSEDOBJECTTP'.
        et_requested_orig_elements = VALUE #( ( `FACTORYCLASSNAME` ) ( `STATE` ) ).
      WHEN 'ZC_PRC_PROCESSEDSTEP' OR 'ZC_PRC_PROCESSEDSTEPTP'
        OR 'ZC_PRC_PROCESSEDMESSAGE' OR 'ZC_PRC_PROCESSEDMESSAGETP'.
        et_requested_orig_elements = VALUE #( ( `PROCESSEDOBJECTUUID` ) ( `STARTSTATE` ) ( `ENDSTATE` ) ).
      WHEN 'ZC_PRC_OBJECTFORMESSAGE' OR 'ZC_PRC_OBJECTFORMESSAGETP'.
        et_requested_orig_elements = VALUE #( ( `PROCESSNAME` ) ( `STARTSTATE` ) ( `ENDSTATE` ) ).
      WHEN 'ZC_PRC_MESSAGE' OR 'ZC_PRC_MESSAGETP' OR 'ZI_PRC_PROCESSNAMEVH'.
        et_requested_orig_elements = VALUE #( ( `PROCESSNAME` ) ).
      WHEN 'ZC_PRC_RUN' OR 'ZC_PRC_RUNTP' OR 'ZC_PRC_RUNAPPNAMEVH'.
        et_requested_orig_elements = VALUE #( ( `APPLICATIONNAME` ) ).
    ENDCASE.
  ENDMETHOD.


  METHOD if_sadl_exit_calc_element_read~calculate.
    DATA(object_classes) = read_object_classes( it_original_data ).

    LOOP AT ct_calculated_data ASSIGNING FIELD-SYMBOL(<calculated>).
      ASSIGN it_original_data[ sy-tabix ] TO FIELD-SYMBOL(<original>).
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      ASSIGN COMPONENT 'APPLICATIONNAMETEXT' OF STRUCTURE <calculated> TO FIELD-SYMBOL(<text>).
      IF sy-subrc = 0.
        <text> = get_text( i_class_name = get_class( i_method = co_method-run
                                                     i_name   = get_value( i_row   = <original>
                                                                           i_field = `APPLICATIONNAME` ) )
                           i_method     = co_method-run ).
        CONTINUE.
      ENDIF.

      DATA(process_class) = get_value( i_row   = <original>
                                       i_field = `FACTORYCLASSNAME` ).
      IF process_class IS INITIAL.
        ASSIGN COMPONENT 'PROCESSEDOBJECTUUID' OF STRUCTURE <original> TO FIELD-SYMBOL(<object_uuid>).
        IF sy-subrc = 0.
          process_class = VALUE #( object_classes[ uuid = <object_uuid> ]-class_name OPTIONAL ).
        ENDIF.
      ENDIF.
      IF process_class IS INITIAL.
        process_class = get_class( i_method = co_method-process
                                   i_name   = get_value( i_row   = <original>
                                                         i_field = `PROCESSNAME` ) ).
      ENDIF.

      ASSIGN COMPONENT 'PROCESSNAMETEXT' OF STRUCTURE <calculated> TO <text>.
      IF sy-subrc = 0.
        <text> = get_text( i_class_name = process_class
                           i_method     = co_method-process ).
      ENDIF.

      LOOP AT VALUE string_table( ( `STATE` ) ( `STARTSTATE` ) ( `ENDSTATE` ) ) INTO DATA(state_field).
        ASSIGN COMPONENT |{ state_field }TEXT| OF STRUCTURE <calculated> TO <text>.
        IF sy-subrc = 0.
          <text> = get_text( i_class_name = process_class
                             i_method     = co_method-state
                             i_state      = get_value( i_row   = <original>
                                                       i_field = state_field ) ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD get_text.
    IF i_method = co_method-state.
      CASE i_state.
        WHEN space.
          RETURN.
        WHEN co_start.
          " Start
          MESSAGE ID 'ZPRC_PROCESS_MESSAGE' TYPE 'S' NUMBER '037' INTO r_text.
          RETURN.
        WHEN co_finished.
          " Finished
          MESSAGE ID 'ZPRC_PROCESS_MESSAGE' TYPE 'S' NUMBER '038' INTO r_text.
          RETURN.
      ENDCASE.
    ENDIF.
    IF i_class_name IS INITIAL.
      RETURN.
    ENDIF.

    READ TABLE texts INTO DATA(text) WITH TABLE KEY class_name = i_class_name
                                                    method     = i_method
                                                    state      = i_state.
    IF sy-subrc <> 0.
      text = VALUE #( class_name = i_class_name
                      method     = i_method
                      state      = i_state ).
      text-text = request_text( i_class_name = text-class_name
                                i_method     = text-method
                                i_state      = text-state ).
      INSERT text INTO TABLE texts.
    ENDIF.
    r_text = text-text.
  ENDMETHOD.


  METHOD request_text.
    DATA state TYPE c LENGTH 30.

    TRY.
        DATA(consumer) = COND #( WHEN i_method = co_method-run
                                 THEN load_run_job( i_class_name )
                                 ELSE load_process( i_class_name ) ).
        IF consumer IS NOT BOUND.
          RETURN.
        ENDIF.

        IF i_method = co_method-state.
          state = i_state.
          CALL METHOD consumer->(i_method)
            EXPORTING i_state = state
            RECEIVING r_text  = r_text.
        ELSE.
          CALL METHOD consumer->(i_method)
            RECEIVING r_text = r_text.
        ENDIF.
      CATCH cx_root ##CATCH_ALL.
        " A list must not fail because of a text
        CLEAR r_text.
    ENDTRY.
  ENDMETHOD.


  METHOD load_process.
    DATA process TYPE REF TO data.

    " Via the loader: a process class with a syntax error must not abort the whole list
    CREATE DATA process TYPE REF TO ('ZIF_PRC_PROCESS').
    ASSIGN process->* TO FIELD-SYMBOL(<process>).
    CALL METHOD ('ZCL_PRC_PROCESS_LOADER')=>('GET_PROCESS')
      EXPORTING
        i_class_name = i_class_name
      RECEIVING
        r_process    = <process>.
    r_process = <process>.
  ENDMETHOD.


  METHOD load_run_job.
    DATA type TYPE REF TO cl_abap_typedescr.

    " Described first: a syntax error is an exception here, but a runtime error on CREATE OBJECT
    cl_abap_typedescr=>describe_by_name( EXPORTING  p_name         = i_class_name
                                         RECEIVING  p_descr_ref    = type
                                         EXCEPTIONS type_not_found = 1
                                                    OTHERS         = 2 ).
    IF sy-subrc <> 0 OR type->kind <> cl_abap_typedescr=>kind_class.
      RETURN.
    ENDIF.

    " Only run jobs are created, whatever name is stored
    DATA(class) = CAST cl_abap_classdescr( type ).
    WHILE class->get_relative_name( ) <> co_run_job.
      class->get_super_class_type( RECEIVING  p_descr_ref           = class
                                   EXCEPTIONS super_class_not_found = 1
                                              OTHERS                = 2 ).
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.
    ENDWHILE.

    CREATE OBJECT r_run_job TYPE (i_class_name).
  ENDMETHOD.


  METHOD get_class.
    DATA class_name TYPE c LENGTH 30.

    IF i_name IS INITIAL.
      RETURN.
    ENDIF.
    READ TABLE classes INTO DATA(class) WITH TABLE KEY method = i_method
                                                       name   = i_name.
    IF sy-subrc = 0.
      r_class_name = class-class_name.
      RETURN.
    ENDIF.

    DATA(name) = CONV string( i_name ).
    " Dynamic on purpose, see class documentation
    DATA(is_run) = xsdbool( i_method = co_method-run ).
    DATA(view)   = COND string( WHEN is_run = abap_true THEN `ZI_PRC_RUN` ELSE `ZI_PRC_PROCESSEDOBJECT` ).
    DATA(field)  = COND string( WHEN is_run = abap_true THEN `JobClassName` ELSE `FactoryClassName` ).
    DATA(where)  = COND string( WHEN is_run = abap_true
                                THEN `ApplicationName = @name AND JobClassName <> ' '`
                                ELSE `ProcessName = @name` ).
    DATA(order)  = COND string( WHEN is_run = abap_true THEN `JobStart DESCENDING` ELSE `CreatedAt DESCENDING` ).
    TRY.
        SELECT (field) FROM (view)
          WHERE (where)
          ORDER BY (order)
          INTO @class_name
          UP TO 1 ROWS.
        ENDSELECT.
      CATCH cx_sy_dynamic_osql_error.
        CLEAR class_name.
    ENDTRY.

    r_class_name = class_name.
    INSERT VALUE #( method     = i_method
                    name       = name
                    class_name = r_class_name ) INTO TABLE classes.
  ENDMETHOD.


  METHOD read_object_classes.
    DATA uuids TYPE RANGE OF sysuuid_x16.
    DATA rows  TYPE STANDARD TABLE OF ty_object_class WITH EMPTY KEY.

    LOOP AT i_steps ASSIGNING FIELD-SYMBOL(<step>).
      ASSIGN COMPONENT 'PROCESSEDOBJECTUUID' OF STRUCTURE <step> TO FIELD-SYMBOL(<uuid>).
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.
      IF <uuid> IS NOT INITIAL AND NOT line_exists( uuids[ low = <uuid> ] ).
        INSERT VALUE #( sign = 'I' option = 'EQ' low = <uuid> ) INTO TABLE uuids.
      ENDIF.
    ENDLOOP.
    IF uuids IS INITIAL.
      RETURN.
    ENDIF.

    " Dynamic on purpose, see class documentation
    DATA(fields) = `UUID AS uuid, FactoryClassName AS class_name`.
    DATA(where)  = `UUID IN @uuids`.
    TRY.
        SELECT (fields) FROM ('ZI_PRC_PROCESSEDOBJECT')
          WHERE (where)
          INTO CORRESPONDING FIELDS OF TABLE @rows.
      CATCH cx_sy_dynamic_osql_error.
        RETURN.
    ENDTRY.
    INSERT LINES OF rows INTO TABLE r_classes.
  ENDMETHOD.


  METHOD get_value.
    ASSIGN COMPONENT i_field OF STRUCTURE i_row TO FIELD-SYMBOL(<value>).
    IF sy-subrc = 0.
      r_value = <value>.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
