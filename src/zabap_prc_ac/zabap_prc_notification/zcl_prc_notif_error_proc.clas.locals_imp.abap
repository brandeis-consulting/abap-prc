"! Prepare step: reads the objects with errors of the group and puts the mail
"! into the payload. Without objects with errors the notification is finished.
CLASS lcl_prepare DEFINITION INHERITING FROM zcl_prc_transition_handlr_base FINAL.
  PUBLIC SECTION.
    "! @parameter i_language | Language of the mail; default: logon language of the user the
    "!                         step runs under. A repeated send step sends the prepared mail.
    METHODS constructor IMPORTING i_language TYPE spras DEFAULT sy-langu.

  PROTECTED SECTION.
    METHODS perform_transition REDEFINITION.
    METHODS get_success_message REDEFINITION.

  PRIVATE SECTION.
    TYPES: BEGIN OF ty_header,
             step_uuid TYPE sysuuid_x16,
             text      TYPE string,
           END OF ty_header,
           tt_headers TYPE HASHED TABLE OF ty_header WITH UNIQUE KEY step_uuid,
           tt_steps   TYPE RANGE OF sysuuid_x16.

    DATA m_language     TYPE spras.
    DATA m_count        TYPE i.
    DATA m_process_name TYPE zprc_process_name.

    "! Header messages of the steps in the logon language, as the apps show them.
    METHODS headers_of IMPORTING i_steps          TYPE tt_steps
                       RETURNING VALUE(r_headers) TYPE tt_headers.
ENDCLASS.


