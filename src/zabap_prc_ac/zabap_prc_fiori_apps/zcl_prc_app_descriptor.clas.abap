"! <p class="shorttext synchronized">App descriptor of the ABAP-PRC apps</p>
"! Launchpad catalog ZABAP_PROCESSING_CENTER, the 3 apps of the core and the SU24 values of their
"! service groups and application jobs (see ZIF_PRC_APP_DESCRIPTOR). Read by installation tools,
"! not used at runtime. Demo apps: ZCL_PRC_DEMO_APP_DESCRIPTOR.
CLASS zcl_prc_app_descriptor DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_prc_app_descriptor.

ENDCLASS.



CLASS zcl_prc_app_descriptor IMPLEMENTATION.

  METHOD zif_prc_app_descriptor~get_content.
    CONSTANTS lc_catalog TYPE string VALUE `ZABAP_PROCESSING_CENTER`.

    result-catalogs = VALUE #(
      ( id     = lc_catalog
        titles = VALUE #( ( langu = `E` title = `ABAP Processing Center` )
                          ( langu = `D` title = `ABAP Processing Center` ) ) ) ).

    result-apps = VALUE #(
      ( catalog = lc_catalog semantic_object = `ABAP_PRC_Run` action = `show`
        ui5_app_id = `abap.processing_center.run` bsp = `ZUIPRCRUN`
        texts = VALUE #( ( langu = `E` title = `Processing Center` subtitle = `Run` )
                         ( langu = `D` title = `Processing Center` subtitle = `Lauf` ) ) )
      ( catalog = lc_catalog semantic_object = `ABAP_PRC_ProcessedObject` action = `show`
        ui5_app_id = `abap.processing_center.processed_object` bsp = `ZUIPRCPROCOBJ`
        texts = VALUE #( ( langu = `E` title = `Processing Center` subtitle = `Processed Object` )
                         ( langu = `D` title = `Processing Center` subtitle = `Verarbeitetes Objekt` ) ) )
      ( catalog = lc_catalog semantic_object = `ABAP_PRC_ProcessedMessage` action = `show`
        ui5_app_id = `abap.processing_center.processed_message` bsp = `ZUIPRCPROCMSG`
        texts = VALUE #( ( langu = `E` title = `Processing Center` subtitle = `Processed Message` )
                         ( langu = `D` title = `Processing Center` subtitle = `Verarbeitete Nachricht` ) ) ) ).

    " SU24: start authorization (S_START, check only) and the PRC objects with the activities
    " the application uses; process name and run application stay open for the role
    DATA(lt_start) = VALUE zif_prc_app_descriptor=>ty_authorizations( ( object = `S_START` okflag = `X` ) ).
    result-su24 = VALUE #(
      ( object = `G4BA` name = `ZUI_PRC_RUN_O4`
        authorizations = VALUE #( BASE lt_start
          ( object = `ZPRC_PROC` okflag = `Y` fields = VALUE #(
              ( field = `ACTVT` values = VALUE #( ( `03` ) ( `06` ) ( `16` ) ) ) ( field = `ZPRCNAME` ) ) )
          ( object = `ZPRC_RUN` okflag = `Y` fields = VALUE #(
              ( field = `ACTVT` values = VALUE #( ( `03` ) ( `06` ) ) ) ( field = `ZPRCRUNAPP` ) ) ) ) )
      ( object = `G4BA` name = `ZUI_PRC_PROCESSED_OBJECT_O4`
        authorizations = VALUE #( BASE lt_start
          ( object = `ZPRC_PROC` okflag = `Y` fields = VALUE #(
              ( field = `ACTVT` values = VALUE #( ( `03` ) ( `06` ) ( `16` ) ) ) ( field = `ZPRCNAME` ) ) ) ) )
      ( object = `G4BA` name = `ZUI_PRC_PROCESSED_MESSAGES_O4`
        authorizations = VALUE #( BASE lt_start
          ( object = `ZPRC_PROC` okflag = `Y` fields = VALUE #(
              ( field = `ACTVT` values = VALUE #( ( `03` ) ( `16` ) ) ) ( field = `ZPRCNAME` ) ) ) ) )
      ( object = `SAJC` name = `ZAJC_PRC_CLEANUP_JOB`
        authorizations = VALUE #( BASE lt_start
          ( object = `ZPRC_PROC` okflag = `Y` fields = VALUE #(
              ( field = `ACTVT` values = VALUE #( ( `06` ) ) ) ( field = `ZPRCNAME` ) ) )
          ( object = `ZPRC_RUN` okflag = `Y` fields = VALUE #(
              ( field = `ACTVT` values = VALUE #( ( `06` ) ) ) ( field = `ZPRCRUNAPP` ) ) ) ) )
      ( object = `SAJC` name = `ZAJC_PRC_ERROR_NOTIFICATION`
        authorizations = VALUE #( BASE lt_start
          ( object = `ZPRC_PROC` okflag = `Y` fields = VALUE #(
              ( field = `ACTVT` values = VALUE #( ( `03` ) ) ) ( field = `ZPRCNAME` ) ) ) ) )
      ( object = `SAJC` name = `ZAJC_PRC_RETRY_JOB`
        authorizations = VALUE #( BASE lt_start
          ( object = `ZPRC_PROC` okflag = `Y` fields = VALUE #(
              ( field = `ACTVT` values = VALUE #( ( `16` ) ) ) ( field = `ZPRCNAME` ) ) ) ) ) ).
  ENDMETHOD.

ENDCLASS.
