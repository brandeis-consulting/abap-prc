"! Work for the save, collected by the actions. Named like the action that fills it.
"! Cleared by the saver's CLEANUP - after every save and after ROLLBACK ENTITIES,
"! so nothing of a rolled-back LUW reaches a later save in the same session.
CLASS lcl_buffer DEFINITION FINAL.
  PUBLIC SECTION.
    TYPES tt_uuids TYPE STANDARD TABLE OF zr_prc_processedobjecttp-uuid WITH EMPTY KEY.

    "! Objects to schedule via bgPF in the save
    CLASS-DATA resume_processing     TYPE tt_uuids.
    "! Objects whose changed event is raised in the save, without a change of their own
    CLASS-DATA trigger_changed_event TYPE tt_uuids.

    CLASS-METHODS clear.
ENDCLASS.


CLASS lcl_buffer IMPLEMENTATION.
  METHOD clear.
    CLEAR: resume_processing, trigger_changed_event.
  ENDMETHOD.
ENDCLASS.


CLASS lhc_ProcessedObject DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION
      IMPORTING keys REQUEST requested_authorizations FOR ProcessedObject RESULT result.
    METHODS lock FOR LOCK IMPORTING keys FOR LOCK ProcessedObject.
    METHODS precheck_createprocessedobject FOR PRECHECK IMPORTING keys FOR ACTION ProcessedObject~createProcessedObject.
    METHODS createProcessedObject FOR MODIFY IMPORTING keys FOR ACTION ProcessedObject~createProcessedObject.
    METHODS resumeProcessing FOR MODIFY IMPORTING keys FOR ACTION ProcessedObject~resumeProcessing.
    METHODS triggerChangedEvent FOR MODIFY IMPORTING keys FOR ACTION ProcessedObject~triggerChangedEvent.
    METHODS get_instance_features FOR INSTANCE FEATURES IMPORTING keys REQUEST requested_features FOR ProcessedObject RESULT result.

    METHODS precheck_update FOR PRECHECK IMPORTING entities FOR UPDATE ProcessedObject.

    TYPES ty_object_update TYPE STRUCTURE FOR UPDATE zr_prc_processedobjecttp\\ProcessedObject.
    TYPES tt_run_uuids     TYPE STANDARD TABLE OF zr_prc_processedobjecttp-RunUUID WITH EMPTY KEY.

    "! First of the requested fields that only the processing engine sets; initial if there is
    "! none. Fields of extensions are not in the list.
    METHODS _get_engine_field IMPORTING i_control      TYPE ty_object_update-%control
                              RETURNING VALUE(r_field) TYPE string.

    "! Those of the runs the caller may add objects to: the run exists, also if it was only
    "! created in the current LUW, and the caller may start runs of its application (ZPRC_RUN 01).
    METHODS _get_allowed_runs IMPORTING i_run_uuids   TYPE tt_run_uuids
                              RETURNING VALUE(r_runs) TYPE tt_run_uuids.
ENDCLASS.