CLASS lcl_prepare IMPLEMENTATION.

  METHOD constructor.
    super->constructor( ).
    m_language = i_language.
  ENDMETHOD.

  METHOD perform_transition.
    DATA ls_payload TYPE zcl_prc_notification=>ty_payload.
    DATA lv_mail    TYPE zprc_mail_address.
    DATA lt_rows    TYPE zcl_prc_notification=>tt_rows.

    IF zcl_prc_notification=>payload_from_json( EXPORTING i_json    = c_payload_json
                                                IMPORTING e_payload = ls_payload ) = abap_false
       OR ls_payload-process_name IS INITIAL
       OR ls_payload-mail_address IS INITIAL.
      MESSAGE e007(zprc_notification) INTO DATA(lv_dummy) ##NEEDED.
      get_message_handler( )->add_message_from_sy( ).
    ENDIF.

    m_process_name = ls_payload-process_name.
    lv_mail = ls_payload-mail_address.

    " MessageText = header of the latest step in the language it was processed in.
    " Privileged: the notification is a framework function and runs as the job user
    " (e.g. retry job, ZPRC_PROC activity 16 only); the recipient is the mail address
    " stored at the objects. Without it, the DCL (activity 03) would silently find
    " nothing and the notification would end as finished without a mail.
    " Objects of a simulation run are reported by the run notification only. Objects that
    " ended with an error are FINISHED: nothing to resume.
    SELECT FROM ZI_PRC_ProcessedObject WITH PRIVILEGED ACCESS
      FIELDS UUID, LatestStepUUID, ExternalProcessedObjectID, MessageText, LastChangedAt
      WHERE ProcessName     = @ls_payload-process_name
        AND MailAddress     = @lv_mail
        AND MessageSeverity = 'E'
        AND State          <> @zif_prc_process=>co_finished
        AND ( Simulation IS NULL OR Simulation = @abap_false )
      ORDER BY LastChangedAt DESCENDING
      INTO TABLE @DATA(lt_objects).

    m_count = lines( lt_objects ).
    IF m_count = 0.
      r_new_state = zif_prc_process=>co_finished.
      RETURN.
    ENDIF.

    DATA(lv_launchpad_url) = zcl_prc_notification=>launchpad_url( ).
    IF lv_launchpad_url IS INITIAL.
      MESSAGE w008(zprc_notification) INTO lv_dummy.
      get_message_handler( )->add_message_from_sy( ).
    ENDIF.

    DATA(lt_headers) = headers_of( VALUE #( FOR ls_shown IN lt_objects TO zcl_prc_notification=>co_max_rows
                                            ( sign = 'I' option = 'EQ' low = ls_shown-LatestStepUUID ) ) ).

    LOOP AT lt_objects INTO DATA(ls_object) TO zcl_prc_notification=>co_max_rows.
      DATA(lv_message) = VALUE #( lt_headers[ step_uuid = ls_object-LatestStepUUID ]-text
                                  DEFAULT CONV string( ls_object-MessageText ) ).
      APPEND VALUE #( ( zcl_prc_notification=>html_link(
                            i_launchpad_url = lv_launchpad_url
                            i_intent        = `ABAP_PRC_ProcessedObject-show`
                            i_parameters    = |UUID={ zcl_prc_notification=>uuid_text( ls_object-UUID ) }|
                            i_text          = ls_object-ExternalProcessedObjectID ) )
                      ( zcl_prc_notification=>html( lv_message ) )
                      ( zcl_prc_notification=>html( zcl_prc_notification=>timestamp_text( ls_object-LastChangedAt ) ) ) )
             TO lt_rows.
    ENDLOOP.

    DATA(lo_texts) = NEW zcl_prc_texts( m_language ).
    DATA(lv_intro) = lo_texts->get( i_text   = zcl_prc_texts=>co_text-error_intro
                                    i_value1 = zcl_prc_notification=>html( m_process_name ) ).
    DATA(lv_content) = |<p>{ lv_intro }</p>| &&
                       zcl_prc_notification=>html_table(
                           i_header = VALUE #( ( lo_texts->get( zcl_prc_texts=>co_text-object ) )
                                               ( lo_texts->get( zcl_prc_texts=>co_text-message ) )
                                               ( lo_texts->get( zcl_prc_texts=>co_text-last_processed ) ) )
                           i_rows   = lt_rows ).
    IF m_count > zcl_prc_notification=>co_max_rows.
      DATA(lv_more) = lo_texts->get( i_text   = zcl_prc_texts=>co_text-more_objects
                                     i_value1 = |{ m_count - zcl_prc_notification=>co_max_rows }| ).
      lv_content &&= |<p>{ lv_more }</p>|.
    ENDIF.
    lv_content &&= |<p>| && zcl_prc_notification=>html_link(
                                  i_launchpad_url = lv_launchpad_url
                                  i_intent        = `ABAP_PRC_ProcessedObject-show`
                                  i_parameters    = |ProcessName={ m_process_name }&MessageSeverity=E|
                                  i_text          = lo_texts->get( zcl_prc_texts=>co_text-show_objects ) ) &&
                   |<br/>| && zcl_prc_notification=>html_link(
                                  i_launchpad_url = lv_launchpad_url
                                  i_intent        = `ABAP_PRC_ProcessedMessage-show`
                                  i_parameters    = |ProcessName={ m_process_name }&MessageSeverity=E&HasAffectedObjects=true|
                                  i_text          = lo_texts->get( zcl_prc_texts=>co_text-show_messages ) ) &&
                   |</p><p>{ lo_texts->get( zcl_prc_texts=>co_text-action_required ) }</p>|.

    ls_payload-notification = VALUE #(
        recipient = ls_payload-mail_address
        subject   = lo_texts->get( i_text   = zcl_prc_texts=>co_text-error_subject
                                   i_value1 = |{ m_count }|
                                   i_value2 = |{ m_process_name }| )
        body_html = zcl_prc_notification=>html_document(
                        i_headline = lo_texts->get( i_text   = zcl_prc_texts=>co_text-error_headline
                                                    i_value1 = |{ m_process_name }| )
                        i_content  = lv_content
                        i_language = m_language ) ).

    c_payload_json = zcl_prc_notification=>payload_to_json( ls_payload ).
    r_new_state = zcl_prc_notification=>co_prepared.
  ENDMETHOD.

  METHOD headers_of.
    IF i_steps IS INITIAL.
      RETURN.
    ENDIF.

    SELECT FROM ZI_PRC_ProcessedMessage WITH PRIVILEGED ACCESS
      FIELDS ProcessedStepUUID, MessageClass, MessageNumber, MessageVariable1, MessageVariable2,
             MessageVariable3, MessageVariable4, MessageText
      WHERE ProcessedStepUUID IN @i_steps
        AND IsHeader           = @abap_true
      INTO TABLE @DATA(headers).

    LOOP AT headers INTO DATA(header).
      INSERT VALUE #( step_uuid = header-ProcessedStepUUID
                      text      = zcl_prc_message_text=>translate(
                                      i_message     = VALUE #( msgid = header-MessageClass
                                                               msgno = header-MessageNumber
                                                               msgv1 = header-MessageVariable1
                                                               msgv2 = header-MessageVariable2
                                                               msgv3 = header-MessageVariable3
                                                               msgv4 = header-MessageVariable4 )
                                      i_stored_text = header-MessageText ) ) INTO TABLE r_headers.
    ENDLOOP.
  ENDMETHOD.

  METHOD get_success_message.
    IF m_count = 0.
      MESSAGE s002(zprc_notification) WITH m_process_name INTO DATA(lv_dummy) ##NEEDED.
    ELSE.
      MESSAGE s001(zprc_notification) WITH m_count m_process_name INTO lv_dummy.
    ENDIF.
    r_message = sy_message( ).
  ENDMETHOD.
ENDCLASS.
