"! <p class="shorttext synchronized">ABAP-PRC: Texts of mails and job parameters</p>
"!
"! English and German. A language is set per instance, so all texts of one mail come in one
"! language, whatever the session does. German is used for German, English for every other
"! language.
"!
"! The texts are code, not messages: ABAP Cloud can read a message only in the logon language
"! of the session, so neither the language of a mail nor the fallback to English could be set.
CLASS zcl_prc_texts DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    TYPES ty_text_id TYPE c LENGTH 30.

    CONSTANTS:
      BEGIN OF co_text,
        "! Mails: last line
        footer          TYPE ty_text_id VALUE 'FOOTER',
        "! Error mail
        error_subject   TYPE ty_text_id VALUE 'ERROR_SUBJECT',
        error_headline  TYPE ty_text_id VALUE 'ERROR_HEADLINE',
        error_intro     TYPE ty_text_id VALUE 'ERROR_INTRO',
        object          TYPE ty_text_id VALUE 'OBJECT',
        message         TYPE ty_text_id VALUE 'MESSAGE',
        last_processed  TYPE ty_text_id VALUE 'LAST_PROCESSED',
        more_objects    TYPE ty_text_id VALUE 'MORE_OBJECTS',
        show_objects    TYPE ty_text_id VALUE 'SHOW_OBJECTS',
        show_messages   TYPE ty_text_id VALUE 'SHOW_MESSAGES',
        action_required TYPE ty_text_id VALUE 'ACTION_REQUIRED',
        "! Run mail
        run_subject     TYPE ty_text_id VALUE 'RUN_SUBJECT',
        run_headline    TYPE ty_text_id VALUE 'RUN_HEADLINE',
        run_intro       TYPE ty_text_id VALUE 'RUN_INTRO',
        run_aborted     TYPE ty_text_id VALUE 'RUN_ABORTED',
        run_with_errors TYPE ty_text_id VALUE 'RUN_WITH_ERRORS',
        run_successful  TYPE ty_text_id VALUE 'RUN_SUCCESSFUL',
        run_reason      TYPE ty_text_id VALUE 'RUN_REASON',
        run_simulation  TYPE ty_text_id VALUE 'RUN_SIMULATION',
        job             TYPE ty_text_id VALUE 'JOB',
        started         TYPE ty_text_id VALUE 'STARTED',
        ended           TYPE ty_text_id VALUE 'ENDED',
        total           TYPE ty_text_id VALUE 'TOTAL',
        successful      TYPE ty_text_id VALUE 'SUCCESSFUL',
        with_errors     TYPE ty_text_id VALUE 'WITH_ERRORS',
        show_run        TYPE ty_text_id VALUE 'SHOW_RUN',
        "! Job parameters
        process_name    TYPE ty_text_id VALUE 'PROCESS_NAME',
        ignore_restart  TYPE ty_text_id VALUE 'IGNORE_RESTART',
        object_uuid     TYPE ty_text_id VALUE 'OBJECT_UUID',
        retention_days  TYPE ty_text_id VALUE 'RETENTION_DAYS',
        simulate        TYPE ty_text_id VALUE 'SIMULATE',
      END OF co_text.

    "! @parameter i_language | Language of the texts; default: logon language.
    METHODS constructor IMPORTING i_language TYPE spras DEFAULT sy-langu.

    "! Text in the language of the instance.
    "!
    "! @parameter i_text   | Text, see CO_TEXT.
    "! @parameter i_value1 | Replaces &1; escaped by the caller where the text is HTML.
    "! @parameter i_value2 | Replaces &2.
    "! @parameter r_text   | Text.
    METHODS get IMPORTING i_text        TYPE ty_text_id
                          i_value1      TYPE string OPTIONAL
                          i_value2      TYPE string OPTIONAL
                RETURNING VALUE(r_text) TYPE string.

  PRIVATE SECTION.
    CONSTANTS co_german TYPE spras VALUE 'D'.

    TYPES: BEGIN OF ty_text,
             id      TYPE ty_text_id,
             english TYPE string,
             german  TYPE string,
           END OF ty_text,
           tt_texts TYPE HASHED TABLE OF ty_text WITH UNIQUE KEY id.

    DATA language TYPE spras.

    CLASS-METHODS all_texts RETURNING VALUE(r_texts) TYPE tt_texts.
ENDCLASS.



