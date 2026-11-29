"! <p class="shorttext synchronized">App descriptor: Processed Object app</p>
"! BAdI ZPRC_APP_DESCRIPTOR, filter OBJECT_NAME = ZUI_PRC_PROCESSED_OBJECT_O4: launchpad app and SU24
"! values of the service binding. Read by installation tools, not used at runtime.
CLASS zcl_prc_ad_processed_object DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_prc_app_descriptor.

ENDCLASS.



CLASS zcl_prc_ad_processed_object IMPLEMENTATION.

  METHOD zif_prc_app_descriptor~get_descriptor.
    " launchpad texts are data per language (not translated via text elements)
    result-app = VALUE #(
      catalog = `ZABAP_PROCESSING_CENTER` semantic_object = `ABAP_PRC_ProcessedObject` action = `show`
      ui5_app_id = `abap.processing_center.processed_object` bsp = `ZUIPRCPROCOBJ`
      texts = VALUE #( ( langu = `E` title = `Processing Center` subtitle = `Processed Object` ) ##NO_TEXT
                       ( langu = `D` title = `Processing Center` subtitle = `Verarbeitetes Objekt` ) ) ) ##NO_TEXT.
    result-su24 = VALUE #(
      object = `G4BA` name = `ZUI_PRC_PROCESSED_OBJECT_O4`
      authorizations = VALUE #(
        ( object = `S_START` okflag = `X` )
        ( object = `ZPRC_PROC` okflag = `Y` fields = VALUE #(
            ( field = `ACTVT` values = VALUE #( ( `03` ) ( `06` ) ( `16` ) ) ) ( field = `ZPRCNAME` ) ) ) ) ).
  ENDMETHOD.

ENDCLASS.
