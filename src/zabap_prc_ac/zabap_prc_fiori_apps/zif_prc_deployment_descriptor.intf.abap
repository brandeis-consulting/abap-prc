"! <p class="shorttext synchronized">Deployment descriptor: common types</p>
"! Common part of the deployment descriptors (BAdIs of the enhancement spot ZPRC_DEPLOYMENT_DESCRIPTORS).
"! A deployment descriptor describes what one object needs besides the repository objects and abapGit
"! cannot deliver. There is one BAdI per object type, each with its own filter and settings:
"! <ul><li>ZPRC_FIORI_APP_DEPLOYMENT (ZIF_PRC_FIORI_APP_DEPLOYMENT): Fiori app of a service binding</li>
"! <li>ZPRC_APP_JOB_DEPLOYMENT (ZIF_PRC_APP_JOB_DEPLOYMENT): application job catalog</li></ul>
"! Installation tools call the BAdIs dynamically (no dependency on the tools; the project's installation
"! descriptor names BAdI and filter per object type), create what is missing with SAP's own APIs and never
"! overwrite existing content. Not used at runtime. Everything is explicit: no names derived from names.
INTERFACE zif_prc_deployment_descriptor
  PUBLIC.

  TYPES:
    "! Text per language (internal language key, e.g. E, D)
    BEGIN OF ty_text,
      langu    TYPE string,
      title    TYPE string,
      subtitle TYPE string,
    END OF ty_text,
    ty_texts TYPE STANDARD TABLE OF ty_text WITH EMPTY KEY,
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
    "! SU24 default values of an application: object = G4BA (service group) or SAJC (application job
    "! catalog), name = its name; empty = no SU24 values
    BEGIN OF ty_su24,
      object         TYPE string,
      name           TYPE string,
      authorizations TYPE ty_authorizations,
    END OF ty_su24.

ENDINTERFACE.