CLASS zcl_prc_texts IMPLEMENTATION.

  METHOD constructor.
    language = i_language.
  ENDMETHOD.


  METHOD get.
    DATA(texts) = all_texts( ).
    DATA(text) = texts[ id = i_text ].

    r_text = COND #( WHEN language = co_german THEN text-german ELSE text-english ).
    " &2 first: a value for &1 can be any text, e.g. the reason of an abort
    r_text = replace( val = r_text sub = `&2` with = i_value2 ).
    r_text = replace( val = r_text sub = `&1` with = i_value1 ).
  ENDMETHOD.


  METHOD all_texts.
    r_texts = VALUE #(
        ( id      = co_text-footer
          english = `This is an automatically generated message from the ABAP Processing Center. Please ` &&
                    `do not reply.`
          german  = `Diese Nachricht wurde automatisch vom ABAP Processing Center erzeugt. Bitte nicht ` &&
                    `antworten.` )
        ( id      = co_text-error_subject
          english = `ABAP Processing Center: &1 objects of process &2 with errors`
          german  = `ABAP Processing Center: &1 Objekte von Prozess &2 mit Fehlern` )
        ( id      = co_text-error_headline
          english = `Errors in process &1`
          german  = `Fehler in Prozess &1` )
        ( id      = co_text-error_intro
          english = `The following objects of process <strong>&1</strong> could not be processed ` &&
                    `successfully.`
          german  = `Die folgenden Objekte von Prozess <strong>&1</strong> konnten nicht erfolgreich ` &&
                    `verarbeitet werden.` )
        ( id      = co_text-object
          english = `Object`
          german  = `Objekt` )
        ( id      = co_text-message
          english = `Message`
          german  = `Meldung` )
        ( id      = co_text-last_processed
          english = `Last processed`
          german  = `Zuletzt verarbeitet` )
        ( id      = co_text-more_objects
          english = `... and &1 more.`
          german  = `... und &1 weitere.` )
        ( id      = co_text-show_objects
          english = `Show all objects with errors in the Processing Center`
          german  = `Alle Objekte mit Fehlern im Processing Center anzeigen` )
        ( id      = co_text-show_messages
          english = `Show the errors by message and resume all objects of a message`
          german  = `Fehler nach Meldung anzeigen und alle Objekte einer Meldung fortsetzen` )
        ( id      = co_text-action_required
          english = `<strong>Action required:</strong> please resolve the errors and resume the ` &&
                    `processing.`
          german  = `<strong>Aktion erforderlich:</strong> Bitte die Fehler beheben und die Verarbeitung ` &&
                    `fortsetzen.` )
        ( id      = co_text-run_subject
          english = `ABAP Processing Center: run of &1 &2`
          german  = `ABAP Processing Center: Lauf von &1 &2` )
        ( id      = co_text-run_headline
          english = `Run of &1 &2`
          german  = `Lauf von &1 &2` )
        ( id      = co_text-run_intro
          english = `The run of application <strong>&1</strong> &2.`
          german  = `Der Lauf der Anwendung <strong>&1</strong> &2.` )
        ( id      = co_text-run_aborted
          english = `was aborted`
          german  = `wurde abgebrochen` )
        ( id      = co_text-run_with_errors
          english = `completed with errors`
          german  = `wurde mit Fehlern beendet` )
        ( id      = co_text-run_successful
          english = `completed successfully`
          german  = `wurde erfolgreich beendet` )
        ( id      = co_text-run_reason
          english = `Reason: &1`
          german  = `Grund: &1` )
        ( id      = co_text-run_simulation
          english = `<strong>Simulation: nothing was saved.</strong> The objects were processed and their ` &&
                    `steps are shown in the Processing Center; all business changes were rolled back.`
          german  = `<strong>Simulation: Es wurde nichts gespeichert.</strong> Die Objekte wurden ` &&
                    `verarbeitet und ihre Schritte sind im Processing Center sichtbar; alle ` &&
                    `betriebswirtschaftlichen Änderungen wurden zurückgerollt.` )
        ( id      = co_text-job
          english = `Job`
          german  = `Job` )
        ( id      = co_text-started
          english = `Started`
          german  = `Gestartet` )
        ( id      = co_text-ended
          english = `Ended`
          german  = `Beendet` )
        ( id      = co_text-total
          english = `Total`
          german  = `Gesamt` )
        ( id      = co_text-successful
          english = `Successful`
          german  = `Erfolgreich` )
        ( id      = co_text-with_errors
          english = `With errors`
          german  = `Mit Fehlern` )
        ( id      = co_text-show_run
          english = `Show the run in the Processing Center`
          german  = `Lauf im Processing Center anzeigen` )
        ( id      = co_text-process_name
          english = `Process Name`
          german  = `Prozessname` )
        ( id      = co_text-ignore_restart
          english = `Overrule Resume Scheduling`
          german  = `Wiederholungszeitpunkt ignorieren` )
        ( id      = co_text-object_uuid
          english = `Processed Object UUID`
          german  = `UUID des verarbeiteten Objekts` )
        ( id      = co_text-retention_days
          english = `Retention period (days)`
          german  = `Aufbewahrungsdauer (Tage)` )
        ( id      = co_text-simulate
          english = `Simulate (count only)`
          german  = `Simulation (nur zählen)` ) ).
  ENDMETHOD.
ENDCLASS.
