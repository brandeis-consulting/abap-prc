"! <p class="shorttext synchronized">App descriptor: error notification job (SU24)</p>
"! BAdI ZPRC_APP_DESCRIPTOR, filter OBJECT_NAME = ZAJC_PRC_ERROR_NOTIFICATION: SU24 values of the
"! application job catalog. Read by installation tools, not used at runtime.
CLASS zcl_prc_ad_error_notif_job DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_prc_app_descriptor.

ENDCLASS.



CLASS zcl_prc_ad_error_notif_job IMPLEMENTATION.

  METHOD zif_prc_app_descriptor~get_descriptor.
    result-su24 = VALUE #(
      object = `SAJC` name = `ZAJC_PRC_ERROR_NOTIFICATION`
      authorizations = VALUE #(
        ( object = `S_START` okflag = `X` )
        ( object = `ZPRC_PROC` okflag = `Y` fields = VALUE #(
            ( field = `ACTVT` values = VALUE #( ( `03` ) ) ) ( field = `ZPRCNAME` ) ) ) ) ).
  ENDMETHOD.

ENDCLASS.
