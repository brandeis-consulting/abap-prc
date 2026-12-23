"! <p class="shorttext synchronized">Cleanup job (data retention)</p>
"!
"! Deletes completed data after a retention period (default 28 days):
"! <ul>
"! <li>Processed objects without run have a life cycle of their own: deleted when
"!     FINISHED and last changed before the retention period. The same holds for
"!     objects whose run does not exist anymore.</li>
"! <li>Processed objects of a run belong to the run (composition): they are deleted
"!     with the run only. A run is deleted when it ended (finished or aborted), all
"!     its objects are FINISHED and the latest of its job end and of all changes of
"!     its objects lies before the retention period (e.g. a late resume keeps it).</li>
"! <li>Objects with errors or still open are never deleted here.</li>
"! </ul>
"! Only data the user may delete is touched (also when simulating): processed objects
"! of processes with ZPRC_PROC activity 06, runs of applications with ZPRC_RUN
"! activity 06 whose objects all belong to such processes.
"! Application logs are not deleted here: they get an expiry date when created.
"! The job writes the numbers of objects and runs to its job log, also when simulating.
"! A retention period below one day is rejected: it would delete all finished data.
CLASS zcl_prc_cleanup_job DEFINITION PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_apj_dt_exec_object.
    INTERFACES if_apj_rt_exec_object.

    CONSTANTS co_default_days TYPE i VALUE 28.

    CONSTANTS: BEGIN OF co_parameter,
                 days         TYPE zif_prc_run=>ty_run_parameter VALUE 'P_DAYS',
                 simulate     TYPE zif_prc_run=>ty_run_parameter VALUE 'P_TEST',
                 process_name TYPE zif_prc_run=>ty_run_parameter VALUE 'S_PROC',
               END OF co_parameter.

    TYPES tt_process_names TYPE RANGE OF zprc_process_name.

    TYPES: BEGIN OF ty_result,
             objects TYPE i,
             runs    TYPE i,
           END OF ty_result.

    "! Deletes (or only counts) the data older than the retention period that the
    "! user is authorized to delete.
    "!
    "! @parameter i_days          | Retention period in days since the last change; below
    "!                              one day nothing is deleted or counted
    "! @parameter i_process_names | Only objects of these processes (empty: all); a run
    "!                              qualifies only if all its objects are in the range
    "! @parameter i_simulate      | Count only, delete nothing
    "! @parameter r_result        | Number of objects (incl. those of runs) and runs
    METHODS cleanup IMPORTING i_days          TYPE i DEFAULT co_default_days
                              i_process_names TYPE tt_process_names OPTIONAL
                              i_simulate      TYPE abap_bool DEFAULT abap_false
                    RETURNING VALUE(r_result) TYPE ty_result.

  PROTECTED SECTION.
  PRIVATE SECTION.
    CONSTANTS co_minimum_days TYPE i VALUE 1.

    TYPES tt_uuid_range TYPE RANGE OF sysuuid_x16.

    "! Error message if the retention period is too short, otherwise initial
    METHODS _check_days IMPORTING i_days           TYPE i
                        RETURNING VALUE(r_message) TYPE symsg.

    "! Data last changed before this time (UTC) is older than the retention period
    METHODS _threshold IMPORTING i_days             TYPE i
                       RETURNING VALUE(r_threshold) TYPE timestampl.

    "! Result of the job as message
    METHODS _result_message IMPORTING i_days           TYPE i
                                      i_simulate       TYPE abap_bool
                                      i_result         TYPE ty_result
                            RETURNING VALUE(r_message) TYPE symsg.

    "! Writes the message to the application log assigned to the job
    METHODS _write_job_log IMPORTING i_message  TYPE symsg
                                     i_severity TYPE if_bali_constants=>ty_severity DEFAULT if_bali_constants=>c_severity_status.

    "! Restricts the selected process names to the processes the user may delete
    "! (ZPRC_PROC, ZPRCNAME, activity 06). If none is authorized, the result is a
    "! range that matches no process, because an empty range would mean all.
    METHODS _restrict_to_authorized IMPORTING i_process_names TYPE tt_process_names
                                    RETURNING VALUE(r_names)  TYPE tt_process_names.

    "! Runs to delete: ended, all objects FINISHED, old and of authorized processes,
    "! and the user may delete runs of their application (ZPRC_RUN, activity 06).
    "!
    "! @parameter i_process_names | Authorized process names
    "! @parameter i_restricted    | The caller restricted the processes: only runs with
    "!                              objects of these processes qualify
    METHODS deletable_runs IMPORTING i_threshold     TYPE timestampl
                                     i_process_names TYPE tt_process_names
                                     i_restricted    TYPE abap_bool
                           RETURNING VALUE(r_runs)   TYPE tt_uuid_range.