CLASS lhc_ProcessedObject IMPLEMENTATION.
  METHOD get_instance_authorizations.
    READ ENTITIES OF ZR_PRC_ProcessedObjectTP IN LOCAL MODE
         ENTITY ProcessedObject
         FIELDS ( ProcessName )
         WITH CORRESPONDING #( keys )
         RESULT DATA(lt_processed_objects)
         FAILED failed.

    LOOP AT keys INTO DATA(key).
      ASSIGN lt_processed_objects[ KEY id
                                   uuid = key-uuid ] TO FIELD-SYMBOL(<ls_po>).
      IF sy-subrc <> 0.
        " Instance not readable: deny all requested operations
        APPEND VALUE #( %tky                        = key-%tky
                        %update                     = if_abap_behv=>auth-unauthorized
                        %delete                     = if_abap_behv=>auth-unauthorized
                        %action-resumeProcessing    = if_abap_behv=>auth-unauthorized
                        %action-triggerChangedEvent = if_abap_behv=>auth-unauthorized )
               TO result.
        CONTINUE.
      ENDIF.

      " Only requested operations are checked, the others stay initial
      APPEND VALUE #(
          %tky                        = key-%tky
          %update                     = COND #( WHEN requested_authorizations-%update = if_abap_behv=>mk-on
                                                THEN zcl_prc_auth_process=>get_behv_authorization(
                                                         i_process_name = <ls_po>-ProcessName
                                                         i_activity     = zcl_prc_auth_process=>co_activity-change ) )
          %delete                     = COND #( WHEN requested_authorizations-%delete = if_abap_behv=>mk-on
                                                THEN zcl_prc_auth_process=>get_behv_authorization(
                                                         i_process_name = <ls_po>-ProcessName
                                                         i_activity     = zcl_prc_auth_process=>co_activity-delete ) )
          %action-resumeProcessing    = COND #( WHEN requested_authorizations-%action-resumeProcessing = if_abap_behv=>mk-on
                                                THEN zcl_prc_auth_process=>get_behv_authorization(
                                                         i_process_name = <ls_po>-ProcessName
                                                         i_activity     = zcl_prc_auth_process=>co_activity-execute ) )
          %action-triggerChangedEvent = COND #( WHEN requested_authorizations-%action-triggerChangedEvent = if_abap_behv=>mk-on
                                                THEN zcl_prc_auth_process=>get_behv_authorization(
                                                         i_process_name = <ls_po>-ProcessName
                                                         i_activity     = zcl_prc_auth_process=>co_activity-change ) ) )
             TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD lock.
    " Same lock as the processing engine, so BO and engine collide
    LOOP AT keys INTO DATA(key).
      TRY.
          IF zcl_prc_object_lock=>enqueue( key-UUID ) = abap_true.
            CONTINUE.
          ENDIF.
          DATA(message) = new_message( id       = 'ZPRC_PROCESS_MESSAGE'
                                       number   = '009'
                                       severity = if_abap_behv_message=>severity-error ).
        CATCH cx_abap_lock_failure.
          message = new_message( id       = 'ZPRC_PROCESS_MESSAGE'
                                 number   = '010'
                                 severity = if_abap_behv_message=>severity-error
                                 v1       = zcl_prc_object_lock=>co_lock_object ).
      ENDTRY.

      " RAP accepts only LOCKED as cause of a failed lock
      APPEND VALUE #( UUID        = key-UUID
                      %fail-cause = if_abap_behv=>cause-locked ) TO failed-processedobject.
      APPEND VALUE #( UUID = key-UUID
                      %msg = message ) TO reported-processedobject.
    ENDLOOP.
  ENDMETHOD.

  METHOD precheck_createprocessedobject.
    " Everybody may call the action, the process name decides (ZPRC_PROC, activity 01).
    " Privileged callers pass, because ZPRC_PROC is in the authorization context.
    " The run is checked for all others only: the run job is privileged and passes its own run.
    cl_abap_behv_aux=>get_current_context( IMPORTING privileged = DATA(privileged) ).
    IF privileged = abap_false.
      DATA(allowed_runs) = _get_allowed_runs( VALUE #( FOR k IN keys ( k-%param-runUUID ) ) ).
    ENDIF.

    LOOP AT keys INTO DATA(key).
      IF zcl_prc_auth_process=>is_authorized( i_process_name = key-%param-processName
                                              i_activity     = zcl_prc_auth_process=>co_activity-create ) = abap_false.
        APPEND VALUE #( %cid = key-%cid ) TO failed-processedobject.
        APPEND VALUE #( %cid = key-%cid
                        %msg = new_message( id       = 'ZPRC_PROCESS_MESSAGE'
                                            number   = '004'
                                            severity = if_abap_behv_message=>severity-error
                                            v1       = key-%param-processName ) )
               TO reported-processedobject.
        CONTINUE.
      ENDIF.

      IF     privileged = abap_false
         AND key-%param-runUUID IS NOT INITIAL
         AND NOT line_exists( allowed_runs[ table_line = key-%param-runUUID ] ).
        APPEND VALUE #( %cid = key-%cid ) TO failed-processedobject.
        " One message for both reasons: it does not tell whether a run exists
        APPEND VALUE #( %cid = key-%cid
                        %msg = new_message( id       = 'ZPRC_PROCESS_MESSAGE'
                                            number   = '031'
                                            severity = if_abap_behv_message=>severity-error
                                            v1       = key-%param-runUUID ) )
               TO reported-processedobject.
        CONTINUE.
      ENDIF.

      " The process class must be loadable, the save phase must not fail on it.
      " Via the loader: a syntax error is reported here instead of a short dump of the caller.
      zcl_prc_process_loader=>get_process( EXPORTING i_class_name = key-%param-factoryClassName
                                           IMPORTING e_error      = DATA(ls_error) ).
      IF ls_error IS INITIAL.
        " Process name and class are data of the caller: checked for privileged callers as well
        ls_error = zcl_prc_process_loader=>check_process_name( i_class_name   = key-%param-factoryClassName
                                                               i_process_name = key-%param-processName ).
      ENDIF.
      IF ls_error IS NOT INITIAL.
        APPEND VALUE #( %cid = key-%cid ) TO failed-processedobject.
        " Process class &1 cannot be loaded / belongs to another process
        APPEND VALUE #( %cid = key-%cid
                        %msg = new_message( id       = ls_error-msgid
                                            number   = ls_error-msgno
                                            severity = if_abap_behv_message=>severity-error
                                            v1       = ls_error-msgv1
                                            v2       = ls_error-msgv2
                                            v3       = ls_error-msgv3
                                            v4       = ls_error-msgv4 ) )
               TO reported-processedobject.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD precheck_update.
    " The processing engine does not update by EML; other writers need PRIVILEGED
    cl_abap_behv_aux=>get_current_context( IMPORTING privileged = DATA(privileged) ).
    IF privileged = abap_true.
      RETURN.
    ENDIF.

    LOOP AT entities INTO DATA(entity).
      DATA(field) = _get_engine_field( entity-%control ).
      IF field IS NOT INITIAL.
        APPEND VALUE #( %tky = entity-%tky
                        %cid = entity-%cid_ref ) TO failed-processedobject.
        " Field &1 is set by ABAP-PRC and cannot be changed directly
        APPEND VALUE #( %tky = entity-%tky
                        %cid = entity-%cid_ref
                        %msg = new_message( id       = 'ZPRC_PROCESS_MESSAGE'
                                            number   = '034'
                                            severity = if_abap_behv_message=>severity-error
                                            v1       = field ) )
               TO reported-processedobject.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD _get_engine_field.
    r_field = COND #( WHEN i_control-State                       = if_abap_behv=>mk-on THEN `State` ##NO_TEXT
                      WHEN i_control-PayloadJson                 = if_abap_behv=>mk-on THEN `PayloadJson`
                      WHEN i_control-MailAddress                 = if_abap_behv=>mk-on THEN `MailAddress`
                      WHEN i_control-RetryCount                  = if_abap_behv=>mk-on THEN `RetryCount`
                      WHEN i_control-RetryDateTime               = if_abap_behv=>mk-on THEN `RetryDateTime`
                      WHEN i_control-DoNotProcessBefore          = if_abap_behv=>mk-on THEN `DoNotProcessBefore`
                      WHEN i_control-LatestStepUUID              = if_abap_behv=>mk-on THEN `LatestStepUUID`
                      WHEN i_control-StepTotal                   = if_abap_behv=>mk-on THEN `StepTotal`
                      WHEN i_control-QueueID                     = if_abap_behv=>mk-on THEN `QueueID`
                      WHEN i_control-QueuePosition               = if_abap_behv=>mk-on THEN `QueuePosition`
                      WHEN i_control-ExternalProcessedObjectID   = if_abap_behv=>mk-on THEN `ExternalProcessedObjectID`
                      WHEN i_control-ExternalProcessedObjectUUID = if_abap_behv=>mk-on THEN `ExternalProcessedObjectUUID` ).
  ENDMETHOD.

  METHOD _get_allowed_runs.
    DATA(run_uuids) = i_run_uuids.
    DELETE run_uuids WHERE table_line IS INITIAL.
    SORT run_uuids BY table_line.
    DELETE ADJACENT DUPLICATES FROM run_uuids COMPARING table_line.
    IF run_uuids IS INITIAL.
      RETURN.
    ENDIF.

    " Privileged read: whether the caller may display the run does not matter here
    READ ENTITIES OF zr_prc_runtp PRIVILEGED
         ENTITY Run
         FIELDS ( ApplicationName )
         WITH VALUE #( FOR run_uuid IN run_uuids ( %key-uuid = run_uuid ) )
         RESULT DATA(runs).

    LOOP AT runs INTO DATA(run).
      IF zcl_prc_auth_run=>is_authorized( i_application_name = run-ApplicationName
                                          i_activity         = zcl_prc_auth_run=>co_activity-create ) = abap_true.
        APPEND run-uuid TO r_runs.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD createProcessedObject.
    DATA lt_create TYPE TABLE FOR CREATE zr_prc_ProcessedObjectTP\\ProcessedObject.

    LOOP AT keys ASSIGNING FIELD-SYMBOL(<ls_key>).
      APPEND VALUE #( %cid                        = <ls_key>-%cid
                      RunUUID                     = <ls_key>-%param-runUUID
                      ProcessName                 = <ls_key>-%param-processName
                      payloadJson                 = <ls_key>-%param-payloadJson
                      FactoryClassName            = <ls_key>-%param-factoryClassName
                      ExternalProcessedObjectID   = <ls_key>-%param-processedObject
                      ExternalProcessedObjectUUID = <ls_key>-%param-processedObjectUUID
                      MailAddress                 = <ls_key>-%param-mailAddress
                      DoNotProcessBefore          = <ls_key>-%param-doNotProcessBefore
                      queueID                     = <ls_key>-%param-queueID
                      queuePosition               = <ls_key>-%param-queuePosition
                      State                       = zif_prc_process=>co_start )
             TO lt_create.
    ENDLOOP.

    MODIFY ENTITIES OF zr_prc_ProcessedObjectTP
           IN LOCAL MODE
           ENTITY ProcessedObject
           CREATE FIELDS ( RunUUID ProcessName PayloadJson MailAddress DoNotProcessBefore QueueID QueuePosition
                           FactoryClassName State ExternalProcessedObjectID ExternalProcessedObjectUUID )
           WITH lt_create
           MAPPED   DATA(ls_mapped)
           FAILED   DATA(ls_failed)
           REPORTED DATA(ls_reported).

    mapped-ProcessedObject   = ls_mapped-ProcessedObject.
    failed-ProcessedObject   = ls_failed-ProcessedObject.
    reported-ProcessedObject = ls_reported-ProcessedObject.
  ENDMETHOD.

  METHOD resumeProcessing.
    " Collected until the save: several calls before one save must all be resumed
    lcl_buffer=>resume_processing = VALUE #( BASE lcl_buffer=>resume_processing FOR k IN keys
                                             ( k-uuid ) ).

    MODIFY ENTITIES OF ZR_PRC_ProcessedObjectTP IN LOCAL MODE
           ENTITY ProcessedObject UPDATE FIELDS ( RetryCount RetryDateTime )
           WITH VALUE #( FOR k IN keys
                         ( %key-uuid = k-uuid RetryCount = 0 RetryDateTime = 0 )  ).
  ENDMETHOD.

  METHOD triggerChangedEvent.
    lcl_buffer=>trigger_changed_event = VALUE #( BASE lcl_buffer=>trigger_changed_event FOR k IN keys ( k-uuid ) ).
  ENDMETHOD.

  METHOD get_instance_features.
    READ ENTITIES OF zr_prc_ProcessedObjectTP IN LOCAL MODE
         ENTITY ProcessedObject
         FIELDS ( State DoNotProcessBefore )
         WITH CORRESPONDING #( keys )
         RESULT DATA(lt_processed_objects)
         FAILED failed.

    GET TIME STAMP FIELD DATA(lv_current_timestamp).

    result = VALUE #(
        FOR ls_po IN lt_processed_objects
        ( %tky                     = ls_po-%tky
          %action-resumeProcessing = COND #( WHEN    ls_po-State              = zif_prc_process=>co_finished
                                                  OR ls_po-DoNotProcessBefore > lv_current_timestamp
                                             THEN if_abap_behv=>fc-o-disabled
                                             ELSE if_abap_behv=>fc-o-enabled ) ) ).
  ENDMETHOD.
