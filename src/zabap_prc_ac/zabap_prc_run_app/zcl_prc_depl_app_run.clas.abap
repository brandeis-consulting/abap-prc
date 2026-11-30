"! <p class="shorttext synchronized">Deployment descriptor: Run app</p>
"! BAdI ZAIK_FIORI_APP_DEPLOYMENT, filter SERVICE_BINDING = ZUI_PRC_RUN_O4: launchpad app and SU24 values
"! of the service group. Read by installation tools, not used at runtime.
CLASS zcl_prc_depl_app_run DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_aik_fiori_app_deployment.

ENDCLASS.



CLASS zcl_prc_depl_app_run IMPLEMENTATION.

  METHOD zif_aik_fiori_app_deployment~get_descriptor.
    " launchpad texts are data per language (not translated via text elements)
    result-launchpad_app = VALUE #(
      catalog = `ZABAP_PROCESSING_CENTER` semantic_object = `ABAP_PRC_Run` action = `show`
      ui5_app_id = `abap.processing_center.run` bsp = `ZUIPRCRUN`
      texts = VALUE #( ( langu = `E` title = `Processing Center` subtitle = `Run` ) ##NO_TEXT
                       ( langu = `D` title = `Processing Center` subtitle = `Lauf` ) ) ) ##NO_TEXT.
    " SU24: start authorization (check only) and the PRC objects with the activities the app uses;
    " process name and run application stay open for the role
    result-su24 = VALUE #(
      object = `G4BA` name = `ZUI_PRC_RUN_O4`
      authorizations = VALUE #(
        ( object = `S_START` okflag = `X` )
        ( object = `ZPRC_PROC` okflag = `Y` fields = VALUE #(
            ( field = `ACTVT` values = VALUE #( ( `03` ) ( `06` ) ( `16` ) ) ) ( field = `ZPRCNAME` ) ) )
        ( object = `ZPRC_RUN` okflag = `Y` fields = VALUE #(
            ( field = `ACTVT` values = VALUE #( ( `03` ) ( `06` ) ) ) ( field = `ZPRCRUNAPP` ) ) ) ) ).
  ENDMETHOD.

ENDCLASS.

