"! <p class="shorttext synchronized">Deployment descriptor: cleanup job</p>
"! BAdI ZAIK_APP_JOB_DEPLOYMENT, filter JOB_CATALOG = ZAJC_PRC_CLEANUP_JOB: SU24 values of the application
"! job catalog. Read by installation tools, not used at runtime.
CLASS zcl_prc_depl_job_cleanup DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_aik_app_job_deployment.

ENDCLASS.



CLASS zcl_prc_depl_job_cleanup IMPLEMENTATION.

  METHOD zif_aik_app_job_deployment~get_descriptor.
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