ENDCLASS.


"! Saver with FAILED/REPORTED in save_modified: a resume that cannot be scheduled fails the save
CLASS lsc_ProcessedObject DEFINITION INHERITING FROM cl_abap_behavior_saver_failed.
  PROTECTED SECTION.
    METHODS save_modified REDEFINITION.
    METHODS cleanup       REDEFINITION.
ENDCLASS.


CLASS lsc_ProcessedObject IMPLEMENTATION.
  METHOD save_modified.
    " Same write path as the processing engine. The process class was checked in the
    " precheck of createProcessedObject; the writer loads it via the loader anyway.
    zcl_prc_db_writer=>create( )->save( i_create = create
                                        i_update = update
                                        i_delete = delete ).

    " Only objects that are part of this save (resumeProcessing updates them) - a second
    " safeguard besides CLEANUP against entries of a rolled-back LUW
    DATA resume TYPE lcl_buffer=>tt_uuids.
    LOOP AT lcl_buffer=>resume_processing INTO DATA(candidate).
      IF line_exists( update-processedobject[ KEY id uuid = candidate ] ).
        APPEND candidate TO resume.
      ENDIF.
    ENDLOOP.
    " Several calls before one save may contain the same object: resumed once
    SORT resume BY table_line.
    DELETE ADJACENT DUPLICATES FROM resume COMPARING table_line.

    IF resume IS NOT INITIAL.
      TRY.
          zcl_prc_processing_api=>get_instance( )->process_asynchronously_bgpf(
              VALUE #( FOR k IN resume
                       ( selname = zcl_prc_retry_job=>co_parameter-uuid sign = 'I' option = 'EQ' low = k ) ) ).
        CATCH cx_bgmc INTO FINAL(bgmc_error).
          " Resume asked for processing now - if it cannot be scheduled, the save fails
          " and the caller sees why, instead of an object silently waiting for the retry job
          LOOP AT resume INTO FINAL(uuid).
            APPEND VALUE #( UUID        = uuid
                            %fail-cause = if_abap_behv=>cause-unspecific ) TO failed-processedobject.
            APPEND VALUE #( UUID = uuid
                            %msg = new_message_with_text( severity = if_abap_behv_message=>severity-error
                                                          text     = bgmc_error->get_text( ) ) )
                   TO reported-processedobject.
          ENDLOOP.
      ENDTRY.
    ENDIF.

    TRY.
        " Changed objects plus objects whose event was triggered explicitly
        DATA(event_uuids) = VALUE lcl_buffer=>tt_uuids( BASE VALUE #( FOR l IN update-processedobject ( l-uuid ) )
                                                        FOR u IN lcl_buffer=>trigger_changed_event ( u ) ).
        IF event_uuids IS NOT INITIAL.
          " Dynamic: the event raiser exists only from 2025 (package ZABAP_PRC_EVENTS_SE_2025).
          " The parameter name is not checked by the compiler - keep it in sync with the class.
          CALL METHOD ('ZBP_R_PRC_PROCESSEDOBJECTEXT')=>raise_processed_object
            EXPORTING i_uuids = event_uuids.
        ENDIF.
      CATCH cx_sy_dyn_call_illegal_class
            cx_sy_dyn_call_illegal_method ##NO_HANDLER.
        " nothing to do, the event raiser class is not available in this installation
    ENDTRY.
  ENDMETHOD.

  METHOD cleanup.
    " After every save and after ROLLBACK ENTITIES (BDEF: and cleanup)
    lcl_buffer=>clear( ).
  ENDMETHOD.
ENDCLASS.
