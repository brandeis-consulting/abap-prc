"! Work for the save, collected by the actions. Named like the action that fills it.
"! Cleared by the saver's CLEANUP - after every save and after ROLLBACK ENTITIES,
"! so nothing of a rolled-back LUW reaches a later save in the same session.
CLASS lcl_buffer DEFINITION FINAL.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_initiate_run,
             " Only scheduled if this run is created in the same save
             run_uuid          TYPE sysuuid_x16,
             job_name          TYPE c LENGTH 120,
             job_template_name TYPE zif_prc_run=>ty_job_template_name,
             parameter         TYPE cl_apj_rt_api=>tt_job_parameter_value,
           END OF ty_initiate_run,
           tt_initiate_run TYPE STANDARD TABLE OF ty_initiate_run WITH EMPTY KEY,
           tt_uuids        TYPE STANDARD TABLE OF sysuuid_x16 WITH DEFAULT KEY.

    "! Jobs to schedule in the save, one per run created by initiateRun
    CLASS-DATA initiate_run          TYPE tt_initiate_run.
    "! Runs whose progress event is raised in the save, without a change of their own
    CLASS-DATA trigger_changed_event TYPE tt_uuids.

    CLASS-METHODS clear.
ENDCLASS.


CLASS lcl_buffer IMPLEMENTATION.
  METHOD clear.
    CLEAR: initiate_run, trigger_changed_event.
  ENDMETHOD.
ENDCLASS.


CLASS lhc_Run DEFINITION INHERITING FROM cl_abap_behavior_handler.

  PRIVATE SECTION.
    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION
      IMPORTING keys REQUEST requested_authorizations FOR Run RESULT result.
    METHODS precheck_create FOR PRECHECK
      IMPORTING entities FOR CREATE Run.
    METHODS precheck_update FOR PRECHECK
      IMPORTING entities FOR UPDATE Run.
    METHODS precheck_create_parameter FOR PRECHECK
      IMPORTING entities FOR CREATE Run\_Parameter.
    METHODS precheck_initiaterun FOR PRECHECK
      IMPORTING keys FOR ACTION Run~initiateRun.
    METHODS initiaterun FOR MODIFY IMPORTING keys FOR ACTION run~initiaterun.
    METHODS triggerChangedEvent FOR MODIFY keys FOR ACTION Run~triggerChangedEvent.

    TYPES ty_run_update TYPE STRUCTURE FOR UPDATE zr_prc_runtp\\Run.

    "! First of the requested fields that only the run job sets; initial if there is none.
    "! Fields of extensions are not in the list.
    METHODS _get_engine_field IMPORTING i_control      TYPE ty_run_update-%control
                              RETURNING VALUE(r_field) TYPE string.

    "! Delete authorization of a run: ZPRC_RUN 06 for its application and, because
    "! its processed objects go with it, ZPRC_PROC 06 for each of their processes
    METHODS _delete_authorization IMPORTING i_run_uuid         TYPE sysuuid_x16
                                            i_application_name TYPE zprc_run_app_name
                                  RETURNING VALUE(r_result)    TYPE if_abap_behv=>t_xflag.
ENDCLASS.

