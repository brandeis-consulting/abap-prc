"! <p class="shorttext synchronized">App descriptor: content beyond abapGit (BAdI interface)</p>
"! Interface of the BAdI ZPRC_APP_DESCRIPTOR (enhancement spot ZPRC_APP_DESCRIPTOR). Describes what one
"! deployable object needs besides the repository objects and abapGit cannot deliver: the launchpad app
"! (target mapping and tile in a technical catalog) and the SU24 default authorization values.
"! <br/><br/>
"! One implementation per object, next to it, with the filter OBJECT_NAME = name of the object: a service
"! binding (one binding = at most one app) or an application job catalog (SU24 values only).
"! Installation tools call the BAdI dynamically (no dependency on the tools), create what is missing with
"! SAP's own APIs and never overwrite existing content. Not used at runtime. Everything is explicit:
"! tools derive no names from other names.
INTERFACE zif_prc_app_descriptor
  PUBLIC.

  INTERFACES if_badi_interface.

  TYPES:
    "! Text per language (internal language key, e.g. E, D)
    BEGIN OF ty_text,
      langu    TYPE string,
      title    TYPE string,
      subtitle TYPE string,
    END OF ty_text,
    ty_texts TYPE STANDARD TABLE OF ty_text WITH EMPTY KEY,
    "! Launchpad app (UIAD) in a technical catalog (UIAC); empty = no launchpad app
    BEGIN OF ty_app,
      catalog         TYPE string,
      semantic_object TYPE string,
      action          TYPE string,
      ui5_app_id      TYPE string,
      bsp             TYPE string,
      texts           TYPE ty_texts,
    END OF ty_app,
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
    "! SU24 values: service group (object G4BA) or application job catalog (object SAJC); empty = none
    BEGIN OF ty_su24,
      object         TYPE string,
      name           TYPE string,
      authorizations TYPE ty_authorizations,
    END OF ty_su24,
    BEGIN OF ty_descriptor,
      app  TYPE ty_app,
      su24 TYPE ty_su24,
    END OF ty_descriptor.

  "! Launchpad app and SU24 values of the object named in the filter
  METHODS get_descriptor RETURNING VALUE(result) TYPE ty_descriptor.

ENDINTERFACE.
