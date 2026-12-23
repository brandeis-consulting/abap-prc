"! <p class="shorttext synchronized">ABAP-PRC: Detects a commit in a transition</p>
"!
"! A transition must not commit: the engine commits the step as a whole. With a
"! COMMIT WORK of its own, e.g. in a BAPI, the changes made before it are saved
"! even if the step fails, is simulated or ends with an error. The core layer
"! watches the transition and adds the warning ZPRC_PROCESS_MESSAGE/036.
"!
"! Detected: COMMIT WORK, BAPI_TRANSACTION_COMMIT and COMMIT ENTITIES with
"! changes in the RAP buffer. Not detected: database commits without an end of
"! the SAP LUW (function module DB_COMMIT, WAIT, RFC, COMMIT CONNECTION) and
"! commits in another session, e.g. in a program called with SUBMIT.
"!
"! The event behind it is Standard ABAP: the implementation lives in a Standard
"! ABAP package, is released (C1) and is created dynamically. Without it (ABAP
"! Cloud, BTP) a commit is not reported.
INTERFACE zif_prc_commit_watch PUBLIC.

  CONSTANTS co_implementation TYPE string VALUE `ZCL_PRC_COMMIT_WATCH`.

  "! Starts watching this session.
  METHODS start.

  "! Stops watching.
  "!
  "! @parameter r_committed | ABAP_TRUE if there was a commit since START.
  METHODS stop RETURNING VALUE(r_committed) TYPE abap_bool.

ENDINTERFACE.