CLASS lhc_Run IMPLEMENTATION.

  METHOD get_instance_authorizations.
    " The framework (run job, processing engine) calls these operations
    " in privileged mode, so the checks only apply to direct callers (UI, EML)
    READ ENTITIES OF zr_prc_runtp IN LOCAL MODE
         ENTITY Run
         FIELDS ( ApplicationName )
         WITH CORRESPONDING #( keys )
         RESULT DATA(lt_runs)
         FAILED failed.

    LOOP AT keys INTO DATA(key).
      ASSIGN lt_runs[ KEY id
                      uuid = key-uuid ] TO FIELD-SYMBOL(<ls_run>).
      IF sy-subrc <> 0.
        " Instance not readable: deny all requested operations
        APPEND VALUE #( %tky                        = key-%tky
                        %update                     = if_abap_behv=>auth-unauthorized
                        %delete                     = if_abap_behv=>auth-unauthorized
                        %action-triggerChangedEvent = if_abap_behv=>auth-unauthorized )
               TO result.
        CONTINUE.
      ENDIF.

      " Only requested operations are checked, the others stay initial
      APPEND VALUE #(
          %tky                        = key-%tky
          %update                     = COND #( WHEN requested_authorizations-%update = if_abap_behv=>mk-on
                                                THEN zcl_prc_auth_run=>get_behv_authorization(
                                                         i_application_name = <ls_run>-ApplicationName
                                                         i_activity         = zcl_prc_auth_run=>co_activity-change ) )
          %delete                     = COND #( WHEN requested_authorizations-%delete = if_abap_behv=>mk-on
                                                THEN _delete_authorization( i_run_uuid         = key-uuid
                                                                            i_application_name = <ls_run>-ApplicationName ) )
          %action-triggerChangedEvent = COND #( WHEN requested_authorizations-%action-triggerChangedEvent = if_abap_behv=>mk-on
                                                THEN zcl_prc_auth_run=>get_behv_authorization(
                                                         i_application_name = <ls_run>-ApplicationName
                                                         i_activity         = zcl_prc_auth_run=>co_activity-change ) ) )
             TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD precheck_create.
    " Everybody may call create, the run name decides (ZPRC_RUN, activity 01).
    " The framework calls in privileged mode, so the check only applies to direct callers.
    cl_abap_behv_aux=>get_current_context( IMPORTING privileged = DATA(privileged) ).

    LOOP AT entities INTO DATA(entity).
      IF zcl_prc_auth_run=>is_authorized( i_application_name = entity-ApplicationName
                                          i_activity         = zcl_prc_auth_run=>co_activity-create ) = abap_false.
        APPEND VALUE #( %cid = entity-%cid ) TO failed-run.
        APPEND VALUE #( %cid = entity-%cid
                        %msg = new_message( id       = 'ZPRC_PROCESS_MESSAGE'
                                            number   = '003'
                                            severity = if_abap_behv_message=>severity-error
                                            v1       = entity-ApplicationName ) )
               TO reported-run.
        CONTINUE.
      ENDIF.

      DATA(field) = _get_engine_field( CORRESPONDING #( entity-%control ) ).
      IF privileged = abap_false AND field IS NOT INITIAL.
        APPEND VALUE #( %cid = entity-%cid ) TO failed-run.
        " Field &1 is set by ABAP-PRC and cannot be changed directly
        APPEND VALUE #( %cid = entity-%cid
                        %msg = new_message( id       = 'ZPRC_PROCESS_MESSAGE'
                                            number   = '034'
                                            severity = if_abap_behv_message=>severity-error
                                            v1       = field ) )
               TO reported-run.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD precheck_update.
    " The run job updates its run in privileged mode
    cl_abap_behv_aux=>get_current_context( IMPORTING privileged = DATA(privileged) ).
    IF privileged = abap_true.
      RETURN.
    ENDIF.

    LOOP AT entities INTO DATA(entity).
      DATA(field) = _get_engine_field( entity-%control ).
      IF field IS NOT INITIAL.
        APPEND VALUE #( %tky = entity-%tky
                        %cid = entity-%cid_ref ) TO failed-run.
        " Field &1 is set by ABAP-PRC and cannot be changed directly
        APPEND VALUE #( %tky = entity-%tky
                        %cid = entity-%cid_ref
                        %msg = new_message( id       = 'ZPRC_PROCESS_MESSAGE'
                                            number   = '034'
                                            severity = if_abap_behv_message=>severity-error
                                            v1       = field ) )
               TO reported-run.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD precheck_create_parameter.
    " The parameters document how the run was started: written by the run job in privileged mode
    cl_abap_behv_aux=>get_current_context( IMPORTING privileged = DATA(privileged) ).
    IF privileged = abap_true.
      RETURN.
    ENDIF.

    LOOP AT entities INTO DATA(entity).
      LOOP AT entity-%target INTO DATA(parameter).
        APPEND VALUE #( %cid = parameter-%cid ) TO failed-runparameter.
        " Field &1 is set by ABAP-PRC and cannot be changed directly
        APPEND VALUE #( %cid = parameter-%cid
                        %msg = new_message( id       = 'ZPRC_PROCESS_MESSAGE'
                                            number   = '034'
                                            severity = if_abap_behv_message=>severity-error
                                            v1       = 'ParameterName' ) )
               TO reported-runparameter.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD _get_engine_field.
    r_field = COND #( WHEN i_control-ExecutionStatus  = if_abap_behv=>mk-on THEN `ExecutionStatus`
                      WHEN i_control-CreatedBy        = if_abap_behv=>mk-on THEN `CreatedBy`
                      WHEN i_control-JobStart         = if_abap_behv=>mk-on THEN `JobStart`
                      WHEN i_control-JobEnd           = if_abap_behv=>mk-on THEN `JobEnd`
                      WHEN i_control-JobID            = if_abap_behv=>mk-on THEN `JobID`
                      WHEN i_control-JobCount         = if_abap_behv=>mk-on THEN `JobCount`
                      WHEN i_control-JobClassName     = if_abap_behv=>mk-on THEN `JobClassName`
                      WHEN i_control-Simulation       = if_abap_behv=>mk-on THEN `Simulation` ##NO_TEXT
                      WHEN i_control-TotalNumber      = if_abap_behv=>mk-on THEN `TotalNumber`
                      WHEN i_control-MessageClass     = if_abap_behv=>mk-on THEN `MessageClass`
                      WHEN i_control-MessageNumber    = if_abap_behv=>mk-on THEN `MessageNumber`
                      WHEN i_control-MessageVariable1 = if_abap_behv=>mk-on THEN `MessageVariable1`
                      WHEN i_control-MessageVariable2 = if_abap_behv=>mk-on THEN `MessageVariable2`
                      WHEN i_control-MessageVariable3 = if_abap_behv=>mk-on THEN `MessageVariable3`
                      WHEN i_control-MessageVariable4 = if_abap_behv=>mk-on THEN `MessageVariable4`
                      WHEN i_control-MessageText      = if_abap_behv=>mk-on THEN `MessageText` ).
  ENDMETHOD.

  METHOD precheck_initiaterun.
    " Same check as for create, based on the run name of the parameter
    LOOP AT keys INTO DATA(key).
      IF zcl_prc_auth_run=>is_authorized( i_application_name = key-%param-applicationName
                                          i_activity         = zcl_prc_auth_run=>co_activity-create ) = abap_false.
        APPEND VALUE #( %cid = key-%cid ) TO failed-run.
        APPEND VALUE #( %cid = key-%cid
                        %msg = new_message( id       = 'ZPRC_PROCESS_MESSAGE'
                                            number   = '003'
                                            severity = if_abap_behv_message=>severity-error
                                            v1       = key-%param-applicationName ) )
               TO reported-run.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD initiateRun.
    DATA parameters TYPE cl_apj_rt_api=>tt_job_parameter_value.

    LOOP AT keys INTO DATA(key).
      DATA(error) = VALUE symsg( ).
      zcl_prc_select_options=>to_job_parameters( EXPORTING i_json       = key-%param-selectOptionString
                                                 IMPORTING e_parameters = parameters
                                                           e_error      = error ).

      " Check before the run exists: a job that cannot be scheduled in the save
      " aborts the whole LUW of the caller.
      " Via the scheduler: an ABAP Cloud caller may not check a Standard ABAP template
      DATA(template_name) = CONV cl_apj_rt_api=>ty_template_name( key-%param-jobTemplateName ).
      DATA(scheduler) = zcl_prc_job_scheduler=>get( ).
      TRY.
          IF error IS NOT INITIAL.
            " Rejected already: the selection
          ELSEIF scheduler->can_schedule( template_name ) = abap_false.
            " Job template &1 does not exist or you are not authorized to schedule it
            error = VALUE #( msgid = 'ZPRC_RUN' msgno = '010' msgv1 = key-%param-jobTemplateName ).
          ELSE.
            " Without the parameters of the template (S/4HANA 2023) the check is skipped;
            " an unknown parameter then only fails when the job is scheduled
            scheduler->get_template_parameters( EXPORTING i_template_name = template_name
                                                IMPORTING e_supported     = DATA(supported)
                                                          e_names         = DATA(template_parameters) ).
            IF supported = abap_true.
              " P_UUID is added by the framework below
              LOOP AT parameters INTO DATA(parameter) WHERE name <> zif_prc_run=>co_parameter-p_uuid.
                IF NOT line_exists( template_parameters[ table_line = CONV string( parameter-name ) ] ).
                  " Parameter &1 is not defined in job &2
                  error = VALUE #( msgid = 'ZPRC_RUN' msgno = '001'
                                   msgv1 = parameter-name msgv2 = key-%param-jobTemplateName ).
                  EXIT.
                ENDIF.
              ENDLOOP.
            ENDIF.
          ENDIF.
        CATCH cx_apj_rt.
          " Job template &1 does not exist or you are not authorized to schedule it
          error = VALUE #( msgid = 'ZPRC_RUN' msgno = '010' msgv1 = key-%param-jobTemplateName ).
      ENDTRY.

      IF error IS INITIAL.
        MODIFY ENTITIES OF zr_prc_runtp
               IN LOCAL MODE
               ENTITY Run
               CREATE FIELDS ( ExecutionStatus ApplicationName JobName CreatedBy )
               WITH VALUE #( ( %cid            = key-%cid
                               ExecutionStatus = zif_prc_run=>co_execution_status-planned
                               ApplicationName = key-%param-applicationName
                               JobName         = key-%param-jobName
                               " Already here: a job that aborts before it takes over the run
                               " notifies this user
                               CreatedBy       = sy-uname ) )
               FAILED DATA(create_failed)
               REPORTED DATA(create_reported)
               MAPPED DATA(create_mapped).
        IF create_failed IS NOT INITIAL OR create_mapped-run IS INITIAL.
          " The run could not be created (run name &1)
          error = VALUE #( msgid = 'ZPRC_RUN' msgno = '011' msgv1 = key-%param-applicationName ).
        ENDIF.
      ENDIF.

      IF error IS NOT INITIAL.
        APPEND VALUE #( %cid        = key-%cid
                        %fail-cause = if_abap_behv=>cause-unspecific ) TO failed-run.
        APPEND VALUE #( %cid = key-%cid
                        %msg = new_message( id       = error-msgid
                                            number   = error-msgno
                                            severity = if_abap_behv_message=>severity-error
                                            v1       = error-msgv1
                                            v2       = error-msgv2 ) ) TO reported-run.
        " The cause from the create (e.g. a check), if there is one
        LOOP AT create_reported-run INTO DATA(cause) WHERE %msg IS BOUND.
          APPEND VALUE #( %cid = key-%cid %msg = cause-%msg ) TO reported-run.
        ENDLOOP.
        CLEAR create_reported.
        CONTINUE.
      ENDIF.

      " Mapped to the caller's %cid, so a caller can address the new run
      DATA(run_uuid) = create_mapped-run[ 1 ]-uuid.
      APPEND VALUE #( %cid = key-%cid
                      uuid = run_uuid ) TO mapped-run.

      APPEND VALUE #( name    = zif_prc_run=>co_parameter-p_uuid
                      t_value = VALUE #( ( low = run_uuid sign = 'I' option = 'EQ' ) ) ) TO parameters.

      APPEND VALUE #( run_uuid          = run_uuid
                      job_template_name = key-%param-jobTemplateName
                      job_name          = key-%param-jobName
                      parameter         = parameters ) TO lcl_buffer=>initiate_run.
    ENDLOOP.
  ENDMETHOD.

  METHOD _delete_authorization.
    r_result = zcl_prc_auth_run=>get_behv_authorization( i_application_name = i_application_name
                                                         i_activity         = zcl_prc_auth_run=>co_activity-delete ).
    IF r_result = if_abap_behv=>auth-unauthorized.
      RETURN.
    ENDIF.

    SELECT DISTINCT process_name FROM zprc_proc_object
      WHERE run_uuid = @i_run_uuid
      INTO TABLE @DATA(process_names).
    LOOP AT process_names INTO DATA(process_name).
      IF zcl_prc_auth_process=>is_authorized( i_process_name = process_name-process_name
                                              i_activity     = zcl_prc_auth_process=>co_activity-delete ) = abap_false.
        r_result = if_abap_behv=>auth-unauthorized.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD triggerChangedEvent.
    LOOP AT keys INTO DATA(key).
      APPEND key-uuid TO lcl_buffer=>trigger_changed_event.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.

