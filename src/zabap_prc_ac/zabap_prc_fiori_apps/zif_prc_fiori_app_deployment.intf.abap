"! <p class="shorttext synchronized">Deployment descriptor of a Fiori app (BAdI)</p>
"! Interface of the BAdI ZPRC_FIORI_APP_DEPLOYMENT, filter SERVICE_BINDING = name of the service binding.
"! One implementation per service binding, next to it; one service binding = at most one app.
"! Common types: ZIF_PRC_DEPLOYMENT_DESCRIPTOR.
INTERFACE zif_prc_fiori_app_deployment
  PUBLIC.

  INTERFACES if_badi_interface.
  INTERFACES zif_prc_deployment_descriptor.

  TYPES:
    "! Launchpad app (UIAD: target mapping and tile) in the technical catalog (UIAC) CATALOG
    BEGIN OF ty_launchpad_app,
      catalog         TYPE string,
      semantic_object TYPE string,
      action          TYPE string,
      ui5_app_id      TYPE string,
      bsp             TYPE string,
      texts           TYPE zif_prc_deployment_descriptor=>ty_texts,
    END OF ty_launchpad_app,
    BEGIN OF ty_descriptor,
      launchpad_app TYPE ty_launchpad_app,
      "! SU24 values of the service group (object G4BA)
      su24          TYPE zif_prc_deployment_descriptor=>ty_su24,
    END OF ty_descriptor.

  "! Launchpad app and SU24 values of the Fiori app of the service binding in the filter
  METHODS get_descriptor RETURNING VALUE(result) TYPE ty_descriptor.

ENDINTERFACE.