ENDCLASS.



CLASS zcl_prc_cleanup_job IMPLEMENTATION.

  METHOD if_apj_dt_exec_object~get_parameters.
    " Read whenever the job is scheduled or displayed: texts in the logon language
    DATA(texts) = NEW zcl_prc_texts( ).
    et_parameter_def = VALUE #(
        ( selname = co_parameter-days         kind = if_apj_dt_exec_object=>parameter
          datatype = 'I' length = 10 changeable_ind = abap_true
          param_text = texts->get( zcl_prc_texts=>co_text-retention_days ) )
        ( selname = co_parameter-simulate     kind = if_apj_dt_exec_object=>parameter
          datatype = 'C' length = 1 checkbox_ind = abap_true changeable_ind = abap_true
          param_text = texts->get( zcl_prc_texts=>co_text-simulate ) )
        ( selname = co_parameter-process_name kind = if_apj_dt_exec_object=>select_option
          datatype = 'C' length = 30 changeable_ind = abap_true
          param_text = texts->get( zcl_prc_texts=>co_text-process_name ) ) ).
    et_parameter_val = VALUE #( ( selname = co_parameter-days kind = if_apj_dt_exec_object=>parameter
                                  sign = 'I' option = 'EQ' low = |{ co_default_days }| ) ).
  ENDMETHOD.


  METHOD if_apj_rt_exec_object~execute.
    DATA lv_days     TYPE i VALUE co_default_days.
    DATA lv_simulate TYPE abap_bool.
    DATA lt_names    TYPE tt_process_names.

    LOOP AT it_parameters INTO DATA(ls_parameter).
      CASE ls_parameter-selname.
        WHEN co_parameter-days.
          IF ls_parameter-low IS NOT INITIAL.
            lv_days = ls_parameter-low.
          ENDIF.
        WHEN co_parameter-simulate.
          lv_simulate = xsdbool( ls_parameter-low = abap_true ).
        WHEN co_parameter-process_name.
          APPEND VALUE #( sign = ls_parameter-sign option = ls_parameter-option
                          low  = ls_parameter-low  high   = ls_parameter-high ) TO lt_names.
      ENDCASE.
    ENDLOOP.

    DATA(ls_error) = _check_days( lv_days ).
    IF ls_error IS NOT INITIAL.
      _write_job_log( i_message  = ls_error
                      i_severity = if_bali_constants=>c_severity_error ).
      RAISE EXCEPTION TYPE cx_apj_rt_content
            MESSAGE ID ls_error-msgid TYPE 'E' NUMBER ls_error-msgno
            WITH ls_error-msgv1 ls_error-msgv2 ls_error-msgv3 ls_error-msgv4.
    ENDIF.

    DATA(ls_result) = cleanup( i_days = lv_days i_process_names = lt_names i_simulate = lv_simulate ).
    _write_job_log( _result_message( i_days     = lv_days
                                     i_simulate = lv_simulate
                                     i_result   = ls_result ) ).
  ENDMETHOD.


  METHOD _check_days.
    IF i_days < co_minimum_days.
      " 020 Nothing deleted: the retention period must be at least 1 day, not &1
      r_message = VALUE #( msgid = 'ZPRC_RUN' msgno = '020' msgv1 = |{ i_days }| ).
    ENDIF.
  ENDMETHOD.


  METHOD _threshold.
    GET TIME STAMP FIELD DATA(lv_now_short).
    r_threshold = cl_abap_tstmp=>subtractsecs( tstmp = CONV timestampl( lv_now_short )
                                               secs  = i_days * 86400 ).
  ENDMETHOD.


  METHOD _result_message.
    CONVERT TIME STAMP _threshold( i_days ) TIME ZONE 'UTC' INTO DATE DATA(lv_date).
    " 018 Deleted, last change before &1 (&2 days): objects &3, runs &4
    " 019 Simulation, last change before &1 (&2 days): objects &3, runs &4
    r_message = VALUE #( msgid = 'ZPRC_RUN'
                         msgno = COND #( WHEN i_simulate = abap_true THEN '019' ELSE '018' )
                         msgv1 = |{ lv_date DATE = USER }|
                         msgv2 = |{ i_days }|
                         msgv3 = |{ i_result-objects }|
                         msgv4 = |{ i_result-runs }| ).
  ENDMETHOD.


  METHOD _write_job_log.
    TRY.
        DATA(lv_expiry) = CONV d( cl_abap_context_info=>get_system_date( ) + co_default_days ).
        DATA(lo_log) = cl_bali_log=>create_with_header(
                           cl_bali_header_setter=>create( object      = zcl_prc_step_log=>co_log_object
                                                          subobject   = zcl_prc_step_log=>co_log_subobject
                                                          external_id = 'ZCL_PRC_CLEANUP_JOB'
                             )->set_expiry( expiry_date       = lv_expiry
                                            keep_until_expiry = abap_true ) ).
        lo_log->add_item( cl_bali_message_setter=>create( severity   = i_severity
                                                          id         = i_message-msgid
                                                          number     = i_message-msgno
                                                          variable_1 = i_message-msgv1
                                                          variable_2 = i_message-msgv2
                                                          variable_3 = i_message-msgv3
                                                          variable_4 = i_message-msgv4 ) ).
        cl_bali_log_db=>get_instance( )->save_log_2nd_db_connection( log                        = lo_log
                                                                     assign_to_current_appl_job = abap_true ).
      CATCH cx_bali_runtime ##NO_HANDLER.
        " Only the message is missing, the result of the job is the same
    ENDTRY.
  ENDMETHOD.


  METHOD cleanup.
    " Also for callers other than the job
    IF _check_days( i_days ) IS NOT INITIAL.
      RETURN.
    ENDIF.

    DATA(lv_threshold) = _threshold( i_days ).

    " The check is here and not in EXECUTE, because CLEANUP is public: every caller
    " only deletes what the user is authorized for
    DATA(lt_names) = _restrict_to_authorized( i_process_names ).

    " 1. Runs whose objects are all done and old (composition: objects go with the run)
    DATA(lt_runs) = deletable_runs( i_threshold     = lv_threshold
                                    i_process_names = lt_names
                                    i_restricted    = xsdbool( i_process_names IS NOT INITIAL ) ).
    r_result-runs = lines( lt_runs ).
    IF lt_runs IS NOT INITIAL.
      SELECT COUNT(*) FROM zprc_proc_object WHERE run_uuid IN @lt_runs INTO @DATA(lv_run_objects).
      r_result-objects = lv_run_objects.
      IF i_simulate = abap_false.
        DELETE FROM zprc_proc_msg  WHERE processed_object_uuid IN ( SELECT uuid FROM zprc_proc_object WHERE run_uuid IN @lt_runs ).
        DELETE FROM zprc_proc_step WHERE processed_object_uuid IN ( SELECT uuid FROM zprc_proc_object WHERE run_uuid IN @lt_runs ).
        DELETE FROM zprc_proc_object WHERE run_uuid IN @lt_runs.
        DELETE FROM zprc_run_params  WHERE job_uuid IN @lt_runs.
        DELETE FROM zprc_run         WHERE uuid     IN @lt_runs.
        COMMIT WORK.
      ENDIF.
    ENDIF.

    " 2. Objects without run: life cycle of their own. NOT EXISTS covers both cases: no
    "    run (initial UUID) and a run that does not exist anymore
    SELECT COUNT(*) FROM zprc_proc_object
      WHERE NOT EXISTS ( SELECT uuid FROM zprc_run WHERE uuid = zprc_proc_object~run_uuid )
        AND state           = @zif_prc_process=>co_finished
        AND last_changed_at < @lv_threshold
        AND process_name    IN @lt_names
      INTO @DATA(lv_objects).
    r_result-objects += lv_objects.
    IF lv_objects > 0 AND i_simulate = abap_false.
      DELETE FROM zprc_proc_msg WHERE processed_object_uuid IN
        ( SELECT uuid FROM zprc_proc_object AS object
            WHERE NOT EXISTS ( SELECT uuid FROM zprc_run WHERE uuid = object~run_uuid )
              AND state           = @zif_prc_process=>co_finished
              AND last_changed_at < @lv_threshold
              AND process_name    IN @lt_names ).
      DELETE FROM zprc_proc_step WHERE processed_object_uuid IN
        ( SELECT uuid FROM zprc_proc_object AS object
            WHERE NOT EXISTS ( SELECT uuid FROM zprc_run WHERE uuid = object~run_uuid )
              AND state           = @zif_prc_process=>co_finished
              AND last_changed_at < @lv_threshold
              AND process_name    IN @lt_names ).
      DELETE FROM zprc_proc_object
        WHERE NOT EXISTS ( SELECT uuid FROM zprc_run WHERE uuid = zprc_proc_object~run_uuid )
          AND state           = @zif_prc_process=>co_finished
          AND last_changed_at < @lv_threshold
          AND process_name    IN @lt_names.
      COMMIT WORK.
    ENDIF.
  ENDMETHOD.


  METHOD _restrict_to_authorized.
    " All processes with objects that match the selection (empty selection = all)
    SELECT DISTINCT process_name FROM zprc_proc_object
      WHERE process_name IN @i_process_names
      INTO TABLE @DATA(lt_process_names).

    LOOP AT lt_process_names INTO DATA(ls_process).
      IF zcl_prc_auth_process=>is_authorized( i_process_name = ls_process-process_name
                                              i_activity     = zcl_prc_auth_process=>co_activity-delete ) = abap_true.
        APPEND VALUE #( sign = 'I' option = 'EQ' low = ls_process-process_name ) TO r_names.
      ENDIF.
    ENDLOOP.

    " No authorized process: a range that matches nothing (IN false, NOT IN true), so
    " no object is deleted and only runs without objects remain candidates
    IF r_names IS INITIAL.
      r_names = VALUE #( ( sign = 'E' option = 'CP' low = '*' ) ).
    ENDIF.
  ENDMETHOD.


  METHOD deletable_runs.
    " Ended before the threshold, and no object that is open, failed, changed later
    " or of a process the user may not delete (or that was not selected)
    SELECT run~uuid, run~app_name FROM zprc_run AS run
      WHERE run~execution_status IN ( @zif_prc_run=>co_execution_status-finished, @zif_prc_run=>co_execution_status-aborted )
        AND run~job_end          IS NOT INITIAL
        AND run~job_end          < @i_threshold
        AND NOT EXISTS ( SELECT uuid FROM zprc_proc_object
                           WHERE run_uuid = run~uuid
                             AND ( state           <> @zif_prc_process=>co_finished
                                OR last_changed_at >= @i_threshold
                                OR process_name NOT IN @i_process_names ) )
      INTO TABLE @DATA(lt_candidates).

    LOOP AT lt_candidates INTO DATA(ls_candidate).
      " With a restriction, only runs that have objects of the processes
      IF i_restricted = abap_true.
        SELECT SINGLE @abap_true FROM zprc_proc_object
          WHERE run_uuid = @ls_candidate-uuid
          INTO @DATA(lv_has_objects).
        IF lv_has_objects = abap_false.
          CONTINUE.
        ENDIF.
        CLEAR lv_has_objects.
      ENDIF.
      " The run itself: delete authorization for its application
      IF zcl_prc_auth_run=>is_authorized( i_application_name = ls_candidate-app_name
                                          i_activity         = zcl_prc_auth_run=>co_activity-delete ) = abap_false.
        CONTINUE.
      ENDIF.
      APPEND VALUE #( sign = 'I' option = 'EQ' low = ls_candidate-uuid ) TO r_runs.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
