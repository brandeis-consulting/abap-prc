"! <p class="shorttext synchronized">App descriptor: cleanup job (SU24)</p>
"! BAdI ZPRC_APP_DESCRIPTOR, filter OBJECT_NAME = ZAJC_PRC_CLEANUP_JOB: SU24 values of the application
"! job catalog. Read by installation tools, not used at runtime.
CLASS zcl_prc_ad_cleanup_job DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_prc_app_descriptor.

ENDCLASS.



CLASS zcl_prc_ad_cleanup_job IMPLEMENTATION.

  METHOD zif_prc_app_descriptor~get_descriptor.
    result-su24 = VALUE #(
      object = `SAJC` name = `ZAJC_PRC_CLEANUP_JOB`
      authorizations = VALUE #(
        ( object = `S_START` okflag = `X` )
        ( object = `ZPRC_PROC` okflag = `Y` fields = VALUE #(
            ( field = `ACTVT` values = VALUE #( ( `06` ) ) ) ( field = `ZPRCNAME` ) ) )
        ( object = `ZPRC_RUN` okflag = `Y` fields = VALUE #(
            ( field = `ACTVT` values = VALUE #( ( `06` ) ) ) ( field = `ZPRCRUNAPP` ) ) ) ) ).
  ENDMETHOD.

ENDCLASS.