"! Saver with FAILED in the late save: a job that cannot be scheduled aborts the LUW
CLASS lsc_saver DEFINITION INHERITING FROM cl_abap_behavior_saver_failed.
  PROTECTED SECTION.
    METHODS save_modified REDEFINITION.
    METHODS cleanup       REDEFINITION.
ENDCLASS.

CLASS lsc_saver IMPLEMENTATION.
  METHOD save_modified.
    " A deleted run takes its processed objects with their steps and messages along
    " (authorization: ZPRC_PROC 06 for their processes, see _DELETE_AUTHORIZATION).
    " Each object is locked like in the processing engine: an object in processing
    " fails the whole delete.
    IF delete-run IS NOT INITIAL.
      DATA deleted_runs TYPE RANGE OF sysuuid_x16.
      deleted_runs = VALUE #( FOR d IN delete-run ( sign = 'I' option = 'EQ' low = d-uuid ) ).
      SELECT uuid, run_uuid FROM zprc_proc_object
        WHERE run_uuid IN @deleted_runs
        INTO TABLE @DATA(run_objects).
      DATA(all_locked) = abap_true.
      LOOP AT run_objects INTO DATA(run_object).
        TRY.
            DATA(locked) = zcl_prc_object_lock=>enqueue( run_object-uuid ).
          CATCH cx_abap_lock_failure.
            locked = abap_false.
        ENDTRY.
        IF locked = abap_false.
          all_locked = abap_false.
          APPEND VALUE #( %key-UUID = run_object-run_uuid ) TO failed-run.
          " Processed object is locked by another user or process
          APPEND VALUE #( %key-UUID = run_object-run_uuid
                          %msg      = new_message( id       = 'ZPRC_PROCESS_MESSAGE'
                                                   number   = '009'
                                                   severity = if_abap_behv_message=>severity-error ) )
                 TO reported-run.
        ENDIF.
      ENDLOOP.
      IF all_locked = abap_true AND run_objects IS NOT INITIAL.
        DELETE FROM zprc_proc_msg  WHERE processed_object_uuid IN ( SELECT uuid FROM zprc_proc_object WHERE run_uuid IN @deleted_runs ).
        DELETE FROM zprc_proc_step WHERE processed_object_uuid IN ( SELECT uuid FROM zprc_proc_object WHERE run_uuid IN @deleted_runs ).
        DELETE FROM zprc_proc_object WHERE run_uuid IN @deleted_runs.
      ENDIF.
    ENDIF.

    LOOP AT lcl_buffer=>initiate_run INTO DATA(job).
      " Only for runs created in this save - a second safeguard besides CLEANUP
      " against entries of a rolled-back initiateRun
      IF NOT line_exists( create-run[ KEY id uuid = job-run_uuid ] ).
        CONTINUE.
      ENDIF.
      TRY.
          " No commit inside: the job becomes visible to the scheduler with the commit
          " of this LUW, together with the run (no race with _initialize_run)
          zcl_prc_job_scheduler=>get( )->schedule_immediately( i_template_name = CONV #( job-job_template_name )
                                                               i_job_text      = job-job_name
                                                               i_parameters    = job-parameter ).
        CATCH cx_apj_rt INTO DATA(scheduling_error).
          " Template, authorization and parameters are checked in initiateRun; what is left are
          " technical errors. The run is reported as failed: the whole LUW is aborted, so no run
          " is saved without its job. The message belongs to the run - with %other, RAP cannot
          " determine the aborted BO and the request fails with CX_ABAP_BEHVDESCR.
          DATA(text) = scheduling_error->get_text( ).
          DATA(previous) = scheduling_error->previous.
          WHILE previous IS BOUND.
            text = |{ text } - { previous->get_text( ) }|.
            previous = previous->previous.
          ENDWHILE.

          " Message variables lose trailing blanks: split at word boundaries,
          " the blank between two words starts the next variable
          DATA variables TYPE STANDARD TABLE OF symsgv WITH EMPTY KEY.
          CLEAR variables.
          DATA(part) = ``.
          SPLIT text AT space INTO TABLE DATA(words).
          LOOP AT words INTO DATA(word) WHERE table_line IS NOT INITIAL.
            DATA(extended) = COND string( WHEN part IS NOT INITIAL THEN |{ part } { word }|
                                          WHEN variables IS INITIAL THEN word
                                          ELSE | { word }| ).
            IF strlen( extended ) > 50 AND part IS NOT INITIAL.
              APPEND CONV #( part ) TO variables.
              part = | { word }|.
            ELSE.
              part = extended.
            ENDIF.
          ENDLOOP.
          APPEND CONV #( part ) TO variables.

          APPEND VALUE #( %key-UUID = job-run_uuid ) TO failed-run.
          " Job template &1 could not be scheduled: &2&3&4
          APPEND VALUE #( %key-UUID = job-run_uuid
                          %msg      = new_message( id       = 'ZPRC_RUN'
                                                   number   = '009'
                                                   severity = if_abap_behv_message=>severity-error
                                                   v1       = job-job_template_name
                                                   v2       = VALUE #( variables[ 1 ] OPTIONAL )
                                                   v3       = VALUE #( variables[ 2 ] OPTIONAL )
                                                   v4       = VALUE #( variables[ 3 ] OPTIONAL ) ) )
                 TO reported-run.
      ENDTRY.
    ENDLOOP.

    IF update-run IS NOT INITIAL OR lcl_buffer=>trigger_changed_event IS NOT INITIAL.
      TRY.
          " Same type as ZBP_R_PRC_RUNEXT=>TT_UUIDS - the dynamic call needs a compatible table
          DATA changed    TYPE STANDARD TABLE OF sysuuid_x16 WITH EMPTY KEY.
          DATA progressed TYPE STANDARD TABLE OF sysuuid_x16 WITH EMPTY KEY.
          changed    = VALUE #( FOR k IN update-run ( k-uuid ) ).
          progressed = VALUE #( FOR uuid IN lcl_buffer=>trigger_changed_event ( uuid ) ).

          " Dynamic: the event raiser exists only from 2025 (package ZABAP_PRC_EVENTS_SE_2025).
          " The parameter name is not checked by the compiler - keep it in sync with the class.
          IF changed IS NOT INITIAL.
            CALL METHOD ('ZBP_R_PRC_RUNEXT')=>('RAISE_RUN')
              EXPORTING i_uuids = changed.
          ENDIF.
          IF progressed IS NOT INITIAL.
            CALL METHOD ('ZBP_R_PRC_RUNEXT')=>('RAISE_RUN_PROGRESS')
              EXPORTING i_uuids = progressed.
          ENDIF.

        CATCH cx_sy_dyn_call_illegal_class
              cx_sy_dyn_call_illegal_method ##NO_HANDLER.
          " nothing to do, the event raiser class is not available in this installation
      ENDTRY.
    ENDIF.
  ENDMETHOD.

  METHOD cleanup.
    " After every save and after ROLLBACK ENTITIES (BDEF: and cleanup). Not in
    " CLEANUP_FINALIZE: that runs after a failed check, although the LUW goes on and a
    " corrected save still needs the jobs of initiateRun.
    lcl_buffer=>clear( ).
  ENDMETHOD.

ENDCLASS.
