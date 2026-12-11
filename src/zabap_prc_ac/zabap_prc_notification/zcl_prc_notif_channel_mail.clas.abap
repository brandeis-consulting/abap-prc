"! <p class="shorttext synchronized">ABAP-PRC: Notification channel mail</p>
"!
"! Sends a prepared notification as HTML mail (CL_BCS_MAIL_MESSAGE). Errors of
"! the mail service are reported into the message handler and fail the step,
"! so the send step is retried and can be resumed.
"!
"! Sender: the default mail address of the user the mail is sent under (job user,
"! or the user who resumes). Without one the sender stays empty, so an
"! implementation of the BAdI BCS_SEND_ADDRESSES can set it; otherwise the mail
"! fails with ZPRC_NOTIFICATION/004.
CLASS zcl_prc_notif_channel_mail DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_prc_notification_channel.

  PRIVATE SECTION.
    METHODS _set_importance_high IMPORTING io_mail TYPE REF TO cl_bcs_mail_message.

    "! Default mail address of a user (released APIs, all kinds of users)
    "!
    "! @parameter i_user    | User.
    "! @parameter r_address | Mail address; initial if none is maintained.
    METHODS _mail_address_of IMPORTING i_user           TYPE syuname
                             RETURNING VALUE(r_address) TYPE string.
ENDCLASS.



CLASS zcl_prc_notif_channel_mail IMPLEMENTATION.

  METHOD zif_prc_notification_channel~send.
    DATA(user) = CONV syuname( cl_abap_context_info=>get_user_technical_name( ) ).
    DATA(sender) = _mail_address_of( user ).
    TRY.
        DATA(lo_mail) = cl_bcs_mail_message=>create_instance( ).
        _set_importance_high( lo_mail ).
        IF sender IS NOT INITIAL.
          lo_mail->set_sender( CONV #( sender ) ).
        ENDIF.
        lo_mail->add_recipient( CONV #( condense( i_notification-recipient ) ) ).
        lo_mail->set_subject( CONV #( i_notification-subject ) ).
        lo_mail->set_main( cl_bcs_mail_textpart=>create_text_html( i_notification-body_html ) ).
        lo_mail->send( IMPORTING ev_mail_status = DATA(lv_mail_status) ).
      CATCH cx_bcs_mail INTO DATA(lo_error).
        IF sender IS INITIAL AND lo_error->if_t100_message~t100key = cx_bcs_mail=>sender_initial.
          " No sender: neither the user's address nor BAdI BCS_SEND_ADDRESSES
          MESSAGE e004(zprc_notification) WITH user INTO DATA(lv_no_sender) ##NEEDED.
          i_message_handler->add_message_from_sy( ).
        ENDIF.
        i_message_handler->add_exception( lo_error ).
    ENDTRY.

    IF lv_mail_status = 'E'.
      MESSAGE e010(zprc_notification) WITH lv_mail_status INTO DATA(lv_dummy) ##NEEDED.
      i_message_handler->add_message_from_sy( ).
    ENDIF.
  ENDMETHOD.

  METHOD _mail_address_of.
    " Two reads instead of the path \_AddrCurDefaultEmailAddress: WITH PRIVILEGED ACCESS does not
    " apply to the target of a path, and on 2023 it is not allowed for a join (as for the run mail)
    SELECT SINGLE FROM I_User WITH PRIVILEGED ACCESS
      FIELDS AddressPersonID, AddressID
      WHERE UserID = @i_user
      INTO @DATA(user_address).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    SELECT SINGLE FROM I_AddrCurDefaultEmailAddress WITH PRIVILEGED ACCESS
      FIELDS EmailAddress
      WHERE AddressPersonID = @user_address-AddressPersonID
        AND AddressID       = @user_address-AddressID
      INTO @DATA(mail_address).
    r_address = condense( CONV string( mail_address ) ).
  ENDMETHOD.

  METHOD _set_importance_high.
    " SET_IMPORTANCE does not exist on 2023 - release switch by dynamic call
    TRY.
        CALL METHOD io_mail->('SET_IMPORTANCE')
          EXPORTING iv_importance = 1.
      CATCH cx_sy_dyn_call_error ##NO_HANDLER.
        " older release: normal importance
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
