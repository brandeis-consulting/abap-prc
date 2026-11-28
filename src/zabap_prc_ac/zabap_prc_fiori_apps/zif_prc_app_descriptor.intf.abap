"! <p class="shorttext synchronized">App descriptor: content beyond abapGit</p>
"! Describes what the Fiori apps of a package need besides the repository objects and abapGit
"! cannot deliver: the technical launchpad catalog, the launchpad apps (target mapping and tile)
"! and the SU24 default authorization values of the applications.
"! <br/><br/>
"! Implemented by one class in the package of the apps (e.g. ZCL_PRC_APP_DESCRIPTOR). Installation
"! tools find the implementations dynamically (no dependency on the tools), create what is missing
"! with SAP's own APIs and never overwrite existing content. Business catalogs, spaces and roles
"! stay with the role administration (client-dependent). Not used at runtime.
INTERFACE zif_prc_app_descriptor
  PUBLIC.

  TYPES:
    "! Text per language (internal language key, e.g. E, D)
    BEGIN OF ty_text,
      langu    TYPE string,
      title    TYPE string,
      subtitle TYPE string,
    END OF ty_text,
    ty_texts TYPE STANDARD TABLE OF ty_text WITH EMPTY KEY,
    "! Technical launchpad catalog (UIAC)
    BEGIN OF ty_catalog,
      id     TYPE string,
      titles TYPE ty_texts,
    END OF ty_catalog,
    ty_catalogs TYPE STANDARD TABLE OF ty_catalog WITH EMPTY KEY,
    "! Launchpad app (UIAD): found by catalog, semantic object and action; created only when the BSP exists
    BEGIN OF ty_app,
      catalog         TYPE string,
      semantic_object TYPE string,
      action          TYPE string,
      ui5_app_id      TYPE string,
      bsp             TYPE string,
      texts           TYPE ty_texts,
    END OF ty_app,
    ty_apps TYPE STANDARD TABLE OF ty_app WITH EMPTY KEY,
    "! Field of an authorization object with its proposed values (none = field stays open)
    BEGIN OF ty_field,
      field  TYPE string,
      values TYPE string_table,
    END OF ty_field,
    ty_fields TYPE STANDARD TABLE OF ty_field WITH EMPTY KEY,
    "! Authorization object in SU24: okflag X = check, Y = check with proposal
    BEGIN OF ty_authorization,
      object TYPE string,
      okflag TYPE string,
      fields TYPE ty_fields,
    END OF ty_authorization,
    ty_authorizations TYPE STANDARD TABLE OF ty_authorization WITH EMPTY KEY,
    "! SU24 values of an application: service group (G4BA) or application job catalog (SAJC)
    BEGIN OF ty_su24,
      object         TYPE string,
      name           TYPE string,
      authorizations TYPE ty_authorizations,
    END OF ty_su24,
    ty_su24s TYPE STANDARD TABLE OF ty_su24 WITH EMPTY KEY,
    BEGIN OF ty_content,
      catalogs TYPE ty_catalogs,
      apps     TYPE ty_apps,
      su24     TYPE ty_su24s,
    END OF ty_content.

  "! Launchpad catalogs, launchpad apps and SU24 values of the apps in this package
  METHODS get_content RETURNING VALUE(result) TYPE ty_content.

ENDINTERFACE.
