*&---------------------------------------------------------------------*
*& Report ZPRC_INSTALL_AND_REPAIR_KIT
*&---------------------------------------------------------------------*
*& ABAP Processing Center - Installation and Repair Kit
*&
*& Installs, updates, repairs and uninstalls a set of abapGit
*& repositories via the abapGit API (no popups) and repairs what partial
*& or failed pulls leave behind. Instructions: installation.md in the
*& ABAP-PRC documentation. Usable for other projects: everything
*& project-specific comes from the installation descriptor.
*&
*& Installation descriptor: installer/installation-descriptor.json in
*& the entry repository (P_URL), read via HTTPS from
*& raw.githubusercontent.com (branch main), else through abapGit. It
*& names the root package, the template packages, the packages for
*& manual content, the package structure with the ABAP language version
*& of every package, the repositories (order = installation order,
*& optional or required, dependencies), the deployment descriptors
*& (kind, BAdI, filter), the launchpad catalogs, role and business
*& catalog, and the object name patterns.
*& P_DESC (SUBMIT only) passes the descriptor as JSON instead.
*&
*& Modes: "Install / update / repair" (one engine: an installation is a
*& repair of an empty system) or "Uninstall". Visible settings: entry
*& repository, root package, request, test run. "Show advanced settings"
*& shows all other settings; F1 on every field explains what happens.
*&
*& Flow: the kit always checks everything (read only). Dialog: popup
*& "which repositories" (required ones always included), check, then
*& in a real run a popup "which steps" - SAFE steps preselected,
*& CRITICAL steps never. SUBMIT/background: S_REPO (repository names,
*& empty = required ones; uninstall: all), P_SAFE (execute SAFE steps),
*& S_GO (CRITICAL categories with an explicit go). Detection and repair
*& repeat in rounds (up to 16) while there is progress, so one run
*& installs everything.
*&
*& Safety and transport (rules of the kit - also for a customer's main
*& development system):
*&  - SAFE repairs use official APIs only (abapGit API, package API
*&    IF_PACKAGE, TR_TADIR_INTERFACE, RS_CORR_INSERT, worklist API) and
*&    record every changed object in request P_TRKORR, so that a
*&    transport landscape receives the same state. A normal installation
*&    consists of SAFE steps only.
*&  - CRITICAL repairs (column RISK) change tables directly where SAP
*&    offers no API, delete data, or uninstall. They run only when they
*&    are selected explicitly (step popup, click on the row, S_GO).
*&    Without that they stay open with result "GO NEEDED". Column
*&    EXPLAIN states for every category what is done, how it reaches a
*&    transport system, the long-term effect and whether it is
*&    reversible - read it in the test run before giving the go.
*&  - Every run starts as test run (P_TEST = X): nothing is changed; the
*&    list shows what every step would do (status TESTED).
*&
*& Priorities (a lower priority is checked only when the higher ones
*& have no open repair - repairing objects in wrong packages is useless):
*& Prio 0 - precondition:
*&  NO_DESCRIPTOR installation descriptor not readable or invalid
*&  ROOT_MISSING  root package P_ALL does not exist (the customer creates
*&                it as ABAP for Cloud Development, with the templates)
*&  ROOT_LANG     root package is not ABAP for Cloud Development (hint:
*&                the package API cannot change the language version)
*&  ABAPGIT_ABSENT abapGit developer version not installed
*& Prio 1 - packages (only the tree below the root package):
*&  PKG_MISSING   package of the descriptor structure missing: created
*&                via CL_PACKAGE_FACTORY with the language version of the
*&                descriptor, recorded in P_TRKORR
*&  PKG_ATTR      software component, transport layer and change
*&                recording differ from the template of the same language
*&                version (P_TPLAC / P_TPLNAC, they differ per system);
*&                Standard ABAP needs a component that allows it
*&                (ABAP_LANGU_SWCMP), else HOME. Set via
*&                IF_PACKAGE->SET_ALL_ATTRIBUTES, recorded in P_TRKORR
*&  PKG_LANG      language version differs from the descriptor (hint:
*&                not changeable by API - delete the empty package and
*&                let the kit create it again). Packages not in the
*&                descriptor take the language version of the nearest
*&                parent that is; the root is ABAP for Cloud Development
*&  MANUAL_CONTENT service group, SU22 values, technical catalog, object
*&                types (G4BA SUSH UIAC NONT RONT) in a repository tree:
*&                move to P_MAN / P_MANNAC - installed manually, otherwise
*&                abapGit tries to delete them on every pull
*& Prio 2 - installation (order of the descriptor; a repository waits
*& for the repositories it depends on):
*&  REPO_MISSING  no abapGit repository for the package: register it
*&                (branch main, folder logic FULL, language version any)
*&  TADIR_DELFLAG object exists, but its TADIR entry has the deletion flag
*&                (deleted, request cleaned up, pulled again): abapGit
*&                sees it as missing - clear the flag
*&  (P_UNINST)    uninstall instead: repositories in reverse order, one
*&                step per round - UNINST_LP launchpad content of the
*&                repository (and with P_BASIS the kit's role) first, then
*&                UNINST_OBJ abapGit purge (rest via the
*&                delete passes, ghosts incl. APIS/AUTH removed), UNINST_PKG
*&                empty packages bottom-up (TADIR deletion flags of the open
*&                request removed first), UNINST_REPO registration; with all
*&                repositories also the root tree (the empty root package
*&                stays)
*&  REPO_I18N     only translation files (.i18n.*) differ: not importable
*&                on every release, a pull does not change them (hint)
*&  REPO_RELEASE  the repository contains packages for a newer release
*&                (name suffix _YYYY, e.g. ZABAP_PRC_EVENTS_SE_2025 needs
*&                SAP_BASIS 816): exclude their folders in the local
*&                abapGit settings (exclude_remote_paths) before the pull
*&  TRANSPORT_MIX packages of one repository record into different routes
*&                (local and transportable) or do not match the request
*&                P_TRKORR: abapGit takes one request per pull, CTS would
*&                ask with a popup (dump in background) - align the
*&                transport layer of the templates first, no pull
*&  REPO_PULL     objects differ from GitHub: pull without popups
*&                (overwrite yes, data loss no, request P_TRKORR)
*&  REPO_WAITING  the step waits for an earlier step (hint)
*&  REPO_ERROR    abapGit error, e.g. private repository (create it once
*&                in abapGit with login, then run the kit again)
*&  INACTIVE      inactive objects below the root: mass activation in up
*&                to 5 passes while the number decreases (without packages
*&                of a newer release); objects not yet recorded are put
*&                into P_TRKORR first (otherwise: "not locked in a
*&                transport request")
*&  RELEASE_OBJ objects (any type, active or only a draft) in packages
*&                of a newer release: they cannot work on this release -
*&                deleted via the abapGit API (dependency order), the
*&                empty package stays; the folder is excluded (REPO_RELEASE)
*& Prio 3 - objects: all checks below.
*&
*& Single source: no text pool and no DDIC objects needed - copy the
*& source into any system (like abapGit standalone) and run it. The
*& abapGit API is called from a subroutine pool generated at runtime and
*& the deployment descriptors via a dynamic GET BADI, so the kit has no static
*& dependency on abapGit or on the installed repositories.
*&
*& Git problems (caused by partial or failed pulls):
*&  ORPHAN_TADIR  TADIR entry without object (SMIM without MIME folder,
*&                DCLS without source, package without TDEVC, ...)
*&  DRAFT_NOTADIR source without TADIR (e.g. MDE that ADT cannot delete)
*&  NO_PACKAGE    TADIR entry without valid package
*&  LANG_DASH     ABAP language version '-' (abapGit setting "Ignore")
*&  WORKLIST      entry in the inactive worklist without TADIR
*&  G4BA_NOHASH   service group from a table copy: no USOBHASH
*&  LOCK_ORPHAN   lock (TLOCK) without entry in the request
*& Follow-up tasks (after the installation):
*&  SRVB_NO_G4BA  service binding not activated (no service group)
*&  G4BA_NOPUBL   service group not published (/IWFND/V4_ADMIN)
*&  SU24_EMPTY    application registered, but no SU24 values
*&  APP_AUTH      per application (service group, job catalog): which
*&                authorizations it needs (S_START for the app, SU24
*&                proposals) and whether P_USER has them - read only
*&  AUTH_REQUEST  ready-to-send request for the role administration
*&                (Basis) when P_USER lacks authorizations
*& Content abapGit cannot deliver (defined by the deployment descriptors:
*& per entry of deploymentDescriptors in the installation descriptor a
*& kind the kit knows (fioriApp: service bindings, launchpad app and SU24;
*& applicationJob: job catalogs, SU24) and a BAdI with a filter, one BAdI
*& implementation per object with filter = object name; catalogs from
*& the installation descriptor; created with SAP's own APIs, in P_TRKORR):
*&  LP_CATALOG    technical launchpad catalog (UIAC) missing
*&  LP_APP        launchpad app descriptor item (UIAD) missing
*&  GW_CACHE      after a pull/uninstall: gateway cache and UI5 app
*&                index refreshed (done automatically)
*&  LP_BROKEN_REF business catalogs point to apps of the technical
*&                catalog that no longer exist (hint)
*&  SU24_MISSING  SU24 default values of an application missing
*&  SU24_WAITING  application not registered yet (activate the binding)
*&  CONTENT       which objects have a deployment descriptor (every run)
*&  CONTENT_ERROR deployment descriptor not callable (e.g. two implementations)
*&  BADI_MISSING  the BAdI of a deployment descriptor does not exist (yet)
*&  DEPLOY_KIND   kind of deployment descriptor unknown to this kit version
*& Basis steps (optional: P_BASIS, in dialog asked at the start - on
*& uninstall the question is whether the kit's role goes as well):
*&  BASIS_ROLE    role P_ROLE with the technical catalog(s), SU24
*&                authorizations and generated profile (PFCG APIs)
*&  BASIS_USER    P_ROLE assigned to P_USER (added, others stay)
*&  BASIS_BCAT    business catalog P_BCAT references all apps of the
*&                technical catalog(s) - LOCAL: customizing of this
*&                client, not transported (repeat in every client)
*&  BASIS_BCAT_FGN P_BCAT is cross-client (configuration): not changed
*&  BASIS_FOREIGN P_ROLE exists but was not created by the kit: never
*&                changed, assigned or deleted (role administration)
*& Project-specific hint (ABAP-PRC):
*&  USER_NO_MAIL  the user running the kit has no mail address
*& Tool (P_WL):
*&  TO_WORKLIST   puts CDS/RAP objects into the inactive worklist so that
*&                one mass activation activates them (e.g. views that
*&                have errors but are not inactive)
*&
*& After the run: action per row by click (test run and confirmation
*& first; the confirmation is the go for a critical row). The last row of
*& every run (SUMMARY) counts what was done, what is open, what needs a
*& go and what failed.
*&
*& Findings log: every run replaces the content of table ZPRC_GIT_FINDING
*& if it exists (one row per finding: STATUS OPEN/HINT/TESTED/DONE/ERROR,
*& KIND, CATEGORY, object, package, FINDING = what is wrong and why it
*& matters, ACTION = the repair the report offers, OUTCOME = result of
*& test run or repair). The table can be evaluated by SQL, e.g. by an AI
*& assistant. The findings are also exported to memory ID
*& ZPRC_INSTALL_AND_REPAIR_KIT (IMPORT issues ... after SUBMIT).
*& P_NODISP runs without ALV and without popups (for SUBMIT from tests).
*&---------------------------------------------------------------------*
REPORT zprc_install_and_repair_kit.

TABLES: tadir, tdevc, sscrfields.
DATA gv_category TYPE c LENGTH 14.    " for S_GO
DATA gv_repo     TYPE c LENGTH 40.    " for S_REPO (repository names of the installation descriptor)
DATA gv_desc_url TYPE string.         " repository whose descriptor defaults are on the screen

" Single source: all labels are set in INITIALIZATION (no text pool, no
" DDIC objects needed), so the report can be copied into any system.
" MODIF ID URL: install mode or advanced; ADV: advanced settings only
SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE t_b01.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_inst RADIOBUTTON GROUP mode DEFAULT 'X' USER-COMMAND mode.
    SELECTION-SCREEN COMMENT 3(60) t_inst FOR FIELD p_inst.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_uninst RADIOBUTTON GROUP mode.
    SELECTION-SCREEN COMMENT 3(60) t_uninst FOR FIELD p_uninst.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b1.

SELECTION-SCREEN BEGIN OF BLOCK b2 WITH FRAME TITLE t_b02.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_url FOR FIELD p_url MODIF ID url.
    PARAMETERS p_url TYPE c LENGTH 132 VISIBLE LENGTH 50 LOWER CASE MODIF ID url
                     DEFAULT 'https://github.com/brandeis-consulting/abap-prc'.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_all FOR FIELD p_all.
    PARAMETERS p_all TYPE devclass.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_trkorr FOR FIELD p_trkorr.
    PARAMETERS p_trkorr TYPE trkorr.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_test AS CHECKBOX DEFAULT abap_true.
    SELECTION-SCREEN COMMENT 3(60) t_test FOR FIELD p_test.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_adv AS CHECKBOX DEFAULT abap_false USER-COMMAND adv.
    SELECTION-SCREEN COMMENT 3(60) t_adv FOR FIELD p_adv.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b2.

" advanced: repositories and execution without dialog (SUBMIT, background)
SELECTION-SCREEN BEGIN OF BLOCK b3 WITH FRAME TITLE t_b03.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_repo FOR FIELD s_repo MODIF ID adv.
    SELECT-OPTIONS s_repo FOR gv_repo NO INTERVALS LOWER CASE MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_safe AS CHECKBOX DEFAULT abap_false MODIF ID adv.
    SELECTION-SCREEN COMMENT 3(60) t_safe FOR FIELD p_safe MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_sgo FOR FIELD s_go MODIF ID adv.
    SELECT-OPTIONS s_go FOR gv_category NO INTERVALS MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_nodisp AS CHECKBOX DEFAULT abap_false MODIF ID adv.
    SELECTION-SCREEN COMMENT 3(60) t_nodisp FOR FIELD p_nodisp MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b3.

" advanced: packages and object set (defaults from the installation descriptor)
SELECTION-SCREEN BEGIN OF BLOCK b4 WITH FRAME TITLE t_b04.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_tplac FOR FIELD p_tplac MODIF ID adv.
    PARAMETERS p_tplac TYPE devclass MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_tplnac FOR FIELD p_tplnac MODIF ID adv.
    PARAMETERS p_tplnac TYPE devclass MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_man FOR FIELD p_man MODIF ID adv.
    PARAMETERS p_man TYPE devclass MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_mannac FOR FIELD p_mannac MODIF ID adv.
    PARAMETERS p_mannac TYPE devclass MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_root FOR FIELD s_root MODIF ID adv.
    SELECT-OPTIONS s_root FOR tdevc-devclass NO INTERVALS MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_pref FOR FIELD s_pref MODIF ID adv.
    SELECT-OPTIONS s_pref FOR tadir-obj_name NO INTERVALS MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b4.

" advanced: Basis steps (optional, usually the role administration does them). In dialog the kit
" asks at the start; in background P_BASIS decides
SELECTION-SCREEN BEGIN OF BLOCK b5 WITH FRAME TITLE t_b05.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_basis AS CHECKBOX DEFAULT abap_false MODIF ID adv.   " BASIS_ROLE, BASIS_USER, BASIS_BCAT
    SELECTION-SCREEN COMMENT 3(70) t_basis FOR FIELD p_basis MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_user FOR FIELD p_user MODIF ID adv.
    PARAMETERS p_user TYPE xubname DEFAULT sy-uname MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_role FOR FIELD p_role MODIF ID adv.
    PARAMETERS p_role TYPE agr_name MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  " business catalog (proposal of the descriptor; empty = none): local in this client only
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_bcat FOR FIELD p_bcat MODIF ID adv.
    PARAMETERS p_bcat TYPE c LENGTH 35 MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_rltrk FOR FIELD p_rltrk MODIF ID adv.
    PARAMETERS p_rltrk TYPE trkorr MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b5.

" advanced: values of single repairs and the worklist tool
SELECTION-SCREEN BEGIN OF BLOCK b6 WITH FRAME TITLE t_b06.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_target FOR FIELD p_target MODIF ID adv.
    PARAMETERS p_target TYPE devclass MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_langv FOR FIELD p_langv MODIF ID adv.
    PARAMETERS p_langv TYPE c LENGTH 1 DEFAULT '5' MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_wl AS CHECKBOX DEFAULT abap_false MODIF ID adv.   " TO_WORKLIST
    SELECTION-SCREEN COMMENT 3(60) t_wl FOR FIELD p_wl MODIF ID adv.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b6.

" installation descriptor as JSON instead of reading it from GitHub (SUBMIT only: tests, projects
" without a descriptor on GitHub)
PARAMETERS p_desc TYPE string NO-DISPLAY.


" Installation descriptor (installer/installation-descriptor.json of the entry repository): the contract with
" the project - the kit itself contains no project-specific values
CLASS lcl_descriptor DEFINITION FINAL.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_pair,
             abap_cloud    TYPE string,
             standard_abap TYPE string,
           END OF ty_pair,
           BEGIN OF ty_package,
             name             TYPE string,
             parent           TYPE string,    " ROOT = root package
             language_version TYPE string,    " abapCloud / standardAbap
             description      TYPE string,
           END OF ty_package,
           BEGIN OF ty_repository,
             name        TYPE string,
             url         TYPE string,
             package     TYPE string,
             optional    TYPE abap_bool,
             depends_on  TYPE string_table,
             description TYPE string,
           END OF ty_repository,
           BEGIN OF ty_title,
             langu    TYPE string,
             title    TYPE string,
             subtitle TYPE string,
           END OF ty_title,
           BEGIN OF ty_catalog,
             id     TYPE string,
             titles TYPE STANDARD TABLE OF ty_title WITH EMPTY KEY,
           END OF ty_catalog,
           " deployment descriptor: per object of the kind a BAdI implementation with filter = object name
           BEGIN OF ty_deployment,
             kind        TYPE string,    " fioriApp, applicationJob
             badi        TYPE string,
             filter      TYPE string,
             description TYPE string,
           END OF ty_deployment,
           BEGIN OF ty_launchpad,
             catalogs         TYPE STANDARD TABLE OF ty_catalog WITH EMPTY KEY,
             role             TYPE string,
             business_catalog TYPE string,
           END OF ty_launchpad,
           BEGIN OF ty_descriptor,
             schema_version      TYPE i,
             name                TYPE string,
             description         TYPE string,
             root_package        TYPE string,
             templates           TYPE ty_pair,
             manual_content      TYPE ty_pair,
             packages            TYPE STANDARD TABLE OF ty_package WITH EMPTY KEY,
             repositories        TYPE STANDARD TABLE OF ty_repository WITH EMPTY KEY,
             deployment_descriptors TYPE STANDARD TABLE OF ty_deployment WITH EMPTY KEY,
             launchpad           TYPE ty_launchpad,
             object_patterns     TYPE string_table,
           END OF ty_descriptor.

    CLASS-DATA gs        TYPE ty_descriptor READ-ONLY.
    CLASS-DATA gv_error  TYPE string READ-ONLY.
    CLASS-DATA gv_source TYPE string READ-ONLY.   " raw URL or P_DESC

    "! Reads and checks the descriptor: JSON from I_JSON, else via HTTPS from the repository I_URL
    CLASS-METHODS load IMPORTING i_url TYPE csequence i_json TYPE string RETURNING VALUE(r) TYPE abap_bool.
    "! https://github.com/owner/repo -> raw URL of installer/installation-descriptor.json (branch main);
    "! a URL ending with .json is taken as it is
    CLASS-METHODS raw_url IMPORTING i_url TYPE csequence RETURNING VALUE(r) TYPE string.
    "! abapCloud -> '5', standardAbap -> ' ' (TDEVC-PACKAGE_KIND)
    CLASS-METHODS package_kind IMPORTING i_language_version TYPE csequence RETURNING VALUE(r) TYPE char1.
  PRIVATE SECTION.
    CLASS-METHODS fetch IMPORTING i_url TYPE string EXPORTING e_json TYPE string e_error TYPE string.
    CLASS-METHODS fetch_abapgit IMPORTING i_repo TYPE string EXPORTING e_json TYPE string e_error TYPE string.
ENDCLASS.


CLASS lcl_descriptor IMPLEMENTATION.

  METHOD load.
    CLEAR: gs, gv_error, gv_source.
    DATA(lv_json) = i_json.
    IF lv_json IS INITIAL.
      gv_source = raw_url( i_url ).
      IF gv_source IS INITIAL.
        gv_error = |Repository URL '{ i_url }' is not a GitHub repository (https://github.com/<owner>/<repository>)|.
        RETURN.
      ENDIF.
      fetch( EXPORTING i_url = gv_source IMPORTING e_json = lv_json e_error = gv_error ).
      " not readable (e.g. the SSL setup does not trust raw.githubusercontent.com): through abapGit,
      " which reads the repository from github.com like for every pull
      IF gv_error IS NOT INITIAL AND to_lower( condense( CONV string( i_url ) ) ) NP '*.json'.
        fetch_abapgit( EXPORTING i_repo  = condense( CONV string( i_url ) )
                       IMPORTING e_json  = lv_json
                                 e_error = DATA(lv_git_error) ).
        IF lv_git_error IS INITIAL.
          CLEAR gv_error.
          gv_source = |{ condense( CONV string( i_url ) ) } (abapGit, branch main)|.
        ELSE.
          gv_error = |{ gv_error } / via abapGit: { lv_git_error }|.
        ENDIF.
      ENDIF.
      IF gv_error IS NOT INITIAL.
        RETURN.
      ENDIF.
    ELSE.
      gv_source = `P_DESC (JSON)`.
    ENDIF.
    TRY.
        /ui2/cl_json=>deserialize( EXPORTING json        = lv_json
                                             pretty_name = /ui2/cl_json=>pretty_mode-camel_case
                                   CHANGING  data        = gs ).
      CATCH cx_root INTO DATA(lx_json).
        gv_error = |Installation descriptor { gv_source } is no valid JSON: { lx_json->get_text( ) }|.
        RETURN.
    ENDTRY.
    IF gs-schema_version <> 1.
      gv_error = |Installation descriptor { gv_source }: schemaVersion { gs-schema_version } not supported (expected 1)|.
    ELSEIF gs-root_package IS INITIAL OR gs-repositories IS INITIAL.
      gv_error = |Installation descriptor { gv_source }: rootPackage or repositories missing|.
    ENDIF.
    IF gv_error IS NOT INITIAL.
      CLEAR gs.
      RETURN.
    ENDIF.
    " package names in upper case, as in TDEVC
    gs-root_package = to_upper( condense( gs-root_package ) ).
    gs-templates-abap_cloud         = to_upper( condense( gs-templates-abap_cloud ) ).
    gs-templates-standard_abap      = to_upper( condense( gs-templates-standard_abap ) ).
    gs-manual_content-abap_cloud    = to_upper( condense( gs-manual_content-abap_cloud ) ).
    gs-manual_content-standard_abap = to_upper( condense( gs-manual_content-standard_abap ) ).
    LOOP AT gs-packages ASSIGNING FIELD-SYMBOL(<ls_package>).
      <ls_package>-name   = to_upper( condense( <ls_package>-name ) ).
      <ls_package>-parent = to_upper( condense( <ls_package>-parent ) ).
    ENDLOOP.
    LOOP AT gs-repositories ASSIGNING FIELD-SYMBOL(<ls_repo>).
      <ls_repo>-package = to_upper( condense( <ls_repo>-package ) ).
    ENDLOOP.
    LOOP AT gs-deployment_descriptors ASSIGNING FIELD-SYMBOL(<ls_deployment>).
      <ls_deployment>-kind        = condense( <ls_deployment>-kind ).
      <ls_deployment>-badi        = to_upper( condense( <ls_deployment>-badi ) ).
      <ls_deployment>-filter      = to_upper( condense( <ls_deployment>-filter ) ).
    ENDLOOP.
    r = abap_true.
  ENDMETHOD.


  METHOD raw_url.
    DATA(lv_url) = condense( CONV string( i_url ) ).
    IF to_lower( lv_url ) CP '*.json'.
      r = lv_url.
      RETURN.
    ENDIF.
    FIND PCRE `^https://github\.com/([^/]+)/([^/]+?)(\.git)?/?$` IN lv_url IGNORING CASE
      SUBMATCHES DATA(lv_owner) DATA(lv_repo).
    IF sy-subrc = 0.
      r = |https://raw.githubusercontent.com/{ lv_owner }/{ lv_repo }/main/installer/installation-descriptor.json|.
    ENDIF.
  ENDMETHOD.


  METHOD package_kind.
    r = COND #( WHEN to_lower( i_language_version ) = `standardabap` THEN space ELSE '5' ).
  ENDMETHOD.


  METHOD fetch.
    DATA lo_client  TYPE REF TO if_http_client.
    DATA lv_code    TYPE i.
    DATA lv_reason  TYPE string.
    DATA lv_message TYPE string.
    CLEAR: e_json, e_error.
    cl_http_client=>create_by_url( EXPORTING  url    = i_url
                                   IMPORTING  client = lo_client
                                   EXCEPTIONS OTHERS = 1 ).
    IF sy-subrc <> 0 OR lo_client IS NOT BOUND.
      e_error = |HTTP client for { i_url } not created (rc { sy-subrc })|.
      RETURN.
    ENDIF.
    lo_client->request->set_method( 'GET' ).
    lo_client->send( EXCEPTIONS OTHERS = 1 ).
    IF sy-subrc = 0.
      lo_client->receive( EXCEPTIONS OTHERS = 1 ).
    ENDIF.
    IF sy-subrc <> 0.
      lo_client->get_last_error( IMPORTING message = lv_message ).
      e_error = |Installation descriptor not read from { i_url }: { lv_message } (SSL client certificates as | &&
                |for abapGit, STRUST)|.
      lo_client->close( EXCEPTIONS OTHERS = 1 ).
      RETURN.
    ENDIF.
    lo_client->response->get_status( IMPORTING code = lv_code reason = lv_reason ).
    e_json = lo_client->response->get_cdata( ).
    lo_client->close( EXCEPTIONS OTHERS = 1 ).
    IF lv_code <> 200.
      e_error = |Installation descriptor not found: HTTP { lv_code } { lv_reason } for { i_url } - the repository | &&
                |needs installer/installation-descriptor.json on branch main (private repository: not readable)|.
      CLEAR e_json.
    ENDIF.
  ENDMETHOD.


  METHOD fetch_abapgit.
    " abapGit API (ZCL_ABAPGIT_GIT_PORCELAIN=>PULL_BY_BRANCH), called dynamically: the kit has no
    " static dependency on abapGit. Reads the files of branch main without changing anything
    DATA lr_result TYPE REF TO data.
    DATA lv_branch TYPE string VALUE `refs/heads/main`.
    DATA lv_repo   TYPE string.
    FIELD-SYMBOLS: <ls_result> TYPE any,
                   <lt_files>  TYPE ANY TABLE,
                   <ls_file>   TYPE any,
                   <lv_path>   TYPE any,
                   <lv_name>   TYPE any,
                   <lv_data>   TYPE xstring.
    CLEAR: e_json, e_error.
    lv_repo = i_repo.
    TRY.
        CREATE DATA lr_result TYPE ('ZCL_ABAPGIT_GIT_PORCELAIN=>TY_PULL_RESULT').
        ASSIGN lr_result->* TO <ls_result>.
        DATA(lt_parameters) = VALUE abap_parmbind_tab(
          ( name = 'IV_URL'         kind = cl_abap_objectdescr=>exporting value = REF #( lv_repo ) )
          ( name = 'IV_BRANCH_NAME' kind = cl_abap_objectdescr=>exporting value = REF #( lv_branch ) )
          ( name = 'RS_RESULT'      kind = cl_abap_objectdescr=>receiving value = lr_result ) ).
        CALL METHOD ('ZCL_ABAPGIT_GIT_PORCELAIN')=>('PULL_BY_BRANCH') PARAMETER-TABLE lt_parameters.
        ASSIGN COMPONENT 'FILES' OF STRUCTURE <ls_result> TO <lt_files>.
        IF sy-subrc = 0.
          LOOP AT <lt_files> ASSIGNING <ls_file>.
            ASSIGN COMPONENT 'PATH' OF STRUCTURE <ls_file> TO <lv_path>.
            CHECK sy-subrc = 0 AND <lv_path> = `/installer/`.
            ASSIGN COMPONENT 'FILENAME' OF STRUCTURE <ls_file> TO <lv_name>.
            CHECK sy-subrc = 0 AND <lv_name> = `installation-descriptor.json`.
            ASSIGN COMPONENT 'DATA' OF STRUCTURE <ls_file> TO <lv_data>.
            CHECK sy-subrc = 0.
            e_json = cl_abap_codepage=>convert_from( <lv_data> ).
            RETURN.
          ENDLOOP.
        ENDIF.
        e_error = |installer/installation-descriptor.json not in { i_repo } (branch main)|.
      CATCH cx_root INTO DATA(lx_git).
        e_error = |{ lx_git->get_text( ) } (abapGit developer version needed)|.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.


CLASS lcl_kit DEFINITION FINAL.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_issue,
             prio     TYPE i,
             status   TYPE c LENGTH 4,
             kind     TYPE c LENGTH 12,
             category TYPE c LENGTH 14,
             object   TYPE trobjtype,
             obj_name TYPE sobj_name,
             devclass TYPE devclass,
             info     TYPE c LENGTH 255,
             action   TYPE c LENGTH 30,
             result   TYPE c LENGTH 255,
             risk     TYPE c LENGTH 8,      " SAFE / CRITICAL (only with an action)
             explain  TYPE string,          " what, transport, long-term effect, reversible
           END OF ty_issue,
           tt_issue TYPE STANDARD TABLE OF ty_issue WITH EMPTY KEY.

    CLASS-METHODS set_texts.
    " selection screen: defaults from the installation descriptor, fields of the mode, F1, request check
    CLASS-METHODS apply_defaults IMPORTING i_proposals TYPE abap_bool.
    CLASS-METHODS screen_output.
    CLASS-METHODS screen_check.
    CLASS-METHODS show_help IMPORTING i_field TYPE csequence.
    METHODS run.

  PRIVATE SECTION.
    TYPES: BEGIN OF ty_primary,
             object TYPE trobjtype,
             table  TYPE tabname,
             field  TYPE fieldname,
           END OF ty_primary,
           tt_primary TYPE STANDARD TABLE OF ty_primary WITH EMPTY KEY,
           BEGIN OF ty_tadir,
             object   TYPE trobjtype,
             obj_name TYPE sobj_name,
             devclass TYPE devclass,
           END OF ty_tadir,
           tt_tadir   TYPE SORTED TABLE OF ty_tadir WITH UNIQUE KEY object obj_name,
           tt_names   TYPE STANDARD TABLE OF sobj_name WITH EMPTY KEY,
           BEGIN OF ty_pkg,
             dlvunit      TYPE tdevc-dlvunit,
             package_kind TYPE tdevc-package_kind,
             pdevclass    TYPE tdevc-pdevclass,
           END OF ty_pkg,
           BEGIN OF ty_expected,
             devclass TYPE devclass,
             parentcl TYPE devclass,
             text_en  TYPE as4text,
             text_de  TYPE as4text,
           END OF ty_expected,
           tt_expected TYPE STANDARD TABLE OF ty_expected WITH EMPTY KEY,
           BEGIN OF ty_finding,
             seqno     TYPE i,
             prio      TYPE i,
             run_ts    TYPE timestampl,
             test_mode TYPE abap_bool,
             status    TYPE string,
             kind      TYPE string,
             category  TYPE string,
             object    TYPE trobjtype,
             obj_name  TYPE sobj_name,
             devclass  TYPE devclass,
             finding   TYPE string,
             action    TYPE string,
             outcome   TYPE string,
             risk      TYPE string,
             explanation TYPE string,
           END OF ty_finding,
           BEGIN OF ty_repo,
             step     TYPE i,
             name     TYPE string,
             selected TYPE abap_bool,
             depends  TYPE string_table,
             url      TYPE string,
             package  TYPE devclass,
             optional TYPE abap_bool,
             text     TYPE string,
           END OF ty_repo,
           tt_repo     TYPE STANDARD TABLE OF ty_repo WITH EMPTY KEY,
           tt_inactive TYPE STANDARD TABLE OF dwinactiv WITH EMPTY KEY,
           tt_devclass TYPE STANDARD TABLE OF devclass WITH EMPTY KEY,
           " content beyond abapGit: launchpad catalogs (installation descriptor), apps and SU24 values
           " (deployment descriptors, BAdI result taken over by component names)
           BEGIN OF ty_c_text,
             langu    TYPE string,
             title    TYPE string,
             subtitle TYPE string,
           END OF ty_c_text,
           tt_c_text TYPE STANDARD TABLE OF ty_c_text WITH EMPTY KEY,
           BEGIN OF ty_c_catalog,
             id     TYPE string,
             titles TYPE tt_c_text,
           END OF ty_c_catalog,
           BEGIN OF ty_c_app,
             catalog         TYPE string,
             semantic_object TYPE string,
             action          TYPE string,
             ui5_app_id      TYPE string,
             bsp             TYPE string,
             texts           TYPE tt_c_text,
           END OF ty_c_app,
           BEGIN OF ty_c_field,
             field  TYPE string,
             values TYPE string_table,
           END OF ty_c_field,
           tt_c_field TYPE STANDARD TABLE OF ty_c_field WITH EMPTY KEY,
           BEGIN OF ty_c_auth,
             object TYPE string,
             okflag TYPE string,
             fields TYPE tt_c_field,
           END OF ty_c_auth,
           tt_c_auth TYPE STANDARD TABLE OF ty_c_auth WITH EMPTY KEY,
           BEGIN OF ty_c_su24,
             object         TYPE string,
             name           TYPE string,
             authorizations TYPE tt_c_auth,
           END OF ty_c_su24,
           BEGIN OF ty_content,
             catalogs TYPE STANDARD TABLE OF ty_c_catalog WITH EMPTY KEY,
             apps     TYPE STANDARD TABLE OF ty_c_app WITH EMPTY KEY,
             su24     TYPE STANDARD TABLE OF ty_c_su24 WITH EMPTY KEY,
           END OF ty_content,
           " result of one deployment descriptor (BAdI method GET_DESCRIPTOR), taken over by component
           " names - a component the BAdI result does not have stays empty
           BEGIN OF ty_c_descriptor,
             launchpad_app TYPE ty_c_app,
             su24          TYPE ty_c_su24,
           END OF ty_c_descriptor,
           " deployment descriptor of one service binding or job catalog of the installation
           BEGIN OF ty_c_object,
             object     TYPE trobjtype,
             obj_name   TYPE sobj_name,
             devclass   TYPE devclass,
             descriptor TYPE ty_c_descriptor,
           END OF ty_c_object,
           BEGIN OF ty_c_error,
             object   TYPE trobjtype,
             obj_name TYPE sobj_name,
             text     TYPE string,
           END OF ty_c_error,
           " choice in a selection popup (repositories, steps)
           BEGIN OF ty_choice,
             sel  TYPE c LENGTH 1,
             name TYPE c LENGTH 30,
             kind TYPE c LENGTH 12,
             info TYPE c LENGTH 250,
           END OF ty_choice,
           tt_choice TYPE STANDARD TABLE OF ty_choice WITH EMPTY KEY,
           ty_category TYPE c LENGTH 14.

    CONSTANTS: c_git     TYPE string VALUE `Git problem`,
               c_install TYPE string VALUE `Installation`,
               c_uninst  TYPE string VALUE `Uninstall`,
               c_struct  TYPE string VALUE `Package`,
               c_follow  TYPE string VALUE `Follow-up`,
               c_tool    TYPE string VALUE `Tool`,
               c_log_tab TYPE tabname VALUE 'ZPRC_GIT_FINDING',
               c_memory  TYPE c LENGTH 30 VALUE 'ZPRC_INSTALL_AND_REPAIR_KIT',
               c_open    TYPE c LENGTH 4 VALUE '@5C@',
               c_done    TYPE c LENGTH 4 VALUE '@5B@',
               c_tested  TYPE c LENGTH 4 VALUE '@5D@',
               c_hint    TYPE c LENGTH 4 VALUE '@1E@'.

    DATA mt_issues   TYPE tt_issue.
    DATA mo_alv      TYPE REF TO cl_salv_table.
    DATA mr_packages TYPE RANGE OF devclass.
    DATA mv_pool       TYPE program.
    DATA mv_pool_error TYPE string.
    DATA mv_critical   TYPE abap_bool.   " a critical repair with go is running
    DATA ms_content       TYPE ty_content.
    DATA mv_content_read  TYPE abap_bool.
    DATA mv_content_error TYPE string.
    DATA mv_content_sources TYPE string.
    " deployment descriptors of the whole installation, read once per run (before anything is deleted)
    DATA mt_descriptors    TYPE STANDARD TABLE OF ty_c_object WITH EMPTY KEY.
    DATA mv_desc_read      TYPE abap_bool.
    DATA mt_content_errors TYPE STANDARD TABLE OF ty_c_error WITH EMPTY KEY.
    DATA mt_badi_missing   TYPE STANDARD TABLE OF ty_c_error WITH EMPTY KEY.
    DATA mt_kind_unknown   TYPE STANDARD TABLE OF ty_c_error WITH EMPTY KEY.
    " selected repositories (names in upper case)
    DATA mt_repo_sel TYPE string_table.
    " execution: SAFE steps (P_SAFE / step popup), deselected SAFE categories, categories listed in
    " the step popup (without "later rounds" only these), explicit go for categories (S_GO, popup, click)
    DATA mv_safe     TYPE abap_bool.
    DATA mv_later    TYPE abap_bool VALUE abap_true.
    DATA mt_skip     TYPE string_table.
    DATA mt_listed   TYPE string_table.
    DATA mr_go       TYPE RANGE OF ty_category.
    DATA mv_executed TYPE abap_bool.
    " subpackages a pull could not create without change recording: "package|repository package"
    DATA mt_record_pkgs TYPE string_table.
    " a pull or purge ran: service groups may be new, the gateway hub cache is outdated
    DATA mv_gw_cache TYPE abap_bool.

    METHODS detect.
    METHODS fix_all.
    METHODS count_status IMPORTING i_status TYPE csequence i_open_only TYPE abap_bool DEFAULT abap_false
                         RETURNING VALUE(r) TYPE i.
    METHODS resolve_packages.
    METHODS root_tree RETURNING VALUE(rt) TYPE tt_devclass.
    METHODS subtree IMPORTING i_root TYPE devclass RETURNING VALUE(rt) TYPE tt_devclass.
    " release-dependent packages (suffix _YYYY) and transport routes
    METHODS system_release RETURNING VALUE(r) TYPE i.
    METHODS required_release IMPORTING i_devclass TYPE devclass RETURNING VALUE(r) TYPE i.
    METHODS release_packages IMPORTING i_root TYPE devclass RETURNING VALUE(rt) TYPE string_table.
    METHODS release_tree RETURNING VALUE(rt) TYPE tt_devclass.
    METHODS transport_mix IMPORTING i_root TYPE devclass RETURNING VALUE(r) TYPE string.
    METHODS exclude_release_remote IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                                   RETURNING VALUE(r) TYPE string.
    METHODS exclude_release IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                            RETURNING VALUE(r) TYPE string.
    METHODS release_content IMPORTING i_package TYPE devclass RETURNING VALUE(rt) TYPE string_table.
    METHODS delete_release_content IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                                   RETURNING VALUE(r) TYPE string.
    METHODS record_objects IMPORTING it_objects TYPE tt_inactive RETURNING VALUE(r) TYPE string.
    METHODS remove_ghosts IMPORTING i_package TYPE devclass RETURNING VALUE(r) TYPE i.
    METHODS in_set IMPORTING i_name TYPE csequence i_devclass TYPE devclass OPTIONAL
                   RETURNING VALUE(r) TYPE abap_bool.
    METHODS select_tadir IMPORTING i_object TYPE trobjtype
                         RETURNING VALUE(rt) TYPE tt_tadir.
    METHODS primary_tables RETURNING VALUE(rt) TYPE tt_primary.
    METHODS object_exists IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name
                                    i_table  TYPE tabname   i_field TYPE fieldname
                          RETURNING VALUE(r) TYPE abap_bool.
    METHODS tadir_exists IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name
                         RETURNING VALUE(r) TYPE abap_bool.
    METHODS table_names IMPORTING i_table TYPE tabname i_field TYPE fieldname i_extra TYPE string OPTIONAL
                        RETURNING VALUE(rt) TYPE tt_names.
    METHODS has_blocking RETURNING VALUE(r) TYPE abap_bool.
    METHODS check_root.
    METHODS add IMPORTING i_prio     TYPE i DEFAULT 3
                          i_kind     TYPE string
                          i_category TYPE csequence
                          i_object   TYPE trobjtype
                          i_name     TYPE sobj_name
                          i_devclass TYPE devclass OPTIONAL
                          i_info     TYPE csequence
                          i_action   TYPE csequence OPTIONAL.

    " git problems
    METHODS find_orphan_tadir.
    METHODS find_drafts_without_tadir.
    METHODS find_no_package.
    METHODS find_language_dash.
    METHODS find_worklist.
    METHODS find_g4ba_without_hash.
    METHODS find_orphan_locks.
    " follow-up tasks and tool
    METHODS find_srvb_without_g4ba.
    METHODS find_g4ba_not_published.
    METHODS find_su24_empty.
    METHODS find_app_auth.
    " content from the deployment descriptors (BAdI of the installation descriptor): launchpad and SU24
    METHODS read_descriptors.
    METHODS add_content_findings IMPORTING i_kind TYPE string.
    METHODS content RETURNING VALUE(rs) TYPE ty_content.
    METHODS content_of IMPORTING i_root     TYPE devclass
                       EXPORTING es_content TYPE ty_content
                                 e_sources  TYPE string
                                 e_error    TYPE string.
    " uninstall: launchpad content and the kit's role of a repository, before its purge
    METHODS role_by_kit RETURNING VALUE(r) TYPE abap_bool.
    METHODS lp_leftovers IMPORTING i_package TYPE devclass RETURNING VALUE(r) TYPE string.
    METHODS delete_lp IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    METHODS find_content.
    METHODS refresh_caches RETURNING VALUE(r) TYPE string.
    METHODS stable_id IMPORTING i_key TYPE string RETURNING VALUE(r) TYPE string.
    METHODS catalog_references IMPORTING i_catalog TYPE string i_broken TYPE abap_bool
                               RETURNING VALUE(r) TYPE string.
    METHODS create_catalog IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    METHODS create_lp_app IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    METHODS create_su24 IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                        RETURNING VALUE(r) TYPE string.
    METHODS exception_text IMPORTING ix TYPE REF TO cx_root RETURNING VALUE(r) TYPE string.
    " Basis steps (P_BASIS): role with the technical catalogs, profile, assignment to P_USER
    METHODS find_basis.
    METHODS create_role IMPORTING i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    METHODS assign_role IMPORTING i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    " business catalog P_BCAT (customizing of this client, not transported)
    METHODS find_bcat.
    METHODS fill_bcat IMPORTING i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    METHODS role_missing_catalogs RETURNING VALUE(rt) TYPE string_table.
    METHODS return_errors IMPORTING it_return TYPE bapirettab RETURNING VALUE(r) TYPE string.
    METHODS user_has IMPORTING i_user   TYPE xubname
                               i_object TYPE ust12-objct
                               i_field1 TYPE ust12-field OPTIONAL
                               i_value1 TYPE ust12-von   OPTIONAL
                               i_field2 TYPE ust12-field OPTIONAL
                               i_value2 TYPE ust12-von   OPTIONAL
                     RETURNING VALUE(r) TYPE abap_bool.
    METHODS find_to_worklist.
    METHODS find_user_mail.
    " package structure and attributes
    METHODS find_missing_packages.
    METHODS find_package_attributes.
    METHODS find_manual_content.
    METHODS move_object IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_target TYPE devclass
                                  i_test   TYPE abap_bool
                        RETURNING VALUE(r) TYPE string.
    METHODS expected_packages RETURNING VALUE(rt) TYPE tt_expected.
    METHODS package_exists IMPORTING i_devclass TYPE devclass RETURNING VALUE(r) TYPE abap_bool.
    " ABAP language version by the installation descriptor ('5' ABAP Cloud, ' ' Standard ABAP)
    METHODS language_of IMPORTING i_devclass TYPE devclass RETURNING VALUE(r) TYPE char1.
    METHODS is_standard IMPORTING i_devclass TYPE devclass RETURNING VALUE(r) TYPE abap_bool.
    METHODS target_attributes IMPORTING i_devclass TYPE devclass
                              EXPORTING e_source   TYPE string
                                        es_attr    TYPE ty_pkg.
    " change recording of the whole tree (abapGit refuses a repository mixing recording and local)
    METHODS tree_recording RETURNING VALUE(r) TYPE tdevc-korrflag.
    METHODS create_package IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                           RETURNING VALUE(r) TYPE string.
    METHODS find_record_packages.
    METHODS create_record_package IMPORTING i_name TYPE sobj_name i_repo TYPE devclass i_test TYPE abap_bool
                                  RETURNING VALUE(r) TYPE string.
    METHODS copy_package_attributes IMPORTING i_name   TYPE sobj_name
                                              i_test   TYPE abap_bool
                                    RETURNING VALUE(r) TYPE string.
    METHODS save_package_attributes IMPORTING i_devclass TYPE devclass
                                              is_attr    TYPE ty_pkg
                                    RETURNING VALUE(r)   TYPE string.
    METHODS record_object IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name
                          RETURNING VALUE(r) TYPE string.
    " risk and explanation per category: SAFE (official API, recorded in P_TRKORR) or CRITICAL
    " (direct table change, data loss, uninstall - only with an explicit go)
    METHODS is_critical IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    METHODS explain IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE string.
    METHODS may_execute IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    " dialog: repositories and steps chosen in popups
    METHODS start_dialog RETURNING VALUE(r) TYPE abap_bool.
    METHODS select_repositories IMPORTING i_dialog TYPE abap_bool RETURNING VALUE(r) TYPE abap_bool.
    METHODS select_steps RETURNING VALUE(r) TYPE abap_bool.
    METHODS popup_select IMPORTING i_title TYPE csequence CHANGING ct_rows TYPE tt_choice
                         RETURNING VALUE(r) TYPE abap_bool.
    METHODS all_selected RETURNING VALUE(r) TYPE abap_bool.
    METHODS add_summary.
    " installation via the abapGit API
    METHODS repo_catalog RETURNING VALUE(rt) TYPE tt_repo.
    METHODS repo_selected RETURNING VALUE(r) TYPE abap_bool.
    METHODS abapgit_installed RETURNING VALUE(r) TYPE abap_bool.
    METHODS git_credentials EXPORTING e_user TYPE string e_token TYPE string.
    METHODS git_pool RETURNING VALUE(r) TYPE program.
    METHODS find_repositories.
    METHODS find_inactive.
    METHODS inactive_objects IMPORTING i_stale TYPE abap_bool DEFAULT abap_false
                             RETURNING VALUE(rt) TYPE tt_inactive.
    METHODS register_repo IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                          RETURNING VALUE(r) TYPE string.
    METHODS pull_repo IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                      RETURNING VALUE(r) TYPE string.
    METHODS activate_inactive IMPORTING i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    " uninstallation (P_UNINST): reverse catalog order, content -> packages -> abapGit registration
    METHODS detect_uninstall.
    METHODS repo_registered IMPORTING i_package TYPE devclass RETURNING VALUE(r) TYPE abap_bool.
    METHODS purge_repo IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                       RETURNING VALUE(r) TYPE string.
    METHODS delete_packages IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                            RETURNING VALUE(r) TYPE string.
    METHODS unregister_repo IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                            RETURNING VALUE(r) TYPE string.

    METHODS fix IMPORTING i_test TYPE abap_bool CHANGING cs_issue TYPE ty_issue.
    METHODS delete_tadir IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                         RETURNING VALUE(r) TYPE string.
    METHODS find_deletion_flag.
    METHODS find_foreign_locks.
    METHODS clear_deletion_flag IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                                RETURNING VALUE(r) TYPE string.
    METHODS delete_object_tables IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                                 RETURNING VALUE(r) TYPE string.
    METHODS delete_worklist IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                            RETURNING VALUE(r) TYPE string.
    METHODS insert_worklist IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                            RETURNING VALUE(r) TYPE string.
    METHODS move_package IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                         RETURNING VALUE(r) TYPE string.
    METHODS set_language_version IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                                 RETURNING VALUE(r) TYPE string.
    METHODS last_message RETURNING VALUE(r) TYPE string.
    METHODS status_text IMPORTING is_issue TYPE ty_issue RETURNING VALUE(r) TYPE string.
    METHODS save.

    METHODS display.
    METHODS on_link_click FOR EVENT link_click OF cl_salv_events_table IMPORTING row column.
ENDCLASS.


CLASS lcl_kit IMPLEMENTATION.

  METHOD set_texts.
    " labels say what happens when the field is set (F1 explains the details)
    t_b01    = 'Mode'.
    t_inst   = 'Install, update or repair'.
    t_uninst = 'Uninstall (deletes objects and data)'.
    t_b02    = 'Installation'.
    t_url    = 'Entry repository (GitHub)'.
    t_all    = 'Root package (all below)'.
    t_trkorr = 'Record changes in request'.
    t_test   = 'Test run only (nothing is changed)'.
    t_adv    = 'Show advanced settings'.
    t_b03    = 'Advanced: repositories and execution without dialog'.
    t_repo   = 'Repositories (empty = required)'.
    t_safe   = 'Execute SAFE steps without asking'.
    t_sgo    = 'Go for CRITICAL categories'.
    t_nodisp = 'No list and no popups (log only)'.
    t_b04    = 'Advanced: packages and object set'.
    t_tplac  = 'Template ABAP Cloud'.
    t_tplnac = 'Template Standard ABAP'.
    t_man    = 'Manual content (ABAP Cloud)'.
    t_mannac = 'Manual content (Standard ABAP)'.
    t_root   = 'Packages (incl. subpackages)'.
    t_pref   = 'Name patterns'.
    t_b05    = 'Advanced: Basis steps (otherwise role administration)'.
    t_basis  = 'Create role, business catalog (local), assign role to user'.
    t_user   = 'User (role, authorization check)'.
    t_role   = 'Role (PFCG)'.
    t_bcat   = 'Business catalog (local)'.
    t_rltrk  = 'Record role in request'.
    t_b06    = 'Advanced: single repairs and tool'.
    t_target = 'Move objects w/o package to'.
    t_langv  = 'Set language version ''-'' to'.
    t_wl     = 'Tool: put CDS/RAP objects into the worklist'.
  ENDMETHOD.


  METHOD apply_defaults.
    " empty settings take the values of the installation descriptor. Role and business catalog are
    " proposals: on the screen they are filled once, an emptied field means "no such step"
    DATA(ls_desc) = lcl_descriptor=>gs.
    IF p_all IS INITIAL.
      p_all = ls_desc-root_package.
    ENDIF.
    IF p_tplac IS INITIAL.
      p_tplac = ls_desc-templates-abap_cloud.
    ENDIF.
    IF p_tplnac IS INITIAL.
      p_tplnac = ls_desc-templates-standard_abap.
    ENDIF.
    IF p_man IS INITIAL.
      p_man = ls_desc-manual_content-abap_cloud.
    ENDIF.
    IF p_mannac IS INITIAL.
      p_mannac = ls_desc-manual_content-standard_abap.
    ENDIF.
    IF s_pref[] IS INITIAL.
      s_pref[] = VALUE #( FOR lv_pattern IN ls_desc-object_patterns
                          ( sign = 'I' option = COND #( WHEN lv_pattern CA '*+' THEN 'CP' ELSE 'EQ' )
                            low = to_upper( lv_pattern ) ) ).
    ENDIF.
    IF i_proposals = abap_true.
      IF p_role IS INITIAL.
        p_role = ls_desc-launchpad-role.
      ENDIF.
      IF p_bcat IS INITIAL.
        p_bcat = ls_desc-launchpad-business_catalog.
      ENDIF.
    ENDIF.
  ENDMETHOD.


  METHOD screen_output.
    " the installation descriptor of the entry repository gives the defaults - read once per URL
    IF gv_desc_url <> p_url.
      gv_desc_url = p_url.
      IF lcl_descriptor=>load( i_url = p_url i_json = p_desc ) = abap_true.
        apply_defaults( abap_true ).
      ELSE.
        MESSAGE lcl_descriptor=>gv_error TYPE 'S' DISPLAY LIKE 'W'.
      ENDIF.
    ENDIF.
    " only the fields of the chosen mode; the rest with "Show advanced settings"
    LOOP AT SCREEN INTO DATA(ls_screen).
      IF ( ls_screen-group1 = 'ADV' AND p_adv = abap_false )
         OR ( ls_screen-group1 = 'URL' AND p_inst = abap_false AND p_adv = abap_false ).
        ls_screen-active = 0.
        MODIFY SCREEN FROM ls_screen.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD screen_check.
    " a real run in a root package with change recording needs a request: every change is recorded
    CHECK sscrfields-ucomm = 'ONLI' AND p_test = abap_false AND p_trkorr IS INITIAL AND p_all IS NOT INITIAL.
    SELECT SINGLE korrflag FROM tdevc WHERE devclass = @p_all INTO @DATA(lv_record).
    IF lv_record = abap_true.
      MESSAGE |Root package { p_all } records changes: enter a request (or start a test run)| TYPE 'E'.
    ENDIF.
  ENDMETHOD.


  METHOD show_help.
    " F1 on a field: what happens, whether it is critical, reversible, transported
    DATA lv_what       TYPE string.
    DATA lv_critical   TYPE string VALUE `No.`.
    DATA lv_reversible TYPE string VALUE `Nothing to undo: the setting itself changes nothing.`.
    DATA lv_transport  TYPE string VALUE `Not applicable.`.
    CASE i_field.
      WHEN 'P_INST'.
        lv_what = `Checks the installation against the installation descriptor and the GitHub repositories, then ` &&
                  `installs what is missing, updates what differs (pull) and repairs what partial pulls left ` &&
                  `behind. An installation is a repair of an empty system. In dialog a popup asks which ` &&
                  `repositories; in a real run a second popup asks which steps to execute.`.
        lv_critical = `The mode itself no. CRITICAL steps (column RISK) run only when you select them explicitly.`.
        lv_reversible = `Per step - column EXPLAIN of the result list.`.
        lv_transport = `Every change is recorded in the request (field "Record changes in request").`.
      WHEN 'P_UNINST'.
        lv_what = `Removes the selected repositories in reverse order: launchpad content first, then all ` &&
                  `objects including table data (abapGit purge), the empty packages and the abapGit ` &&
                  `registration. The deployment descriptors are read before anything is deleted. The empty root ` &&
                  `package stays.`.
        lv_critical = `Yes: every uninstall step is CRITICAL and runs only when you select it.`.
        lv_reversible = `Only by a new installation (table data is lost).`.
        lv_transport = `The deletions are recorded in the request - a transport deletes them in the follow-on ` &&
                       `systems as well. The abapGit registration is local.`.
      WHEN 'P_URL'.
        lv_what = `Entry repository on GitHub. The kit reads installer/installation-descriptor.json on branch main via HTTPS ` &&
                  `(raw.githubusercontent.com, SSL setup as for abapGit). The descriptor names root package, ` &&
                  `templates, package structure with language versions, repositories, deployment descriptor BAdI and ` &&
                  `launchpad catalogs - the kit contains no project-specific values. Reading changes nothing.`.
      WHEN 'P_ALL'.
        lv_what = `Root package of the installation (default from the installation descriptor). The packages of ` &&
                  `the descriptor are created below it, all checks look at this tree only. Create it beforehand ` &&
                  `as ABAP for Cloud Development, together with the two template packages (software component ` &&
                  `and transport layer differ per system).`.
      WHEN 'P_TRKORR'.
        lv_what = `Request in which the kit records every change (packages, pulls, activation, launchpad, SU24), ` &&
                  `so that a transport landscape receives the same state. Needed for a real run when the root ` &&
                  `package records changes; a local root package needs none.`.
        lv_transport = `Yes - this is the request that is transported.`.
      WHEN 'P_TEST'.
        lv_what = `Test run: the kit checks everything and shows for every step what it would do (status ` &&
                  `TESTED). Nothing is changed. Without the check mark the real run starts: in dialog you choose ` &&
                  `the steps in a popup.`.
      WHEN 'P_ADV'.
        lv_what = `Shows all other settings with their defaults from the installation descriptor.`.
      WHEN 'S_REPO'.
        lv_what = `Repositories (names from the installation descriptor) for runs without dialog (SUBMIT, ` &&
                  `background). Empty: install = the required repositories, uninstall = all. Required ` &&
                  `repositories and the repositories a selected one depends on are always included. In dialog ` &&
                  `a popup asks instead.`.
      WHEN 'P_SAFE'.
        lv_what = `Runs without dialog: executes all SAFE steps (official APIs, recorded in the request) in ` &&
                  `rounds until nothing is left - one run installs everything. Without it the kit only checks. ` &&
                  `In dialog a popup asks instead.`.
        lv_reversible = `Per step - column EXPLAIN.`.
        lv_transport = `Yes, in the request.`.
      WHEN 'S_GO'.
        lv_what = `Runs without dialog: CRITICAL categories (column RISK, e.g. UNINST_OBJ, LANG_DASH; patterns ` &&
                  `like UNINST_* allowed) that may run. Critical steps change tables directly where SAP has no ` &&
                  `API, delete data or uninstall; without a go they stay open with GO NEEDED. Read column ` &&
                  `EXPLAIN in a test run first. In dialog you select them in the step popup.`.
        lv_critical = `Yes - this field is the go.`.
        lv_reversible = `Per category - column EXPLAIN.`.
        lv_transport = `Per category - column EXPLAIN.`.
      WHEN 'P_NODISP'.
        lv_what = `No result list and no popups (for SUBMIT from tests): the findings go to memory ID ` &&
                  `ZPRC_INSTALL_AND_REPAIR_KIT and to table ZPRC_GIT_FINDING (if it exists).`.
      WHEN 'P_TPLAC' OR 'P_TPLNAC'.
        lv_what = `Package the customer created as template for the packages of this language version: the ` &&
                  `kit gives new and existing packages of that language version its software component and ` &&
                  `transport layer (PKG_ATTR, package API). Default from the installation descriptor.`.
        lv_reversible = `Package attributes: in SE21/ADT.`.
        lv_transport = `Package changes are recorded in the request (R3TR DEVC).`.
      WHEN 'P_MAN' OR 'P_MANNAC'.
        lv_what = `Package for content that is installed manually and is not part of a repository (service ` &&
                  `groups, SU22 values, technical catalogs, launchpad apps): the kit moves such objects there ` &&
                  `(MANUAL_CONTENT) and creates the launchpad content there. Default from the installation descriptor.`.
        lv_reversible = `Moved objects: move them back.`.
        lv_transport = `Moves and new content are recorded in the request.`.
      WHEN 'S_ROOT'.
        lv_what = `Packages (with subpackages) whose objects are checked; empty = the root package.`.
      WHEN 'S_PREF'.
        lv_what = `Name patterns of the objects (default from the installation descriptor): objects without ` &&
                  `package, sources without TADIR entry and locks are found by name.`.
      WHEN 'P_BASIS'.
        lv_what = `Basis steps, usually done by the role administration: creates or extends the role with the ` &&
                  `technical catalog(s) and the SU24 authorizations, generates the profile, assigns the role ` &&
                  `to the user and fills the business catalog (customizing of this client). Uninstall: deletes ` &&
                  `the role if the kit created it. In dialog the kit asks at the start.`.
        lv_critical = `Changes authorizations of users.`.
        lv_reversible = `In PFCG/SU01 and the Launchpad Content Manager.`.
        lv_transport = `Role: in the customizing request for the role, if given. Business catalog: NOT ` &&
                       `transported (repeat in every client).`.
      WHEN 'P_USER'.
        lv_what = `User whose authorizations for the apps are checked (APP_AUTH, read only) and who gets the role ` &&
                  `with the Basis steps.`.
      WHEN 'P_ROLE'.
        lv_what = `Role of the Basis steps (proposal of the installation descriptor). Empty = no role step. A role ` &&
                  `the kit did not create is never changed, assigned or deleted.`.
      WHEN 'P_BCAT'.
        lv_what = `Business catalog of the Basis steps (proposal of the installation descriptor), customizing of ` &&
                  `this client. Empty = no business catalog step.`.
      WHEN 'P_RLTRK'.
        lv_what = `Customizing request in which the role of the Basis steps is recorded; empty = not recorded.`.
      WHEN 'P_TARGET'.
        lv_what = `Package for objects without valid package (NO_PACKAGE); empty = no repair offered.`.
        lv_reversible = `Assign the objects back.`.
        lv_transport = `Not recorded by the kit.`.
      WHEN 'P_LANGV'.
        lv_what = `ABAP language version for objects with version '-' (LANG_DASH): 5 = ABAP for Cloud ` &&
                  `Development, blank = Standard ABAP.`.
        lv_critical = `The repair is CRITICAL (direct table change) and runs only with a go.`.
      WHEN 'P_WL'.
        lv_what = `Tool: puts the CDS/RAP objects of the installation into the inactive worklist, so that one ` &&
                  `mass activation activates them (e.g. views with errors that are not inactive).`.
        lv_reversible = `Remove them from the worklist.`.
        lv_transport = `Local only; the activation is recorded in a request.`.
      WHEN OTHERS.
        RETURN.
    ENDCASE.
    DATA(lv_html) =
      |<html><body style="font-family:Arial,sans-serif;font-size:10pt">| &&
      |<p><b>What happens:</b> { escape( val = lv_what format = cl_abap_format=>e_html_text ) }</p>| &&
      |<p><b>Critical:</b> { escape( val = lv_critical format = cl_abap_format=>e_html_text ) }</p>| &&
      |<p><b>Reversible:</b> { escape( val = lv_reversible format = cl_abap_format=>e_html_text ) }</p>| &&
      |<p><b>Transported:</b> { escape( val = lv_transport format = cl_abap_format=>e_html_text ) }</p>| &&
      |</body></html>|.
    cl_abap_browser=>show_html( title       = CONV #( i_field )
                                html_string = lv_html
                                size        = cl_abap_browser=>small ).
  ENDMETHOD.


  METHOD run.
    DATA lt_history TYPE tt_issue.
    DATA lv_last_signature TYPE string.
    DATA(lv_dialog) = xsdbool( sy-batch = abap_false AND p_nodisp = abap_false ).

    " installation descriptor: read again for every run (the screen may show an older state)
    IF lcl_descriptor=>load( i_url = p_url i_json = p_desc ) = abap_false.
      add( i_prio = 0 i_kind = c_install i_category = 'NO_DESCRIPTOR' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = lcl_descriptor=>gv_error ).
      add_summary( ).
      save( ).
      IF p_nodisp = abap_false.
        display( ).
      ENDIF.
      RETURN.
    ENDIF.
    " role and business catalog are proposed here only when no screen proposed them
    apply_defaults( xsdbool( gv_desc_url IS INITIAL ) ).
    mv_safe = p_safe.
    mr_go = CORRESPONDING #( s_go[] ).
    IF lv_dialog = abap_true.
      IF start_dialog( ) = abap_false.
        RETURN.
      ENDIF.
    ELSE.
      select_repositories( abap_false ).
    ENDIF.

    " test run: one round, every step shows what it would do. Real run: detection and the chosen
    " steps repeat in rounds while there is progress; a new installation of four repositories needs
    " 8 rounds before the object checks run - the round limit is only a safety net
    DATA(lv_rounds) = COND i( WHEN p_test = abap_true THEN 1 ELSE 16 ).
    DATA(lv_round) = 0.

    resolve_packages( ).
    WHILE lv_round < lv_rounds.
      lv_round += 1.
      IF lv_round > 1.
        " keep what the previous round repaired or tried
        LOOP AT mt_issues INTO DATA(ls_done)
             WHERE result IS NOT INITIAL OR category = 'PULL_LOG' OR category = 'UNINST_LOG'
                OR category = 'UNINST_LP_REF'.
          APPEND ls_done TO lt_history.
        ENDLOOP.
        CLEAR mt_issues.
      ENDIF.

      IF p_uninst = abap_true.
        detect_uninstall( ).
      ELSE.
        detect( ).
      ENDIF.
      IF count_status( i_status = c_open i_open_only = abap_true ) = 0.
        EXIT.
      ENDIF.
      IF p_test = abap_true.
        fix_all( ).
        EXIT.
      ENDIF.
      " dialog: the user chooses the steps after the first detection
      IF lv_round = 1 AND lv_dialog = abap_true AND select_steps( ) = abap_false.
        EXIT.
      ENDIF.
      IF mv_safe = abap_false AND mr_go IS INITIAL.
        EXIT.    " nothing to execute: check only
      ENDIF.
      mv_executed = abap_true.
      fix_all( ).
      " no progress = nothing done AND the same open findings as in the previous round (a pull that
      " fails may create packages whose attributes the next detection repairs, e.g. Standard ABAP
      " subpackages created as ABAP Cloud like their parent)
      DATA(lv_signature) = ``.
      LOOP AT mt_issues INTO DATA(ls_open) WHERE action IS NOT INITIAL AND status <> c_done.
        lv_signature = |{ lv_signature }{ ls_open-category }:{ ls_open-obj_name };|.
      ENDLOOP.
      IF count_status( c_done ) = 0 AND lv_signature = lv_last_signature.
        EXIT.
      ENDIF.
      lv_last_signature = lv_signature.
    ENDWHILE.
    " after a pull or purge: the gateway hub still has the old service groups in its cache (apps
    " fail with "Failed to load UI5 component", gateway log: service alias cache outdated)
    IF mv_gw_cache = abap_true.
      add( i_kind = c_follow i_category = 'GW_CACHE' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = `Pull or uninstall ran: gateway cache and UI5 app index refreshed`
           i_action = 'Refresh caches (SAP reports)' ).
      ASSIGN mt_issues[ lines( mt_issues ) ] TO FIELD-SYMBOL(<ls_cache>).
      <ls_cache>-result = refresh_caches( ).
      <ls_cache>-status = COND #( WHEN <ls_cache>-result CS 'ERROR' THEN c_open ELSE c_done ).
    ENDIF.
    " earlier rounds: kept unless the last round has a row for the same finding (no doubles)
    LOOP AT lt_history INTO DATA(ls_hist) WHERE category <> 'PULL_LOG' AND category <> 'UNINST_LOG'.
      IF line_exists( mt_issues[ category = ls_hist-category obj_name = ls_hist-obj_name ] ).
        DELETE lt_history.
      ENDIF.
    ENDLOOP.
    INSERT LINES OF lt_history INTO mt_issues INDEX 1.

    " log rows of several rounds: each message once
    DATA lt_seen TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    LOOP AT mt_issues INTO DATA(ls_log) WHERE category = 'PULL_LOG' OR category = 'UNINST_LOG'.
      INSERT |{ ls_log-category }{ ls_log-obj_name }{ ls_log-info }| INTO TABLE lt_seen.
      IF sy-subrc <> 0.
        DELETE mt_issues.
      ENDIF.
    ENDLOOP.

    add_summary( ).
    save( ).
    IF p_nodisp = abap_false.
      display( ).
    ENDIF.
  ENDMETHOD.


  METHOD start_dialog.
    " abapGit developer version first: the kit calls its global classes (the standalone version keeps
    " them local to its program) - without it no registration, pull or purge
    IF abapgit_installed( ) = abap_false.
      MESSAGE |abapGit developer version missing (class ZCL_ABAPGIT_REPO_SRV) - the standalone version | &&
              |is not enough. In it: "New Online" https://github.com/abapGit/abapGit into a local package | &&
              |(e.g. $ABAPGIT), pull, then start the kit again.| TYPE 'I' DISPLAY LIKE 'E'.
      RETURN.
    ENDIF.
    " the clear question before anything happens: Basis steps change authorizations of users -
    " installing: create the role and assign it; uninstalling: delete the kit's role
    DATA lv_answer TYPE c LENGTH 1.
    CALL FUNCTION 'POPUP_TO_CONFIRM'
      EXPORTING
        titlebar              = COND string( WHEN p_uninst = abap_true THEN `Delete role and authorizations?`
                                             ELSE `Basis steps (optional)` )
        text_question         = COND string(
          WHEN p_uninst = abap_true
            THEN |Also delete role { p_role } with its authorizations, profile and user assignments? | &&
                 |Only if the kit created it; launchpad apps and catalogs are removed anyway. | &&
                 |No = the role stays (e.g. maintained by the role administration). | &&
                 |Business catalogs stay: after a new installation they work again.|
          " (the popup shows about 400 characters)
          ELSE |Also do the Basis steps? Role { p_role } with the launchpad catalog(s) and SU24 | &&
               |authorizations (open fields *, profile generated), assigned to { p_user } - changes | &&
               |authorizations, usually done by the role administration.| &&
               COND string( WHEN p_bcat IS NOT INITIAL
                 THEN | Business catalog { p_bcat }: gets all apps - LOCAL in client { sy-mandt } | &&
                      |only, NOT transported (repeat in every client/system).| ) )
        text_button_1         = 'Yes'
        text_button_2         = 'No'
        default_button        = COND char1( WHEN p_basis = abap_true THEN '1' ELSE '2' )
        display_cancel_button = abap_true
      IMPORTING
        answer                = lv_answer
      EXCEPTIONS
        OTHERS                = 1.
    CASE lv_answer.
      WHEN '1'. p_basis = abap_true.
      WHEN '2'. p_basis = abap_false.
      WHEN OTHERS. RETURN.
    ENDCASE.
    r = select_repositories( abap_true ).
  ENDMETHOD.


  METHOD select_repositories.
    " install: required repositories always, optional ones by choice, plus what they depend on;
    " uninstall: every repository can be chosen. Without dialog S_REPO decides (empty: install =
    " required ones, uninstall = all)
    DATA lt_rows TYPE tt_choice.
    DATA(lr_names) = s_repo[].
    LOOP AT lr_names ASSIGNING FIELD-SYMBOL(<ls_name>).
      <ls_name>-low = to_upper( <ls_name>-low ).
    ENDLOOP.
    DELETE lr_names WHERE low IS INITIAL.
    DATA(lv_install) = xsdbool( p_uninst = abap_false ).
    LOOP AT lcl_descriptor=>gs-repositories INTO DATA(ls_repo).
      DATA(lv_upper) = to_upper( ls_repo-name ).
      DATA(lv_required) = xsdbool( lv_install = abap_true AND ls_repo-optional = abap_false ).
      DATA(lv_named) = xsdbool( lr_names IS NOT INITIAL AND lv_upper IN lr_names ).
      APPEND VALUE #( sel  = xsdbool( lv_required = abap_true OR lv_named = abap_true
                                      OR ( lr_names IS INITIAL AND lv_install = abap_false ) )
                      name = ls_repo-name
                      kind = COND #( WHEN ls_repo-optional = abap_true THEN 'Optional' ELSE 'Required' )
                      info = ls_repo-description ) TO lt_rows.
    ENDLOOP.
    IF i_dialog = abap_true.
      IF popup_select( EXPORTING i_title = COND string( WHEN lv_install = abap_true
                                                        THEN `Install which repositories? (required ones always)`
                                                        ELSE `Uninstall which repositories? (objects and data)` )
                       CHANGING  ct_rows = lt_rows ) = abap_false.
        RETURN.
      ENDIF.
    ENDIF.
    CLEAR mt_repo_sel.
    LOOP AT lt_rows INTO DATA(ls_row) WHERE sel = abap_true OR kind = 'Required'.
      CHECK ls_row-sel = abap_true OR lv_install = abap_true.
      APPEND to_upper( condense( ls_row-name ) ) TO mt_repo_sel.
    ENDLOOP.
    IF lv_install = abap_true.
      DO lines( lcl_descriptor=>gs-repositories ) TIMES.
        LOOP AT lcl_descriptor=>gs-repositories INTO ls_repo.
          CHECK line_exists( mt_repo_sel[ table_line = to_upper( ls_repo-name ) ] ).
          LOOP AT ls_repo-depends_on INTO DATA(lv_depends).
            IF NOT line_exists( mt_repo_sel[ table_line = to_upper( lv_depends ) ] ).
              APPEND to_upper( lv_depends ) TO mt_repo_sel.
            ENDIF.
          ENDLOOP.
        ENDLOOP.
      ENDDO.
    ENDIF.
    r = abap_true.
  ENDMETHOD.


  METHOD select_steps.
    " real run in dialog: the user chooses the steps of the result - SAFE ones preselected,
    " CRITICAL ones never
    CONSTANTS lc_later TYPE c LENGTH 30 VALUE '(later rounds)'.
    DATA lt_rows TYPE tt_choice.
    LOOP AT mt_issues INTO DATA(ls_issue) WHERE action IS NOT INITIAL AND status = c_open.
      CHECK NOT line_exists( lt_rows[ name = ls_issue-category ] ).
      DATA(lv_count) = 0.
      LOOP AT mt_issues TRANSPORTING NO FIELDS
           WHERE category = ls_issue-category AND action IS NOT INITIAL AND status = c_open.
        lv_count += 1.
      ENDLOOP.
      APPEND VALUE #( sel  = xsdbool( ls_issue-risk <> 'CRITICAL' )
                      name = ls_issue-category
                      kind = ls_issue-risk
                      info = |{ lv_count } x { ls_issue-action } - { ls_issue-explain }| ) TO lt_rows.
    ENDLOOP.
    CHECK lt_rows IS NOT INITIAL.
    APPEND VALUE #( sel = abap_true name = lc_later kind = 'SAFE'
                    info = `SAFE steps that appear only after these steps (e.g. pull after registration): ` &&
                           `execute them as well, so one run installs everything` ) TO lt_rows.
    IF popup_select( EXPORTING i_title = `Execute which steps? (CRITICAL only if selected)`
                     CHANGING  ct_rows = lt_rows ) = abap_false.
      RETURN.
    ENDIF.
    CLEAR: mt_skip, mt_listed, mr_go.
    LOOP AT lt_rows INTO DATA(ls_row).
      IF ls_row-name = lc_later.
        mv_later = ls_row-sel.
        CONTINUE.
      ENDIF.
      APPEND condense( ls_row-name ) TO mt_listed.
      IF ls_row-kind = 'CRITICAL'.
        IF ls_row-sel = abap_true.
          APPEND VALUE #( sign = 'I' option = 'EQ' low = ls_row-name ) TO mr_go.
        ENDIF.
      ELSEIF ls_row-sel = abap_false.
        APPEND condense( ls_row-name ) TO mt_skip.
      ENDIF.
    ENDLOOP.
    mv_safe = abap_true.
    r = abap_true.
  ENDMETHOD.


  METHOD popup_select.
    " SAP's selection popup with check boxes; r = false: cancelled
    DATA lv_exit  TYPE c LENGTH 1.
    DATA lv_title TYPE c LENGTH 80.
    lv_title = i_title.
    DATA(lt_fieldcat) = VALUE slis_t_fieldcat_alv(
      ( fieldname = 'SEL'  tabname = 'CT_ROWS' seltext_s = 'Run' seltext_m = 'Selected' seltext_l = 'Selected'
        checkbox = abap_true input = abap_true outputlen = 3 inttype = 'C' intlen = 1 )
      ( fieldname = 'NAME' tabname = 'CT_ROWS' seltext_s = 'Name' seltext_m = 'Name' seltext_l = 'Name'
        outputlen = 20 inttype = 'C' intlen = 30 )
      ( fieldname = 'KIND' tabname = 'CT_ROWS' seltext_s = 'Kind' seltext_m = 'Kind' seltext_l = 'Kind'
        outputlen = 10 inttype = 'C' intlen = 12 )
      ( fieldname = 'INFO' tabname = 'CT_ROWS' seltext_s = 'Info' seltext_m = 'Description' seltext_l = 'Description'
        outputlen = 120 inttype = 'C' intlen = 250 ) ).
    CALL FUNCTION 'REUSE_ALV_POPUP_TO_SELECT'
      EXPORTING
        i_title               = lv_title
        i_selection           = abap_true
        i_zebra               = abap_true
        i_checkbox_fieldname  = 'SEL'
        i_tabname             = 'CT_ROWS'
        it_fieldcat           = lt_fieldcat
        i_screen_start_column = 5
        i_screen_start_line   = 3
        i_screen_end_column   = 170
        i_screen_end_line     = 20
      IMPORTING
        e_exit                = lv_exit
      TABLES
        t_outtab              = ct_rows
      EXCEPTIONS
        OTHERS                = 1.
    r = xsdbool( sy-subrc = 0 AND lv_exit = abap_false ).
  ENDMETHOD.


  METHOD all_selected.
    r = abap_true.
    LOOP AT lcl_descriptor=>gs-repositories INTO DATA(ls_repo).
      IF NOT line_exists( mt_repo_sel[ table_line = to_upper( ls_repo-name ) ] ).
        r = abap_false.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD may_execute.
    " explicit go (S_GO, step popup, click on the row) for any category; otherwise SAFE steps only
    " with P_SAFE / the step popup, without the ones deselected there
    IF mr_go IS NOT INITIAL AND i_category IN mr_go.
      r = abap_true.
      RETURN.
    ENDIF.
    CHECK is_critical( i_category ) = abap_false AND mv_safe = abap_true.
    r = xsdbool( NOT line_exists( mt_skip[ table_line = i_category ] )
                 AND ( mv_later = abap_true OR line_exists( mt_listed[ table_line = i_category ] ) ) ).
  ENDMETHOD.


  METHOD add_summary.
    " last row: what happened in this run - for a human at a glance and for an AI via SQL
    DATA(lv_done)  = 0.
    DATA(lv_open)  = 0.
    DATA(lv_go)    = 0.
    DATA(lv_error) = 0.
    DATA(lv_hint)  = 0.
    LOOP AT mt_issues INTO DATA(ls_issue) WHERE category <> 'PULL_LOG' AND category <> 'UNINST_LOG'.
      IF ls_issue-result CS 'GO NEEDED'.
        lv_go += 1.
      ELSEIF ls_issue-result CS 'ERROR'.
        lv_error += 1.
      ELSEIF ls_issue-status = c_done.
        lv_done += 1.
      ELSEIF ls_issue-status = c_hint.
        lv_hint += 1.
      ELSE.
        lv_open += 1.
      ENDIF.
    ENDLOOP.
    APPEND VALUE #( prio = 9 status = c_hint kind = 'Summary' category = 'SUMMARY' object = 'DEVC' obj_name = p_all
                    info = |{ COND string( WHEN p_test = abap_true THEN `Test run` ELSE `Run` ) }| &&
                           |{ COND string( WHEN p_uninst = abap_true THEN ` (uninstall)` ) }: | &&
                           |{ lv_done } done, { lv_open } open, { lv_go } need an explicit go, | &&
                           |{ lv_error } error(s), { lv_hint } hint(s); request | &&
                           |{ COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }; | &&
                           |repositories { concat_lines_of( table = mt_repo_sel sep = `, ` ) }| )
           TO mt_issues.
  ENDMETHOD.


  METHOD detect.
    " Prio 0 - precondition: root package exists and is ABAP for Cloud Development (+ abapGit)
    check_root( ).

    " Prio 1 - packages: structure and attributes (language version) before any object
    IF has_blocking( ) = abap_false.
      find_missing_packages( ).
      find_package_attributes( ).
      find_manual_content( ).
      find_record_packages( ).
    ENDIF.

    " Prio 2 - installation: repositories in the order of the descriptor, then activation
    IF has_blocking( ) = abap_false.
      find_foreign_locks( ).
      find_deletion_flag( ).
      find_repositories( ).
      find_inactive( ).
    ENDIF.

    " Prio 3 - objects: only when packages and installation are in order
    IF has_blocking( ) = abap_false.
      find_orphan_tadir( ).
      find_drafts_without_tadir( ).
      find_no_package( ).
      find_language_dash( ).
      find_worklist( ).
      find_g4ba_without_hash( ).
      find_orphan_locks( ).
      find_srvb_without_g4ba( ).
      find_g4ba_not_published( ).
      find_su24_empty( ).
      find_content( ).
      IF p_basis = abap_true. find_basis( ). find_bcat( ). ENDIF.
      find_app_auth( ).
      IF p_wl = abap_true. find_to_worklist( ). ENDIF.
      find_user_mail( ).
    ELSE.
      add( i_prio = 3 i_kind = c_struct i_category = 'POSTPONED' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = `Object checks postponed: repair prio 0-2 first (packages, installation), then run again` ).
    ENDIF.

    SORT mt_issues BY prio kind category object obj_name.
    DELETE ADJACENT DUPLICATES FROM mt_issues COMPARING prio kind category object obj_name.
  ENDMETHOD.



  METHOD fix_all.
    " uninstallation: repositories in reverse catalog order, then the rest of the root tree
    IF p_uninst = abap_true.
      DATA(lt_reverse) = repo_catalog( ).
      SORT lt_reverse BY step DESCENDING.
      LOOP AT lt_reverse INTO DATA(ls_reverse).
        LOOP AT mt_issues ASSIGNING FIELD-SYMBOL(<ls_uninst>)
             WHERE obj_name = ls_reverse-package AND action IS NOT INITIAL.
          fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_uninst> ).
          IF p_test = abap_false.
            COMMIT WORK.
          ENDIF.
        ENDLOOP.
      ENDLOOP.
      LOOP AT mt_issues ASSIGNING <ls_uninst> WHERE action IS NOT INITIAL.
        fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_uninst> ).   " skips what is done
      ENDLOOP.
      IF p_test = abap_false.
        COMMIT WORK.
      ENDIF.
      RETURN.
    ENDIF.

    " deterministic order: precondition, packages, repositories in catalog order (tools, core,
    " demos, tests), activation - then everything else
    DATA(lt_order) = VALUE string_table( ( `PKG_MISSING` ) ( `PKG_ATTR` ) ( `PKG_RECORD` ) ( `MANUAL_CONTENT` )
                                         ( `TADIR_DELFLAG` ) ( `TADIR_STALE` ) ( `REPO_MISSING` ) ( `REPO_RELEASE` ) ( `RELEASE_OBJ` )
                                         ( `REPO_PULL` ) ( `INACTIVE` ) ).
    LOOP AT lt_order INTO DATA(lv_category).
      IF lv_category CP 'REPO*'.
        LOOP AT repo_catalog( ) INTO DATA(ls_repo).
          LOOP AT mt_issues ASSIGNING FIELD-SYMBOL(<ls_issue>)
               WHERE category = lv_category AND obj_name = ls_repo-package.
            fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_issue> ).
          ENDLOOP.
        ENDLOOP.
      ELSE.
        LOOP AT mt_issues ASSIGNING <ls_issue> WHERE category = lv_category.
          fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_issue> ).
        ENDLOOP.
      ENDIF.
      IF p_test = abap_false.
        COMMIT WORK.
      ENDIF.
    ENDLOOP.

    LOOP AT mt_issues ASSIGNING <ls_issue> WHERE action IS NOT INITIAL.
      fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_issue> ).   " skips what is done
    ENDLOOP.
    IF p_test = abap_false.
      COMMIT WORK.
    ENDIF.
  ENDMETHOD.


  METHOD count_status.
    IF i_open_only = abap_true.
      LOOP AT mt_issues TRANSPORTING NO FIELDS WHERE action IS NOT INITIAL AND status = i_status.
        r += 1.
      ENDLOOP.
    ELSE.
      LOOP AT mt_issues TRANSPORTING NO FIELDS WHERE status = i_status.
        r += 1.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD resolve_packages.
    DATA lt_packages TYPE STANDARD TABLE OF devclass WITH EMPTY KEY.

    " object set: S_ROOT, empty = the root package
    IF s_root[] IS INITIAL.
      SELECT devclass FROM tdevc WHERE devclass = @p_all INTO TABLE @lt_packages.
    ELSE.
      SELECT devclass FROM tdevc WHERE devclass IN @s_root INTO TABLE @lt_packages.
    ENDIF.
    DATA(lv_index) = 1.
    WHILE lv_index <= lines( lt_packages ).
      DATA(lv_parent) = lt_packages[ lv_index ].
      SELECT devclass FROM tdevc WHERE parentcl = @lv_parent INTO TABLE @DATA(lt_sub).
      APPEND LINES OF lt_sub TO lt_packages.
      lv_index += 1.
    ENDWHILE.
    mr_packages = VALUE #( FOR p IN lt_packages ( sign = 'I' option = 'EQ' low = p ) ).
  ENDMETHOD.


  METHOD in_set.
    IF s_pref[] IS NOT INITIAL AND i_name IN s_pref.
      r = abap_true.
    ELSEIF mr_packages IS NOT INITIAL AND i_devclass IS NOT INITIAL AND i_devclass IN mr_packages.
      r = abap_true.
    ENDIF.
  ENDMETHOD.


  METHOD select_tadir.
    " Object set = packages OR name patterns
    IF mr_packages IS NOT INITIAL.
      SELECT object, obj_name, devclass FROM tadir
        WHERE pgmid = 'R3TR' AND object = @i_object AND devclass IN @mr_packages AND delflag = @space
        INTO TABLE @DATA(lt_by_package).
      INSERT LINES OF lt_by_package INTO TABLE rt.
    ENDIF.
    IF s_pref[] IS NOT INITIAL.
      SELECT object, obj_name, devclass FROM tadir
        WHERE pgmid = 'R3TR' AND object = @i_object AND obj_name IN @s_pref AND delflag = @space
        INTO TABLE @DATA(lt_by_name).
      LOOP AT lt_by_name INTO DATA(ls_row).
        INSERT ls_row INTO TABLE rt.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD primary_tables.
    rt = VALUE #(
      ( object = 'DEVC' table = 'TDEVC'            field = 'DEVCLASS' )
      ( object = 'DDLS' table = 'DDDDLSRC'         field = 'DDLNAME' )
      ( object = 'DCLS' table = 'ACMDCLSRC'        field = 'DCLNAME' )
      ( object = 'DDLX' table = 'DDLXSRC'          field = 'DDLXNAME' )
      ( object = 'SRVD' table = 'SRVDSRC'          field = 'SRVDNAME' )
      ( object = 'SRVB' table = 'SRVB_HEAD'        field = 'SRVB_NAME' )
      ( object = 'G4BA' table = '/IWBEP/I_V4_MSGR' field = 'GROUP_ID' )
      ( object = 'SMIM' table = 'SMIMLOIO'         field = 'LOIO_ID' )
      ( object = 'WAPA' table = 'O2APPL'           field = 'APPLNAME' )
      ( object = 'SICF' table = 'ICFSERVICE'       field = 'ICF_NAME' )
      ( object = 'CLAS' table = 'SEOCLASS'         field = 'CLSNAME' )
      ( object = 'INTF' table = 'SEOCLASS'         field = 'CLSNAME' )
      ( object = 'PROG' table = 'TRDIR'            field = 'NAME' )
      ( object = 'TABL' table = 'DD02L'            field = 'TABNAME' )
      ( object = 'DTEL' table = 'DD04L'            field = 'ROLLNAME' )
      ( object = 'DOMA' table = 'DD01L'            field = 'DOMNAME' )
      ( object = 'SUSH' table = 'USOBHASH'         field = 'NAME' )
      ( object = 'SUSO' table = 'TOBJ'             field = 'OBJCT' )
      ( object = 'BDEF' table = 'PROGDIR'          field = 'NAME' )
      ( object = 'ENHS' table = 'ENHSPOTHEADER'    field = 'ENHSPOT' )
      ( object = 'AUTH' table = 'AUTHX'            field = 'FIELDNAME' )
      ( object = 'SAJC' table = 'APJ_W_JCE_ROOT'   field = 'JOB_CATALOG_ENTRY_NAME' )
      ( object = 'SAJT' table = 'APJ_W_JT_ROOT'    field = 'JOB_TEMPLATE_NAME' ) ).
  ENDMETHOD.


  METHOD object_exists.
    DATA lv_count TYPE i.
    DATA(lv_name) = CONV string( i_name ).
    DATA(lv_where) = ``.

    CASE i_object.
      WHEN 'SICF'.
        " TADIR: ICF name (15) + GUID of the parent node (25)
        lv_where = |ICF_NAME = '{ i_name(15) }' AND ICFPARGUID = '{ i_name+15(25) }'|.
      WHEN 'SUSH'.
        " TADIR: hash (30) + type (2)
        lv_where = |NAME = '{ i_name(30) }' AND TYPE = '{ i_name+30(2) }'|.
      WHEN 'BDEF'.
        " source in an include: name padded with '=' to 30 characters + 'BD'
        DATA(lv_include) = condense( lv_name ).
        WHILE strlen( lv_include ) < 30.
          lv_include = lv_include && `=`.
        ENDWHILE.
        lv_where = |{ i_field } = '{ lv_include }BD'|.
      WHEN OTHERS.
        REPLACE ALL OCCURRENCES OF `'` IN lv_name WITH `''`.
        lv_where = |{ i_field } = '{ lv_name }'|.
    ENDCASE.

    TRY.
        SELECT COUNT(*) FROM (i_table) WHERE (lv_where) INTO @lv_count.
        r = boolc( lv_count > 0 ).
      CATCH cx_sy_dynamic_osql_error.
        " table does not exist on this release: no finding
        r = abap_true.
    ENDTRY.
  ENDMETHOD.


  METHOD tadir_exists.
    SELECT SINGLE @abap_true FROM tadir
      WHERE pgmid = 'R3TR' AND object = @i_object AND obj_name = @i_name
      INTO @r.
  ENDMETHOD.


  METHOD table_names.
    " names in a source table that match the name patterns
    CHECK s_pref[] IS NOT INITIAL.
    DATA(lv_fields) = |DISTINCT { i_field }|.
    DATA(lv_where)  = |{ i_field } IN @s_pref{ i_extra }|.
    TRY.
        SELECT (lv_fields) FROM (i_table) WHERE (lv_where) INTO TABLE @rt.
      CATCH cx_sy_dynamic_osql_error.
        CLEAR rt.
    ENDTRY.
  ENDMETHOD.


  METHOD add.
    APPEND VALUE #( prio     = i_prio
                    status   = COND #( WHEN i_action IS INITIAL THEN c_hint ELSE c_open )
                    kind     = i_kind
                    category = i_category
                    object   = i_object
                    obj_name = i_name
                    devclass = i_devclass
                    info     = i_info
                    action   = i_action
                    risk     = COND #( WHEN i_action IS INITIAL THEN space
                                       WHEN is_critical( i_category ) = abap_true THEN 'CRITICAL'
                                       ELSE 'SAFE' )
                    explain  = explain( i_category ) ) TO mt_issues.
  ENDMETHOD.


  METHOD is_critical.
    " critical = no official API for the change, data is deleted, or uninstall
    r = xsdbool( i_category = 'LANG_DASH' OR i_category = 'DRAFT_NOTADIR' OR i_category = 'G4BA_NOHASH'
              OR i_category = 'RELEASE_OBJ' OR i_category = 'TADIR_DELFLAG' OR i_category CP 'UNINST_*' ).
  ENDMETHOD.


  METHOD explain.
    " one text per category for human and AI alike: what the repair does, how it reaches a
    " transport landscape, its long-term effect and whether it can be undone
    r = SWITCH #( i_category
      WHEN 'NO_DESCRIPTOR'  THEN `Hint only: the installation descriptor (installer/installation-descriptor.json of the entry ` &&
                                 `repository, branch main) could not be read or is invalid - nothing was checked. ` &&
                                 `Check the repository URL, the SSL setup (STRUST, as for abapGit) or pass P_DESC.`
      WHEN 'ROOT_LANG'      THEN `Hint only: the root package must be ABAP for Cloud Development, otherwise new ` &&
                                 `subpackages inherit Standard ABAP. The package API cannot change the language version ` &&
                                 `of an existing package (only a direct table change could - not done by the kit): ` &&
                                 `create the root package again as ABAP for Cloud Development while it is empty.`
      WHEN 'PKG_MISSING'    THEN `Creates the package via the package API with the language version of the installation ` &&
                                 `descriptor and component and transport layer of the template; recorded in ` &&
                                 `P_TRKORR. Long-term: the repositories are pulled into it. Reversible: delete the empty package.`
      WHEN 'PKG_ATTR'       THEN `Sets software component, transport layer and change recording via the package API ` &&
                                 `(IF_PACKAGE->SET_ALL_ATTRIBUTES); recorded in P_TRKORR, so the follow-on systems get ` &&
                                 `the same attributes. Long-term: decides where changes are transported. Reversible in ` &&
                                 `SE21/ADT; SAP refuses changes that do not fit the content.`
      WHEN 'PKG_LANG'       THEN `Hint only: the ABAP language version of the package differs from the installation ` &&
                                 `descriptor. The package API cannot change it (IF_PACKAGE has no setter; only a direct ` &&
                                 `table change could - not done by the kit). While the package is empty: delete it, the ` &&
                                 `next run creates it with the right language version.`
      WHEN 'MANUAL_CONTENT' THEN `Moves the object to the package for manual content (TR_TADIR_INTERFACE) and records it ` &&
                                 `in P_TRKORR. Long-term: abapGit no longer tries to delete it on every pull. Reversible: move back.`
      WHEN 'PKG_RECORD'     THEN `Creates a subpackage of a repository that abapGit could not create ("Change recording ` &&
                                 `must be activated") via the package API with change recording, parent from the ` &&
                                 `repository folders, recorded in P_TRKORR; the next pull fills it. Reversible: delete it.`
      WHEN 'TADIR_STALE'    THEN `Deletes a TADIR entry with deletion flag whose object is gone and that is in no open ` &&
                                 `request (the request was released or deleted) via TR_TADIR_INTERFACE. Otherwise CTS ` &&
                                 `still treats the name as recorded: a new package demands change recording, a new ` &&
                                 `object finds no task. Not recorded (nothing to transport). Reversible: not needed.`
      WHEN 'LOCK_FOREIGN'   THEN `Hint only: objects of the installation are locked in another open request than ` &&
                                 `P_TRKORR. CTS records their deletion (uninstall) or new version (pull) only there and ` &&
                                 `refuses P_TRKORR ("No task for editing objects", "Change recording must be activated"). ` &&
                                 `Release the request or merge it into P_TRKORR (SE09) - the owner decides.`
      WHEN 'TADIR_DELFLAG'  THEN `CRITICAL: clears the deletion flag of an existing object directly in TADIR (the API ` &&
                                 `ignores the flag for entries locked in an open request) and records the object in ` &&
                                 `P_TRKORR, so a transport carries the object instead of its deletion. Long-term: abapGit ` &&
                                 `no longer treats it as missing. Reversible: delete the object.`
      WHEN 'REPO_MISSING'   THEN `Registers the GitHub repository in abapGit (local setting, not transported) and ` &&
                                 `excludes packages for newer releases. Long-term: the package is synchronized with GitHub. ` &&
                                 `Reversible: remove the repository in abapGit (objects stay).`
      WHEN 'REPO_RELEASE'   THEN `Excludes folders for a newer release in the local abapGit settings (not transported, ` &&
                                 `the repository is unchanged). Reversible in the abapGit repository settings.`
      WHEN 'RELEASE_OBJ'    THEN `CRITICAL: deletes objects that need a newer release via the abapGit API (they cannot ` &&
                                 `work here); the deletion is recorded in P_TRKORR. Directory entries left behind in the ` &&
                                 `open request get the deletion flag directly (no API). A new installation does not need ` &&
                                 `this: the folders are excluded before the first pull. Reversible on a newer release by a pull.`
      WHEN 'REPO_PULL'      THEN `Pulls the repository via the abapGit API: overwrite yes, data loss no; all changes are ` &&
                                 `recorded in P_TRKORR (transport). Long-term: the system has the GitHub state. Reversible ` &&
                                 `only by pulling an older state.`
      WHEN 'INACTIVE'       THEN `Records inactive objects in P_TRKORR (RS_CORR_INSERT) and activates them in passes. ` &&
                                 `Long-term: the objects run. Reversible: version management.`
      WHEN 'ORPHAN_TADIR'   THEN `Removes the object directory entry of an object that no longer exists ` &&
                                 `(TR_TADIR_INTERFACE). No object, so nothing to transport; blocks new imports otherwise. Not needed to undo.`
      WHEN 'NO_PACKAGE'     THEN `Assigns the object to P_TARGET via TR_TADIR_INTERFACE. Long-term: the object belongs ` &&
                                 `to that package and its transport route. Reversible: assign back.`
      WHEN 'WORKLIST'       THEN `Removes a worklist entry without object or without inactive version via the worklist API. ` &&
                                 `The active version stays as it is. Local only, nothing to transport.`
      WHEN 'SRVB_NO_G4BA'   THEN `Puts the binding into the inactive worklist (API) so that a mass activation takes it. ` &&
                                 `Local only; the activation itself is recorded in a request.`
      WHEN 'TO_WORKLIST'    THEN `Puts the object into the inactive worklist (API) so that a mass activation takes it. ` &&
                                 `Local only; the activation itself is recorded in a request.`
      WHEN 'USER_NO_MAIL'   THEN `Hint only (ABAP-PRC specific): maintain the mail address in SU01 (the kit changes ` &&
                                 `no user data).`
      WHEN 'SU24_EMPTY'     THEN `Hint only: maintain SU24 default values (SU22/SU24 are not part of the repositories).`
      WHEN 'APP_AUTH'       THEN `Read only: lists what the application needs (S_START R3TR G4BA/SAJC <name> - the ` &&
                                 `start check of OData V4 services on S/4 -, SU24 proposals per activity) and checks P_USER with the standard check ` &&
                                 `AUTHORITY_CHECK (another user than yourself needs S_RFC for SU_RAUTH_CHECK_FOR_USER). ` &&
                                 `Roles are maintained by the role administration (PFCG), not by the kit.`
      WHEN 'AUTH_REQUEST'   THEN `Hint only: send this text to the role administration (Basis). With SU24 proposals ` &&
                                 `PFCG proposes the values when the service or job catalog is added to the role menu.`
      WHEN 'LP_CATALOG'     THEN `Creates the technical catalog (UIAC) with SAP's launchpad API CL_SUI_TM_CAT_WRITER ` &&
                                 `in the Standard ABAP package for manual content (P_MANNAC), recorded in P_TRKORR - a ` &&
                                 `transport brings it to the follow-on systems. Never overwrites. Business catalogs, spaces ` &&
                                 `and roles stay with the role administration (client-dependent). Reversible: delete the UIAC.`
      WHEN 'LP_APP'         THEN `Creates the launchpad app descriptor item (UIAD: target mapping and tile) with SAP's ` &&
                                 `launchpad API CL_SUI_TM_APP_WRITER in P_MANNAC, recorded in P_TRKORR. Only when the BSP ` &&
                                 `exists; never overwrites (found by catalog, semantic object and action). App and tile ` &&
                                 `ID are derived from catalog, semantic object and action (MD5), so a new installation ` &&
                                 `gets the same IDs and business catalogs keep working. Clear the ` &&
                                 `launchpad caches afterwards (/UI2/INVALIDATE_GLOBAL_CACHES). Reversible: delete the UIAD.`
      WHEN 'SU24_MISSING'   THEN `Writes the SU24 default values of the application (from its deployment descriptor) with ` &&
                                 `SAP's SU24 API CL_SU2X_API incl. its consistency check, recorded in P_TRKORR. Only when ` &&
                                 `no SU24 values exist yet. Long-term: PFCG proposes these values for every role that ` &&
                                 `contains the application. Reversible: SU24, delete the values.`
      WHEN 'SU24_WAITING'   THEN `Hint only: the application has no hash yet (USOBHASH) - it appears after the service ` &&
                                 `binding is activated; the next run writes the SU24 values.`
      WHEN 'GW_CACHE'       THEN `After a pull or uninstall the kit clears the gateway cache (SAP report ` &&
                                 `/IWFND/R_MED_CACHE_CLEANUP, like transaction /IWFND/CACHE_CLEANUP) and recalculates the ` &&
                                 `UI5 app index of the apps (/UI5/APP_INDEX_CALCULATE). Otherwise the hub may still know the ` &&
                                 `old service groups and the apps fail with "Failed to load UI5 component". No objects ` &&
                                 `change, nothing to transport; in follow-on systems do the same after the import.`
      WHEN 'LP_BROKEN_REF'  THEN `Hint only: business catalogs (role administration) reference tiles ` &&
                                 `or target mappings of the technical catalog that no longer exist - after an uninstall ` &&
                                 `and a new installation of apps that an older kit had created with random IDs (today ` &&
                                 `the IDs are stable), or after apps were changed by hand. The kit repairs only the ` &&
                                 `business catalog P_BCAT of this client (Basis step BASIS_BCAT, local); for the others ` &&
                                 `in the Launchpad Content Manager remove the broken references and add the apps of the ` &&
                                 `technical catalog again.`
      WHEN 'UNINST_LP_REF'  THEN `Hint only (uninstall): business catalogs reference apps of this technical catalog. The ` &&
                                 `uninstall deletes the apps - until ABAP-PRC is installed again these business catalogs ` &&
                                 `show nothing for them (an open error in the system). A new installation creates the ` &&
                                 `apps with the same IDs (derived from catalog, semantic object and action), so the ` &&
                                 `references work again without changes. Apps created by an older kit had random IDs: ` &&
                                 `their references stay broken (see LP_BROKEN_REF).`
      WHEN 'CONTENT'        THEN `Hint only: which service bindings and job catalogs have a deployment descriptor (BAdI ` &&
                                 `per kind in deploymentDescriptors: fioriApp = service bindings, applicationJob = job catalogs; ` &&
                                 `one implementation per object, filter = object name) - ` &&
                                 `read the implementing classes in ADT to see what is created. Catalog titles come ` &&
                                 `from the installation descriptor.`
      WHEN 'CONTENT_ERROR'  THEN `Hint only: a deployment descriptor could not be called, e.g. two BAdI implementations for ` &&
                                 `the same object (exactly one is allowed) or an app in a catalog that the installation ` &&
                                 `descriptor does not name. Its content is not created.`
      WHEN 'DEPLOY_KIND'    THEN `Hint only: the installation descriptor names a kind of deployment descriptor that this ` &&
                                 `version of the kit does not know - its objects are not checked. Use a newer kit.`
      WHEN 'BADI_MISSING'   THEN `Hint only: the BAdI of the deployment descriptors (deploymentDescriptors) ` &&
                                 `does not exist in this system yet or its interface has no method GET_DESCRIPTOR - ` &&
                                 `launchpad and SU24 content is not checked. It comes with the repository that defines ` &&
                                 `it (pull it, then run again).`
      WHEN 'UNINST_LP'      THEN `CRITICAL (uninstall): deletes the launchpad apps that the deployment descriptors of the ` &&
                                 `repository define and the catalogs only they use (SAP launchpad API, recorded in ` &&
                                 `P_TRKORR) and - with P_BASIS ` &&
                                 `- the role P_ROLE if the kit created it (comment line), incl. user assignments and ` &&
                                 `profile (PFCG). Runs before the purge because the deployment descriptors go with it. SU24 ` &&
                                 `values stay (harmless, used again after a new installation). Reversible: new installation.`
      WHEN 'BASIS_FOREIGN'  THEN `Hint only: a role with the name P_ROLE exists that the kit did not create (no comment ` &&
                                 `line of the kit). The kit neither changes, assigns nor deletes it - the role ` &&
                                 `administration adds the listed technical catalog(s). Other name: P_ROLE.`
      WHEN 'BASIS_ROLE'     THEN `Basis step (only with P_BASIS / Yes at the start): creates or extends the PFCG role ` &&
                                 `P_ROLE with the technical launchpad catalog(s) as menu (as SAP does with SAP_*_TCR_T ` &&
                                 `roles), takes the authorizations from SU24, fills open fields with * (all processes) ` &&
                                 `and generates the profile - PFCG APIs (PRGN_*, CL_PFCG_MENU_MODIFY), recorded in ` &&
                                 `P_RLTRK if given. Long-term: users of the role can start the apps. Reversible: PFCG.`
      WHEN 'BASIS_USER'     THEN `Basis step (only with P_BASIS / Yes at the start): assigns P_ROLE to P_USER (adds ` &&
                                 `it, other roles stay; PRGN_RFC_ADD_USERS incl. user comparison) and clears the ` &&
                                 `launchpad cache of the user. Changes the authorizations of that user. Reversible: SU01/PFCG.`
      WHEN 'BASIS_BCAT'     THEN `Basis step (only with P_BASIS / Yes at the start and P_BCAT): creates the business ` &&
                                 `catalog P_BCAT if missing and adds a reference to every tile and target mapping of the ` &&
                                 `technical catalog(s); references to apps that no longer exist are removed, other ` &&
                                 `entries stay. SAP's page builder API /UI2/CL_PB_API_CATALOG_PUB (customizing layer). ` &&
                                 `LOCAL: only this client, NOT transported, no request - repeat in every client and ` &&
                                 `system (kit or Launchpad Content Manager /UI2/FLPCM_CUST). Roles that contain P_BCAT ` &&
                                 `show the apps. Uninstall keeps it: the app IDs are stable, after a new installation ` &&
                                 `the references work again. Reversible: /UI2/FLPCM_CUST.`
      WHEN 'BASIS_BCAT_FGN' THEN `Hint only: P_BCAT exists as cross-client business catalog (configuration layer). ` &&
                                 `The page builder API records such a change only with a dialog, so the kit does not ` &&
                                 `change it: add the apps of the technical catalog(s) in /UI2/FLPCM_CONF.`
      WHEN 'LANG_DASH'      THEN `CRITICAL: sets the ABAP language version directly in the DDIC table (no SAP API for ` &&
                                 `this repair). Not transported by itself: activate the object afterwards so that a ` &&
                                 `request carries it, or repeat the repair in every system. Reversible only by the same direct change.`
      WHEN 'DRAFT_NOTADIR'  THEN `CRITICAL: deletes the rows of a source without TADIR entry directly from its tables ` &&
                                 `(ADT cannot delete it). The data is gone, nothing is transported - repeat in every system ` &&
                                 `where it occurs. Not reversible (pull the object again if it was needed).`
      WHEN 'G4BA_NOHASH'    THEN `CRITICAL: deletes a service group created by table copy (no USOBHASH) directly from its ` &&
                                 `tables; activating the binding creates it again properly. Not transported; not reversible.`
      WHEN 'UNINST_OBJ'     THEN `CRITICAL: deletes all objects of the repository incl. table data (abapGit purge, ` &&
                                 `recorded in P_TRKORR - a transport deletes them in the follow-on systems too). Leftover ` &&
                                 `directory entries without object and the deletion flags of the open request are removed ` &&
                                 `directly, so a new installation starts clean. Not reversible except by a new installation.`
      WHEN 'UNINST_PKG'     THEN `CRITICAL: deletes the empty packages (abapGit API, recorded). Before that, TADIR entries ` &&
                                 `with deletion flag of the open request are removed directly - the request keeps the deletion. ` &&
                                 `Reversible by a new installation.`
      WHEN 'UNINST_REPO'    THEN `CRITICAL: removes the abapGit registration (local, not transported). Reversible: register again.`
      ELSE `` ).
  ENDMETHOD.


  METHOD find_orphan_tadir.
    LOOP AT primary_tables( ) INTO DATA(ls_primary).
      LOOP AT select_tadir( ls_primary-object ) INTO DATA(ls_tadir).
        IF object_exists( i_object = ls_primary-object i_name = ls_tadir-obj_name
                          i_table  = ls_primary-table  i_field = ls_primary-field ) = abap_false.
          add( i_kind = c_git i_category = 'ORPHAN_TADIR' i_object = ls_primary-object
               i_name = ls_tadir-obj_name i_devclass = ls_tadir-devclass
               i_info = |No object in { ls_primary-table }: the TADIR entry is left over and blocks new imports with this name|
               i_action = 'Delete TADIR entry' ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_drafts_without_tadir.
    LOOP AT primary_tables( ) INTO DATA(ls_primary)
         WHERE object = 'DDLS' OR object = 'DCLS' OR object = 'DDLX' OR object = 'SRVD' OR object = 'SRVB'.
      LOOP AT table_names( i_table = ls_primary-table i_field = ls_primary-field ) INTO DATA(lv_name).
        IF tadir_exists( i_object = ls_primary-object i_name = lv_name ) = abap_false.
          add( i_kind = c_git i_category = 'DRAFT_NOTADIR' i_object = ls_primary-object i_name = lv_name
               i_info = |Source in { ls_primary-table } without TADIR entry: ADT can neither open nor delete it|
               i_action = 'Delete source' ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_no_package.
    CHECK s_pref[] IS NOT INITIAL.
    SELECT t~object, t~obj_name, t~devclass
      FROM tadir AS t
      LEFT OUTER JOIN tdevc AS d ON d~devclass = t~devclass
      WHERE t~pgmid    = 'R3TR'
        AND t~object   <> 'DEVC'
        AND t~obj_name IN @s_pref
        AND t~delflag  = @space
        AND t~devclass NOT LIKE '$%'
        AND d~devclass IS NULL
      INTO TABLE @DATA(lt_rows).
    LOOP AT lt_rows INTO DATA(ls_row).
      add( i_kind = c_git i_category = 'NO_PACKAGE' i_object = ls_row-object i_name = ls_row-obj_name
           i_devclass = ls_row-devclass
           i_info = COND string( WHEN ls_row-devclass IS INITIAL
                                 THEN `No package: no software component, transport or abapGit folder`
                                 ELSE |Package { ls_row-devclass } does not exist: the object is outside every repository| )
           i_action = COND string( WHEN p_target IS NOT INITIAL THEN |Move to { p_target }| ) ).
    ENDLOOP.
  ENDMETHOD.


  METHOD find_language_dash.
    DATA(lt_checks) = VALUE string_table( ( `DD02L;TABNAME;TABL` ) ( `DDDDLSRC;DDLNAME;DDLS` ) ).
    LOOP AT lt_checks INTO DATA(lv_check).
      SPLIT lv_check AT ';' INTO DATA(lv_table) DATA(lv_field) DATA(lv_object).
      LOOP AT table_names( i_table = CONV #( lv_table ) i_field = CONV #( lv_field )
                           i_extra = ` AND ABAP_LANGUAGE_VERSION = '-'` ) INTO DATA(lv_name).
        add( i_kind = c_git i_category = 'LANG_DASH' i_object = CONV #( lv_object ) i_name = lv_name
             i_info = |Language version '-' in { lv_table } (abapGit "Ignore"): cannot be activated or deleted|
             i_action = |Set language version '{ p_langv }'| ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_worklist.
    SELECT DISTINCT object, obj_name FROM dwinactiv
      WHERE object IN ( 'DDLS', 'DCLS', 'DDLX', 'SRVD', 'SRVB', 'BDEF', 'TABL', 'DTEL', 'DOMA', 'PROG', 'CLAS', 'INTF' )
      INTO TABLE @DATA(lt_rows).
    LOOP AT lt_rows INTO DATA(ls_row).
      DATA(lv_name) = CONV sobj_name( ls_row-obj_name ).
      CHECK in_set( lv_name ) = abap_true.
      IF tadir_exists( i_object = ls_row-object i_name = lv_name ) = abap_false.
        add( i_kind = c_git i_category = 'WORKLIST' i_object = ls_row-object i_name = lv_name
             i_info = `In the inactive worklist, but no TADIR entry: every mass activation stumbles over it`
             i_action = 'Remove from worklist' ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_g4ba_without_hash.
    LOOP AT select_tadir( 'G4BA' ) INTO DATA(ls_g4ba).
      DATA(lv_hash) = abap_false.
      SELECT SINGLE @abap_true FROM usobhash
        WHERE pgmid = 'R3TR' AND object = 'G4BA' AND obj_name = @ls_g4ba-obj_name
        INTO @lv_hash.
      IF lv_hash = abap_false
         AND object_exists( i_object = 'G4BA' i_name = ls_g4ba-obj_name
                            i_table = '/IWBEP/I_V4_MSGR' i_field = 'GROUP_ID' ) = abap_true.
        add( i_kind = c_git i_category = 'G4BA_NOHASH' i_object = 'G4BA' i_name = ls_g4ba-obj_name
             i_devclass = ls_g4ba-devclass
             i_info = `No USOBHASH (G4BA from a table copy): SU24 does not find the service. Activate the SRVB afterwards`
             i_action = 'Delete G4BA' ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_orphan_locks.
    SELECT trkorr, object, lokey FROM tlock
      WHERE lokey LIKE 'Z%' OR lokey LIKE 'Y%' OR lokey LIKE '/%'
      INTO TABLE @DATA(lt_locks).
    LOOP AT lt_locks INTO DATA(ls_lock).
      " base name: lock keys are padded with null bytes and may carry suffixes (sub-object, ADIR, ...)
      DATA(lv_key) = CONV string( ls_lock-lokey ).
      FIND FIRST OCCURRENCE OF REGEX `^[A-Z0-9_/]+` IN lv_key MATCH LENGTH DATA(lv_len).
      CHECK sy-subrc = 0.
      DATA(lv_base) = substring( val = lv_key len = lv_len ).
      DATA(lv_name) = CONV sobj_name( lv_base ).
      CHECK in_set( lv_name ) = abap_true.
      SELECT trkorr FROM e070
        WHERE trkorr = @ls_lock-trkorr OR strkorr = @ls_lock-trkorr
        INTO TABLE @DATA(lt_requests).
      DATA(lv_found) = abap_false.
      IF lt_requests IS NOT INITIAL.
        " any object type: the request may hold the object as R3TR or as LIMU sub-object
        DATA(lv_like) = |{ lv_base }%|.
        SELECT obj_name FROM e071
          FOR ALL ENTRIES IN @lt_requests
          WHERE trkorr = @lt_requests-trkorr AND obj_name LIKE @lv_like
          INTO TABLE @DATA(lt_e071).
        lv_found = boolc( lt_e071 IS NOT INITIAL ).
      ENDIF.
      IF lv_found = abap_false.
        add( i_kind = c_git i_category = 'LOCK_ORPHAN' i_object = ls_lock-object i_name = lv_name
             i_info = |Locked in { ls_lock-trkorr } without entry in the request: blocks moving and deleting. Release the request| ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_srvb_without_g4ba.
    LOOP AT select_tadir( 'SRVB' ) INTO DATA(ls_srvb).
      CHECK object_exists( i_object = 'SRVB' i_name = ls_srvb-obj_name
                           i_table = 'SRVB_HEAD' i_field = 'SRVB_NAME' ) = abap_true.
      IF object_exists( i_object = 'G4BA' i_name = ls_srvb-obj_name
                        i_table = '/IWBEP/I_V4_MSGR' i_field = 'GROUP_ID' ) = abap_false.
        add( i_kind = c_follow i_category = 'SRVB_NO_G4BA' i_object = 'SRVB' i_name = ls_srvb-obj_name
             i_devclass = ls_srvb-devclass
             i_info = `Service binding not activated: no service group, the service cannot be published and SU24 does not find it`
             i_action = 'To worklist (then activate)' ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_g4ba_not_published.
    DATA lv_count TYPE i.
    LOOP AT select_tadir( 'G4BA' ) INTO DATA(ls_g4ba).
      CHECK object_exists( i_object = 'G4BA' i_name = ls_g4ba-obj_name
                           i_table = '/IWBEP/I_V4_MSGR' i_field = 'GROUP_ID' ) = abap_true.
      DATA(lv_where) = |GROUP_ID = '{ ls_g4ba-obj_name }'|.
      TRY.
          SELECT COUNT(*) FROM ('/IWFND/C_V4_MSGR') WHERE (lv_where) INTO @lv_count.
        CATCH cx_sy_dynamic_osql_error.
          CONTINUE.
      ENDTRY.
      IF lv_count = 0.
        add( i_kind = c_follow i_category = 'G4BA_NOPUBL' i_object = 'G4BA' i_name = ls_g4ba-obj_name
             i_devclass = ls_g4ba-devclass
             i_info = `Service group not published: the app gets no data. /IWFND/V4_ADMIN, Publish Service Groups, alias LOCAL` ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_su24_empty.
    " registered applications (USOBHASH) of the object set without SU24 values
    DATA(ls_content) = content( ).
    DATA(lt_apps) = VALUE tt_tadir( ).
    INSERT LINES OF select_tadir( 'G4BA' ) INTO TABLE lt_apps.
    INSERT LINES OF select_tadir( 'SAJC' ) INTO TABLE lt_apps.
    LOOP AT lt_apps INTO DATA(ls_app).
      SELECT SINGLE name, type FROM usobhash
        WHERE pgmid = 'R3TR' AND object = @ls_app-object AND obj_name = @ls_app-obj_name
        INTO @DATA(ls_hash).
      CHECK sy-subrc = 0.
      " defined in a deployment descriptor: SU24_MISSING repairs it
      CHECK NOT line_exists( ls_content-su24[ object = CONV string( ls_app-object )
                                              name   = CONV string( ls_app-obj_name ) ] ).
      SELECT SINGLE @abap_true FROM usobx_c
        WHERE name = @ls_hash-name AND type = @ls_hash-type
        INTO @DATA(lv_values).
      IF lv_values = abap_false.
        add( i_kind = c_follow i_category = 'SU24_EMPTY' i_object = ls_app-object i_name = ls_app-obj_name
             i_devclass = ls_app-devclass
             i_info = |No SU24 default values (hash { ls_hash-name }): roles get no proposals for this application| ).
      ENDIF.
      CLEAR lv_values.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_app_auth.
    " read only: per application (service group, job catalog) what it needs - S_START for the
    " application and the SU24 proposals ('Y'), each activity on its own - and whether
    " P_USER has it. The kit maintains no roles: missing values become a request for the Basis
    DATA(lv_user) = COND xubname( WHEN p_user IS INITIAL THEN sy-uname ELSE p_user ).
    DATA(lt_apps) = VALUE tt_tadir( ).
    INSERT LINES OF select_tadir( 'G4BA' ) INTO TABLE lt_apps.
    INSERT LINES OF select_tadir( 'SAJC' ) INTO TABLE lt_apps.
    DATA lt_objects TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    DATA(lv_count) = 0.
    LOOP AT lt_apps INTO DATA(ls_app).
      SELECT SINGLE name, type FROM usobhash
        WHERE pgmid = 'R3TR' AND object = @ls_app-object AND obj_name = @ls_app-obj_name
        INTO @DATA(ls_hash).
      CHECK sy-subrc = 0.
      DATA(lv_needed)  = ``.
      DATA(lv_missing) = ``.
      " start authorization: S_START R3TR <type> <name> - for OData V4 service groups always (PFCG
      " derives it, seen 2023), for job catalogs when SU24 lists S_START
      SELECT SINGLE @abap_true FROM usobx_c
        WHERE name = @ls_hash-name AND type = @ls_hash-type AND object = 'S_START'
        INTO @DATA(lv_start_in_su24).
      IF ls_app-object = 'G4BA' OR lv_start_in_su24 = abap_true.
        lv_needed = |S_START AUTHOBJTYP={ ls_app-object } AUTHOBJNAM={ ls_app-obj_name }|.
        IF user_has( i_user = lv_user i_object = 'S_START'
                     i_field1 = 'AUTHOBJTYP' i_value1 = CONV #( ls_app-object )
                     i_field2 = 'AUTHOBJNAM' i_value2 = ls_app-obj_name ) = abap_false.
          lv_missing = lv_needed.
          INSERT `S_START` INTO TABLE lt_objects.
        ENDIF.
      ENDIF.
      CLEAR lv_start_in_su24.

      SELECT t~object, t~field, t~low FROM usobx_c AS x
        INNER JOIN usobt_c AS t ON t~name = x~name AND t~type = x~type AND t~object = x~object
        WHERE x~name = @ls_hash-name AND x~type = @ls_hash-type AND x~okflag = 'Y' AND t~low <> @space
        ORDER BY t~object, t~field, t~low
        INTO TABLE @DATA(lt_values).
      LOOP AT lt_values INTO DATA(ls_value) GROUP BY ls_value-object INTO DATA(lv_auth_object).
        " activities one by one; of the other fields the first value (fields without proposal
        " are not checked, as PFCG leaves them open)
        DATA lt_actvt TYPE STANDARD TABLE OF ust12-von WITH EMPTY KEY.
        DATA lv_field2 TYPE ust12-field.
        DATA lv_value2 TYPE ust12-von.
        CLEAR: lt_actvt, lv_field2, lv_value2.
        DATA(lv_text) = CONV string( lv_auth_object ).
        LOOP AT GROUP lv_auth_object INTO DATA(ls_member).
          IF ls_member-field = 'ACTVT'.
            APPEND ls_member-low TO lt_actvt.
          ELSEIF lv_field2 IS INITIAL.
            lv_field2 = ls_member-field.
            lv_value2 = ls_member-low.
          ENDIF.
          lv_text = |{ lv_text } { ls_member-field }={ ls_member-low }|.
        ENDLOOP.
        IF lt_actvt IS INITIAL.
          APPEND INITIAL LINE TO lt_actvt.
        ENDIF.
        DATA(lv_ok) = abap_true.
        LOOP AT lt_actvt INTO DATA(lv_actvt).
          IF user_has( i_user = lv_user i_object = lv_auth_object
                       i_field1 = COND #( WHEN lv_actvt IS NOT INITIAL THEN 'ACTVT' ) i_value1 = lv_actvt
                       i_field2 = lv_field2 i_value2 = lv_value2 ) = abap_false.
            lv_ok = abap_false.
          ENDIF.
        ENDLOOP.
        lv_needed = |{ lv_needed }{ COND string( WHEN lv_needed IS NOT INITIAL THEN `; ` ) }{ lv_text }|.
        IF lv_ok = abap_false.
          lv_missing = |{ lv_missing }{ COND string( WHEN lv_missing IS NOT INITIAL THEN `; ` ) }{ lv_text }|.
          INSERT CONV string( lv_auth_object ) INTO TABLE lt_objects.
        ENDIF.
      ENDLOOP.

      add( i_kind = c_follow i_category = 'APP_AUTH' i_object = ls_app-object i_name = ls_app-obj_name
           i_devclass = ls_app-devclass
           i_info = COND string(
                      WHEN lv_needed IS INITIAL
                        THEN |User { lv_user }: nothing to check (no SU24 proposals, see SU24_EMPTY)|
                      WHEN lv_missing IS INITIAL
                        THEN |User { lv_user }: all present - needs: { lv_needed }|
                      ELSE |User { lv_user }: MISSING { lv_missing } - needs: { lv_needed }| ) ).
      IF lv_missing IS NOT INITIAL.
        lv_count += 1.
      ENDIF.
    ENDLOOP.

    IF lv_count > 0.
      DATA(lv_objects) = concat_lines_of( table = lt_objects sep = `, ` ).
      add( i_kind = c_follow i_category = 'AUTH_REQUEST' i_object = 'USER' i_name = CONV #( lv_user )
           i_info = |Request to the role administration: user { lv_user } lacks { lv_objects } | &&
                    |for { lv_count } application(s). Simplest: add the | &&
                    |services and job catalogs to the role menu (PFCG proposes the SU24 values). Values: APP_AUTH| ).
    ENDIF.
  ENDMETHOD.


  METHOD user_has.
    " standard check for any user; for oneself the plain AUTHORITY-CHECK, for another user
    " SU_RAUTH_CHECK_FOR_USER (needs S_RFC). Authorized = exception USER_IS_AUTHORIZED
    CALL FUNCTION 'AUTHORITY_CHECK'
      EXPORTING
        user                = i_user
        object              = i_object
        field1              = i_field1
        value1              = i_value1
        field2              = i_field2
        value2              = i_value2
      EXCEPTIONS
        user_dont_exist     = 1
        user_is_authorized  = 2
        user_not_authorized = 3
        user_is_locked      = 4
        OTHERS              = 5.
    r = xsdbool( sy-subrc = 2 ).
  ENDMETHOD.


  METHOD read_descriptors.
    " deployment descriptors of the whole installation, read once per run - an uninstall reads them
    " all before anything is deleted. Per entry of deploymentDescriptors (installation descriptor)
    " of a kind the kit knows (fioriApp: service bindings; applicationJob: job catalogs): every
    " object of that type below the root package, GET BADI (name and filter from the descriptor)
    " with filter = object name, dynamically (the kit has no dependency on the BAdI). Result type by
    " RTTI from the method GET_DESCRIPTOR of the BAdI interface; its fields are read per kind
    FIELD-SYMBOLS <ls_part> TYPE any.
    DATA lo_badi   TYPE REF TO cl_badi_base.
    DATA lr_result TYPE REF TO data.
    DATA lo_descr  TYPE REF TO cl_abap_typedescr.
    DATA lo_intf   TYPE REF TO cl_abap_intfdescr.
    DATA lo_type   TYPE REF TO cl_abap_datadescr.
    DATA lr_tree   TYPE RANGE OF devclass.
    DATA ls_result TYPE ty_c_descriptor.

    CHECK mv_desc_read = abap_false.
    mv_desc_read = abap_true.
    CHECK lcl_descriptor=>gs-deployment_descriptors IS NOT INITIAL.
    lr_tree = VALUE #( FOR lv_pack IN root_tree( ) WHERE ( table_line IS NOT INITIAL )
                       ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    CHECK lr_tree IS NOT INITIAL.

    LOOP AT lcl_descriptor=>gs-deployment_descriptors INTO DATA(ls_deployment).
      DATA(lv_kind) = to_lower( ls_deployment-kind ).
      DATA(lv_object_type) = SWITCH trobjtype( lv_kind WHEN `fioriapp`       THEN 'SRVB'
                                                       WHEN `applicationjob` THEN 'SAJC' ).
      IF lv_object_type IS INITIAL OR ls_deployment-badi IS INITIAL OR ls_deployment-filter IS INITIAL.
        APPEND VALUE #( object = 'ENHS' obj_name = CONV #( ls_deployment-badi )
                        text   = |Deployment descriptor kind '{ ls_deployment-kind }' (BAdI { ls_deployment-badi }, | &&
                                 |filter { ls_deployment-filter }) not supported by this kit version - not checked| )
               TO mt_kind_unknown.
        CONTINUE.
      ENDIF.
      DATA(lv_badi) = CONV badi_name( ls_deployment-badi ).
      SELECT object, obj_name, devclass FROM tadir
        WHERE pgmid = 'R3TR' AND object = @lv_object_type AND devclass IN @lr_tree AND delflag = @space
        ORDER BY obj_name
        INTO TABLE @DATA(lt_objects).
      CHECK lt_objects IS NOT INITIAL.

      " the BAdI and its interface (enhancement framework table): without them no GET BADI - no dump
      CLEAR: lo_descr, lo_type.
      SELECT SINGLE interface_name FROM badi_main WHERE badi_name = @lv_badi INTO @DATA(lv_intf).
      IF sy-subrc <> 0 OR lv_intf IS INITIAL.
        APPEND VALUE #( object = 'ENHS' obj_name = CONV #( lv_badi )
                        text   = |BAdI { lv_badi } (deployment descriptor { ls_deployment-kind }) does not | &&
                                 |exist: content of { lines( lt_objects ) } object(s) not checked| ) TO mt_badi_missing.
        CONTINUE.
      ENDIF.
      cl_abap_typedescr=>describe_by_name( EXPORTING  p_name      = lv_intf
                                           RECEIVING  p_descr_ref = lo_descr
                                           EXCEPTIONS OTHERS      = 1 ).
      IF sy-subrc = 0 AND lo_descr IS INSTANCE OF cl_abap_intfdescr.
        lo_intf ?= lo_descr.
        lo_intf->get_method_parameter_type(
          EXPORTING  p_method_name    = 'GET_DESCRIPTOR'
                     p_parameter_name = 'RESULT'
          RECEIVING  p_descr_ref      = lo_type
          EXCEPTIONS OTHERS           = 1 ).
      ENDIF.
      IF lo_type IS NOT BOUND.
        APPEND VALUE #( object = 'ENHS' obj_name = CONV #( lv_badi )
                        text   = |BAdI { lv_badi }: interface { lv_intf } has no method GET_DESCRIPTOR with | &&
                                 |RETURNING RESULT| ) TO mt_badi_missing.
        CONTINUE.
      ENDIF.

      LOOP AT lt_objects INTO DATA(ls_object).
        DATA(lv_filter) = CONV string( ls_object-obj_name ).
        DATA(lt_filter) = VALUE badi_filter_bindings( ( name = CONV #( ls_deployment-filter ) value = REF #( lv_filter ) ) ).
        CREATE DATA lr_result TYPE HANDLE lo_type.
        ASSIGN lr_result->* TO FIELD-SYMBOL(<ls_result>).
        DATA(lt_parameters) = VALUE abap_parmbind_tab( ( name  = 'RESULT'
                                                         kind  = cl_abap_objectdescr=>receiving
                                                         value = lr_result ) ).
        TRY.
            CLEAR lo_badi.
            GET BADI lo_badi TYPE (lv_badi) FILTER-TABLE lt_filter.
            CALL BADI lo_badi->('GET_DESCRIPTOR') PARAMETER-TABLE lt_parameters.
            " fields per kind, explicitly: fioriApp LAUNCHPAD_APP and SU24, applicationJob SU24
            CLEAR ls_result.
            IF lv_kind = `fioriapp`.
              ASSIGN COMPONENT 'LAUNCHPAD_APP' OF STRUCTURE <ls_result> TO <ls_part>.
              IF sy-subrc = 0.
                MOVE-CORRESPONDING <ls_part> TO ls_result-launchpad_app EXPANDING NESTED TABLES.
              ENDIF.
            ENDIF.
            ASSIGN COMPONENT 'SU24' OF STRUCTURE <ls_result> TO <ls_part>.
            IF sy-subrc = 0.
              MOVE-CORRESPONDING <ls_part> TO ls_result-su24 EXPANDING NESTED TABLES.
            ENDIF.
            APPEND VALUE #( object     = ls_object-object
                            obj_name   = ls_object-obj_name
                            devclass   = ls_object-devclass
                            descriptor = ls_result ) TO mt_descriptors.
          CATCH cx_badi_not_implemented.
            " no deployment descriptor for this object: normal (e.g. a binding without app)
            CONTINUE.
          CATCH cx_badi_multiply_implemented.
            APPEND VALUE #( object = ls_object-object obj_name = ls_object-obj_name
                            text   = |{ ls_object-object } { ls_object-obj_name }: several implementations of BAdI | &&
                                     |{ lv_badi } with this filter - exactly one is allowed, none is used| )
                   TO mt_content_errors.
          CATCH cx_root INTO DATA(lx_call).
            APPEND VALUE #( object = ls_object-object obj_name = ls_object-obj_name
                            text   = |{ ls_object-object } { ls_object-obj_name }: deployment descriptor not callable | &&
                                     |({ exception_text( lx_call ) })| ) TO mt_content_errors.
        ENDTRY.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD add_content_findings.
    " errors of the deployment descriptors: once per run
    LOOP AT mt_badi_missing INTO DATA(ls_missing).
      CHECK NOT line_exists( mt_issues[ category = 'BADI_MISSING' obj_name = ls_missing-obj_name ] ).
      add( i_kind = i_kind i_category = 'BADI_MISSING' i_object = ls_missing-object i_name = ls_missing-obj_name
           i_info = ls_missing-text ).
    ENDLOOP.
    LOOP AT mt_kind_unknown INTO DATA(ls_unknown).
      CHECK NOT line_exists( mt_issues[ category = 'DEPLOY_KIND' obj_name = ls_unknown-obj_name ] ).
      add( i_kind = i_kind i_category = 'DEPLOY_KIND' i_object = ls_unknown-object i_name = ls_unknown-obj_name
           i_info = ls_unknown-text ).
    ENDLOOP.
    LOOP AT mt_content_errors INTO DATA(ls_error).
      add( i_kind = i_kind i_category = 'CONTENT_ERROR' i_object = ls_error-object i_name = ls_error-obj_name
           i_info = ls_error-text ).
    ENDLOOP.
  ENDMETHOD.


  METHOD content.
    " content of the whole installation, read once per run
    IF mv_content_read = abap_true.
      rs = ms_content.
      RETURN.
    ENDIF.
    mv_content_read = abap_true.
    content_of( EXPORTING i_root    = p_all
                IMPORTING es_content = ms_content
                          e_sources  = mv_content_sources
                          e_error    = mv_content_error ).
    rs = ms_content.
  ENDMETHOD.


  METHOD content_of.
    " content in the package tree I_ROOT (whole installation or one repository): apps and SU24
    " values of the deployment descriptors there; technical catalogs of the installation descriptor that these
    " apps use - for a part of the installation only catalogs no app outside the part uses (an
    " uninstall of the demos must not delete the catalog of the core)
    CLEAR: es_content, e_sources, e_error.
    DATA lr_tree TYPE RANGE OF devclass.
    read_descriptors( ).
    lr_tree = VALUE #( FOR lv_pack IN subtree( i_root ) WHERE ( table_line IS NOT INITIAL )
                       ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    CHECK lr_tree IS NOT INITIAL.
    LOOP AT mt_descriptors INTO DATA(ls_object) WHERE devclass IN lr_tree.
      IF ls_object-descriptor-launchpad_app-semantic_object IS NOT INITIAL OR ls_object-descriptor-launchpad_app-catalog IS NOT INITIAL.
        APPEND ls_object-descriptor-launchpad_app TO es_content-apps.
      ENDIF.
      IF ls_object-descriptor-su24-object IS NOT INITIAL.
        APPEND ls_object-descriptor-su24 TO es_content-su24.
      ENDIF.
      e_sources = |{ e_sources }{ COND string( WHEN e_sources IS NOT INITIAL THEN `, ` ) }| &&
                  |{ ls_object-object } { ls_object-obj_name }|.
    ENDLOOP.
    LOOP AT es_content-apps INTO DATA(ls_app) WHERE catalog IS NOT INITIAL.
      CHECK NOT line_exists( es_content-catalogs[ id = ls_app-catalog ] ).
      READ TABLE lcl_descriptor=>gs-launchpad-catalogs INTO DATA(ls_catalog) WITH KEY id = ls_app-catalog.
      IF sy-subrc <> 0.
        e_error = |{ e_error }Catalog { ls_app-catalog } of app { ls_app-ui5_app_id } is not in the installation | &&
                  |descriptor (launchpad.catalogs) - not created. |.
        CONTINUE.
      ENDIF.
      DATA(lv_shared) = abap_false.
      LOOP AT mt_descriptors INTO DATA(ls_other) WHERE devclass NOT IN lr_tree.
        IF ls_other-descriptor-launchpad_app-catalog = ls_app-catalog.
          lv_shared = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      CHECK lv_shared = abap_false.
      APPEND CORRESPONDING #( ls_catalog ) TO es_content-catalogs.
    ENDLOOP.
  ENDMETHOD.



  METHOD role_by_kit.
    " only a role the kit created itself is deleted on uninstall (comment line 1)
    SELECT SINGLE @abap_true FROM agr_texts
      WHERE agr_name = @p_role AND line = '00001'
        AND text = 'Created by ZPRC_INSTALL_AND_REPAIR_KIT (Basis steps)'
      INTO @r.
  ENDMETHOD.


  METHOD lp_leftovers.
    " launchpad content (and with P_BASIS the kit's role) of a repository that still exists
    content_of( EXPORTING i_root = i_package IMPORTING es_content = DATA(ls_content) ).
    DATA(lv_apps) = 0.
    LOOP AT ls_content-apps INTO DATA(ls_app).
      SELECT SINGLE @abap_true FROM sui_tm_mm_app
        WHERE cat_id = @ls_app-catalog AND sem_obj = @ls_app-semantic_object AND sem_act = @ls_app-action
        INTO @DATA(lv_app).
      IF sy-subrc = 0.
        lv_apps += 1.
      ENDIF.
      CLEAR lv_app.
    ENDLOOP.
    IF lv_apps > 0.
      r = |{ lv_apps } launchpad app(s)|.
    ENDIF.
    LOOP AT ls_content-catalogs INTO DATA(ls_catalog).
      SELECT SINGLE @abap_true FROM sui_tm_mm_cat WHERE id = @ls_catalog-id INTO @DATA(lv_catalog).
      IF sy-subrc = 0.
        r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `, ` ) }catalog { ls_catalog-id }|.
      ENDIF.
      CLEAR lv_catalog.
    ENDLOOP.
    IF p_basis = abap_true AND ls_content-catalogs IS NOT INITIAL AND role_by_kit( ) = abap_true.
      r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `, ` ) }role { p_role } (incl. assignments)|.
    ENDIF.
  ENDMETHOD.


  METHOD delete_lp.
    " before the purge of the repository (its deployment descriptor goes with it): apps, the kit's role,
    " catalogs - SAP's launchpad and PFCG APIs, recorded in P_TRKORR / P_RLTRK
    DATA(lv_package) = CONV devclass( i_name ).
    DATA(lv_before) = lp_leftovers( lv_package ).
    IF i_test = abap_true.
      r = |Delete { lv_before } (launchpad API, PFCG), record in { p_trkorr }|.
      RETURN.
    ENDIF.
    content_of( EXPORTING i_root = lv_package IMPORTING es_content = DATA(ls_content) ).
    DATA(lv_errors) = ``.

    LOOP AT ls_content-apps INTO DATA(ls_app).
      SELECT SINGLE app_id FROM sui_tm_mm_app
        WHERE cat_id = @ls_app-catalog AND sem_obj = @ls_app-semantic_object AND sem_act = @ls_app-action
        INTO @DATA(lv_app_id).
      CHECK sy-subrc = 0.
      TRY.
          DATA(lo_app) = cl_sui_tm_api_factory=>get_modifier_instance( ).
          lo_app->clear_buffer( ).
          lo_app->delete_app( VALUE #( app_id = lv_app_id ) ).
          lo_app->write_to_database( iv_package                  = cl_sui_tm_api_factory=>get_package( iv_app_id = lv_app_id )
                                     iv_transport                = p_trkorr
                                     iv_transport_selection_mode = 'NO_TRANSPORT_SELECTION'
                                     iv_do_data_base_commit      = abap_true ).
        CATCH cx_root INTO DATA(lx_app).
          lv_errors = |{ lv_errors } / app { lv_app_id }: { exception_text( lx_app ) }|.
      ENDTRY.
      CLEAR lv_app_id.
    ENDLOOP.

    IF p_basis = abap_true AND ls_content-catalogs IS NOT INITIAL AND role_by_kit( ) = abap_true.
      DATA lv_role_error TYPE c LENGTH 1.
      CALL FUNCTION 'PRGN_ACTIVITY_GROUP_DELETE'
        EXPORTING
          activity_group = p_role
          show_dialog    = abap_false
          request        = p_rltrk
        IMPORTING
          error_flag     = lv_role_error
        EXCEPTIONS
          OTHERS         = 1.
      IF sy-subrc <> 0 OR lv_role_error IS NOT INITIAL.
        lv_errors = |{ lv_errors } / role { p_role }: rc { sy-subrc } flag { lv_role_error }|.
      ENDIF.
      COMMIT WORK.
    ENDIF.

    LOOP AT ls_content-catalogs INTO DATA(ls_catalog).
      SELECT SINGLE id FROM sui_tm_mm_cat WHERE id = @ls_catalog-id INTO @DATA(lv_catalog).
      CHECK sy-subrc = 0.
      TRY.
          DATA(lo_catalog) = cl_sui_tm_api_factory=>get_cat_modifier_instance( ).
          lo_catalog->clear_buffer( ).
          lo_catalog->delete_catalog( VALUE #( id = lv_catalog ) ).
          lo_catalog->write_to_database( iv_package                  = cl_sui_tm_api_factory=>get_package( iv_cat_id = lv_catalog )
                                         iv_transport                = p_trkorr
                                         iv_transport_selection_mode = 'NO_TRANSPORT_SELECTION'
                                         iv_do_data_base_commit      = abap_true ).
        CATCH cx_root INTO DATA(lx_catalog).
          lv_errors = |{ lv_errors } / catalog { lv_catalog }: { exception_text( lx_catalog ) }|.
      ENDTRY.
      CLEAR lv_catalog.
    ENDLOOP.

    DATA(lv_after) = lp_leftovers( lv_package ).
    r = COND #( WHEN lv_after IS INITIAL THEN |Deleted: { lv_before }|
                ELSE |ERROR: left { lv_after }{ lv_errors }| ).
  ENDMETHOD.


  METHOD find_content.
    " what the deployment descriptors define but the system lacks; created with SAP's APIs (SAFE)
    DATA(ls_content) = content( ).
    add_content_findings( c_install ).
    IF mv_content_error IS NOT INITIAL.
      add( i_kind = c_install i_category = 'CONTENT_ERROR' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = mv_content_error ).
    ENDIF.
    IF mv_content_sources IS NOT INITIAL.
      add( i_kind = c_install i_category = 'CONTENT' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |{ lines( ls_content-catalogs ) } catalog(s), { lines( ls_content-apps ) } app(s), | &&
                    |{ lines( ls_content-su24 ) } SU24 definition(s) from the deployment descriptors (BAdI | &&
                    |deploymentDescriptors) of { mv_content_sources }| ).
    ENDIF.
    LOOP AT ls_content-catalogs INTO DATA(ls_catalog).
      SELECT SINGLE id FROM sui_tm_mm_cat WHERE id = @ls_catalog-id INTO @DATA(lv_catalog).
      IF sy-subrc <> 0.
        add( i_kind = c_install i_category = 'LP_CATALOG' i_object = 'UIAC' i_name = CONV #( ls_catalog-id )
             i_devclass = p_mannac
             i_info = |Technical launchpad catalog missing (defined in { mv_content_sources })|
             i_action = 'Create (launchpad API)' ).
      ELSE.
        DATA(lv_broken) = catalog_references( i_catalog = ls_catalog-id i_broken = abap_true ).
        IF lv_broken IS NOT INITIAL.
          add( i_kind = c_follow i_category = 'LP_BROKEN_REF' i_object = 'UIAC' i_name = CONV #( ls_catalog-id )
               i_info = |Business catalog(s) point to apps of { ls_catalog-id } that no longer exist: { lv_broken } | &&
                        |- add the apps there again (Launchpad Content Manager), then regenerate the roles| ).
        ENDIF.
      ENDIF.
      CLEAR lv_catalog.
    ENDLOOP.
    LOOP AT ls_content-apps INTO DATA(ls_app).
      DATA(lv_name) = CONV sobj_name( |{ ls_app-semantic_object }-{ ls_app-action }| ).
      SELECT SINGLE app_id FROM sui_tm_mm_app
        WHERE cat_id = @ls_app-catalog AND sem_obj = @ls_app-semantic_object AND sem_act = @ls_app-action
        INTO @DATA(lv_app_id).
      CHECK sy-subrc <> 0.
      IF tadir_exists( i_object = 'WAPA' i_name = CONV #( ls_app-bsp ) ) = abap_false.
        CONTINUE.   " app of a repository that is not installed (yet)
      ENDIF.
      add( i_kind = c_install i_category = 'LP_APP' i_object = 'UIAD' i_name = lv_name i_devclass = p_mannac
           i_info = |Launchpad app missing: { ls_app-ui5_app_id } (BSP { ls_app-bsp }) in catalog { ls_app-catalog }|
           i_action = 'Create (launchpad API)' ).
      CLEAR lv_app_id.
    ENDLOOP.
    LOOP AT ls_content-su24 INTO DATA(ls_su24).
      CHECK tadir_exists( i_object = CONV #( ls_su24-object ) i_name = CONV #( ls_su24-name ) ) = abap_true.
      SELECT SINGLE name, type FROM usobhash
        WHERE pgmid = 'R3TR' AND object = @ls_su24-object AND obj_name = @ls_su24-name
        INTO @DATA(ls_hash).
      IF sy-subrc <> 0.
        add( i_kind = c_follow i_category = 'SU24_WAITING' i_object = CONV #( ls_su24-object )
             i_name = CONV #( ls_su24-name )
             i_info = `Not registered for SU24 yet (no USOBHASH): activate the service binding, then run again` ).
        CONTINUE.
      ENDIF.
      SELECT SINGLE @abap_true FROM usobx_c WHERE name = @ls_hash-name AND type = @ls_hash-type
        INTO @DATA(lv_exists).
      IF lv_exists = abap_false.
        add( i_kind = c_install i_category = 'SU24_MISSING' i_object = CONV #( ls_su24-object )
             i_name = CONV #( ls_su24-name )
             i_info = |No SU24 default values (hash { ls_hash-name }); { lines( ls_su24-authorizations ) } | &&
                      |authorization object(s) defined in the deployment descriptor|
             i_action = 'Create SU24 values (SU24 API)' ).
      ENDIF.
      CLEAR lv_exists.
    ENDLOOP.
  ENDMETHOD.


  METHOD refresh_caches.
    " SAP's own reports, no objects changed, nothing to transport: the gateway model and service
    " alias cache (/IWFND/CACHE_CLEANUP) and the UI5 app index of the apps' BSP applications
    TRY.
        SUBMIT /iwfnd/r_med_cache_cleanup WITH allmodel = abap_true WITH allproxy = abap_true
          EXPORTING LIST TO MEMORY AND RETURN.
        CALL FUNCTION 'LIST_FREE_MEMORY'.
        r = `Gateway cache cleared (/IWFND/R_MED_CACHE_CLEANUP)`.
      CATCH cx_root INTO DATA(lx_gw).
        r = |ERROR gateway cache: { exception_text( lx_gw ) }|.
    ENDTRY.
    DATA(lv_apps) = 0.
    LOOP AT content( )-apps INTO DATA(ls_app) WHERE bsp IS NOT INITIAL.
      DATA(lv_bsp) = to_upper( ls_app-bsp ).
      SELECT SINGLE @abap_true FROM o2appl WHERE applname = @lv_bsp INTO @DATA(lv_bsp_exists).
      CHECK sy-subrc = 0.
      TRY.
          SUBMIT /ui5/app_index_calculate WITH p_repo = lv_bsp EXPORTING LIST TO MEMORY AND RETURN.
          CALL FUNCTION 'LIST_FREE_MEMORY'.
          lv_apps += 1.
        CATCH cx_root INTO DATA(lx_idx).
          r = |{ r } / ERROR app index { lv_bsp }: { exception_text( lx_idx ) }|.
      ENDTRY.
      CLEAR lv_bsp_exists.
    ENDLOOP.
    r = |{ r } / UI5 app index of { lv_apps } app(s) recalculated (/UI5/APP_INDEX_CALCULATE)|.
  ENDMETHOD.


  METHOD catalog_references.
    " other catalog pages (business catalogs of the role administration) that reference tiles or
    " target mappings of the technical catalog I_CATALOG, as "name (count), ..."; with I_BROKEN only
    " references whose target is gone (a new installation creates the apps with new IDs). Read-only,
    " SAP's page builder tables (configuration and customizing layer)
    TYPES: BEGIN OF ty_ref,
             parentid        TYPE /ui2/pb_c_chip-parentid,
             referencechipid TYPE /ui2/pb_c_chip-referencechipid,
           END OF ty_ref.
    DATA lt_refs TYPE STANDARD TABLE OF ty_ref WITH EMPTY KEY.
    DATA(lv_page)   = |X-SAP-UI2-CATALOGPAGE:{ i_catalog }|.
    DATA(lv_prefix) = replace( val = |X-SAP-UI2-PAGE:{ lv_page }:| sub = `_` with = `#_` occ = 0 ) && `%`.
    SELECT parentid, referencechipid FROM /ui2/pb_c_chip
      WHERE referencechipid LIKE @lv_prefix ESCAPE '#' AND parentid <> @lv_page
      INTO CORRESPONDING FIELDS OF TABLE @lt_refs.
    SELECT parentid, referencechipid FROM /ui2/pb_c_chipm
      WHERE referencechipid LIKE @lv_prefix ESCAPE '#' AND parentid <> @lv_page
      APPENDING CORRESPONDING FIELDS OF TABLE @lt_refs.
    SORT lt_refs BY parentid referencechipid.
    DELETE ADJACENT DUPLICATES FROM lt_refs COMPARING parentid referencechipid.

    DATA lv_last  TYPE string.
    DATA lv_count TYPE i.
    LOOP AT lt_refs INTO DATA(ls_ref).
      IF i_broken = abap_true.
        SELECT SINGLE @abap_true FROM /ui2/pb_c_chip
          WHERE id = @ls_ref-referencechipid AND parentid = @lv_page
          INTO @DATA(lv_found).
        IF sy-subrc = 0.
          CLEAR lv_found.
          CONTINUE.
        ENDIF.
      ENDIF.
      DATA(lv_name) = replace( val = CONV string( ls_ref-parentid ) sub = `X-SAP-UI2-CATALOGPAGE:` with = `` ).
      IF lv_name <> lv_last AND lv_last IS NOT INITIAL.
        r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `, ` ) }{ lv_last } ({ lv_count })|.
        CLEAR lv_count.
      ENDIF.
      lv_last  = lv_name.
      lv_count = lv_count + 1.
    ENDLOOP.
    IF lv_last IS NOT INITIAL.
      r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `, ` ) }{ lv_last } ({ lv_count })|.
    ENDIF.
  ENDMETHOD.


  METHOD create_catalog.
    DATA(ls_content) = content( ).
    READ TABLE ls_content-catalogs INTO DATA(ls_catalog) WITH KEY id = CONV string( i_name ).
    IF sy-subrc <> 0.
      r = `ERROR: not in a deployment descriptor`.
      RETURN.
    ENDIF.
    IF p_mannac IS INITIAL.
      r = `ERROR: P_MANNAC (package for manual content, Standard ABAP) is empty`.
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |Create UIAC { i_name } in { p_mannac } (launchpad API), record in { p_trkorr }|.
      RETURN.
    ENDIF.
    SELECT SINGLE id FROM sui_tm_mm_cat WHERE id = @ls_catalog-id INTO @DATA(lv_exists).
    IF sy-subrc = 0.
      r = `Exists (created together with an app)`.
      RETURN.
    ENDIF.
    TRY.
        " via the factory: only it sets the buffer mode in which the writer takes the package
        DATA(lo_writer) = cl_sui_tm_api_factory=>get_cat_writer_instance( ).
        lo_writer->clear_buffer( ).
        lo_writer->add_new_catalog( VALUE #( id          = ls_catalog-id
                                             type        = 'CAT'
                                             title_table = VALUE #( FOR ls_title IN ls_catalog-titles
                                                                    ( langu = ls_title-langu
                                                                      title = ls_title-title ) ) ) ).
        lo_writer->write_to_database( iv_package                  = p_mannac
                                      iv_transport                = p_trkorr
                                      iv_transport_selection_mode = 'NO_TRANSPORT_SELECTION'
                                      iv_do_data_base_commit      = abap_true ).
        r = |Created in { p_mannac }, recorded in { p_trkorr }|.
      CATCH cx_root INTO DATA(lx_error).
        r = |ERROR: { exception_text( lx_error ) }|.
    ENDTRY.
  ENDMETHOD.


  METHOD create_lp_app.
    DATA(ls_content) = content( ).
    DATA ls_app TYPE ty_c_app.
    LOOP AT ls_content-apps INTO DATA(ls_candidate).
      IF |{ ls_candidate-semantic_object }-{ ls_candidate-action }| = i_name.
        ls_app = ls_candidate.
        EXIT.
      ENDIF.
    ENDLOOP.
    IF ls_app IS INITIAL.
      r = `ERROR: not in a deployment descriptor`.
      RETURN.
    ENDIF.
    IF p_mannac IS INITIAL.
      r = `ERROR: P_MANNAC (package for manual content, Standard ABAP) is empty`.
      RETURN.
    ENDIF.
    " the catalog first (LP_APP sorts before LP_CATALOG)
    SELECT SINGLE id FROM sui_tm_mm_cat WHERE id = @ls_app-catalog INTO @DATA(lv_catalog).
    IF sy-subrc <> 0 AND i_test = abap_false.
      DATA(lv_catalog_result) = create_catalog( i_name = CONV #( ls_app-catalog ) i_test = abap_false ).
      IF lv_catalog_result CS 'ERROR'.
        r = |ERROR: catalog { ls_app-catalog }: { lv_catalog_result }|.
        RETURN.
      ENDIF.
    ENDIF.
    DATA(lv_icf) = |/sap/bc/ui5_ui5/sap/{ to_lower( ls_app-bsp ) }|.
    IF i_test = abap_true.
      r = |Create UIAD { ls_app-ui5_app_id } ({ lv_icf }) in { p_mannac } (launchpad API), record in { p_trkorr }|.
      RETURN.
    ENDIF.
    TRY.
        DATA(lo_writer) = cl_sui_tm_api_factory=>get_writer_instance( ).
        lo_writer->clear_buffer( ).
        " stable IDs (same catalog, semantic object and action = same IDs): after an uninstall and a
        " new installation, business catalogs that reference the app (tile, target mapping) work again
        DATA(lv_key)     = |{ ls_app-catalog }\|{ ls_app-semantic_object }\|{ ls_app-action }|.
        DATA(lv_new_id)  = CONV /ui2/ad_mm_app_id( stable_id( lv_key ) ).
        DATA(lv_tile_id) = CONV /ui2/ad_mm_tile_id( stable_id( |{ lv_key }\|TILE| ) ).
        lo_writer->add_new_app_ui5(
          iv_app_id   = lv_new_id
          is_app_data = VALUE #( cat_id              = ls_app-catalog
                                 sem_obj             = ls_app-semantic_object
                                 sem_act             = ls_app-action
                                 ui5_app_id          = ls_app-ui5_app_id
                                 icf_path            = lv_icf
                                 form_factor_desktop = abap_true
                                 form_factor_tablet  = abap_true
                                 add_params_allowed  = 'A' )
          it_tile     = VALUE #( ( tile_id      = lv_tile_id
                                   default_tile = abap_true
                                   tile_type    = 'S'
                                   text_table   = VALUE #( FOR ls_text IN ls_app-texts
                                                           ( langu         = ls_text-langu
                                                             tile_title    = ls_text-title
                                                             tile_subtitle = ls_text-subtitle ) ) ) ) ).
        lo_writer->write_to_database( iv_package                  = p_mannac
                                      iv_transport                = p_trkorr
                                      iv_transport_selection_mode = 'NO_TRANSPORT_SELECTION'
                                      iv_do_data_base_commit      = abap_true ).
        SELECT SINGLE app_id FROM sui_tm_mm_app
          WHERE cat_id = @ls_app-catalog AND sem_obj = @ls_app-semantic_object AND sem_act = @ls_app-action
          INTO @DATA(lv_app_id).
        r = COND #( WHEN sy-subrc = 0 THEN |Created UIAD { lv_app_id } in { p_mannac }, recorded in { p_trkorr }|
                    ELSE `ERROR: written, but not found afterwards` ).
      CATCH cx_root INTO DATA(lx_error).
        r = |ERROR: { exception_text( lx_error ) }|.
    ENDTRY.
  ENDMETHOD.


  METHOD stable_id.
    " 32 hex characters like the IDs SAP generates, but always the same for the same key
    TRY.
        cl_abap_message_digest=>calculate_hash_for_char( EXPORTING if_algorithm  = 'MD5'
                                                                   if_data       = i_key
                                                         IMPORTING ef_hashstring = DATA(lv_hash) ).
        r = to_upper( lv_hash ).
      CATCH cx_abap_message_digest.
        CLEAR r.   " empty: the launchpad API generates random IDs as before
    ENDTRY.
  ENDMETHOD.


  METHOD exception_text.
    " text of the exception plus its detail messages (the launchpad API puts the CTS messages
    " into MT_ADDITIONAL_MESSAGES)
    r = ix->get_text( ).
    FIELD-SYMBOLS <lt_messages> TYPE ANY TABLE.
    ASSIGN ix->('MT_ADDITIONAL_MESSAGES') TO <lt_messages>.
    IF sy-subrc = 0.
      LOOP AT <lt_messages> ASSIGNING FIELD-SYMBOL(<ls_message>).
        ASSIGN COMPONENT 'PLAINTEXT' OF STRUCTURE <ls_message> TO FIELD-SYMBOL(<lv_text>).
        IF sy-subrc = 0 AND <lv_text> IS NOT INITIAL.
          r = |{ r } / { <lv_text> }|.
        ENDIF.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD return_errors.
    LOOP AT it_return INTO DATA(ls_return) WHERE type CA 'EAX'.
      r = |{ r } / { ls_return-message }|.
    ENDLOOP.
  ENDMETHOD.


  METHOD role_missing_catalogs.
    " technical catalogs of the content that exist but are not yet in the menu of P_ROLE
    DATA(ls_content) = content( ).
    LOOP AT ls_content-catalogs INTO DATA(ls_catalog).
      SELECT SINGLE id FROM sui_tm_mm_cat WHERE id = @ls_catalog-id INTO @DATA(lv_id).
      CHECK sy-subrc = 0.
      DATA(lv_pattern) = |X-SAP-UI2-CATALOGPAGE:{ ls_catalog-id }%|.
      SELECT SINGLE @abap_true FROM agr_buffi WHERE agr_name = @p_role AND url LIKE @lv_pattern
        INTO @DATA(lv_in_menu).
      IF sy-subrc <> 0.
        APPEND ls_catalog-id TO rt.
      ENDIF.
      CLEAR: lv_id, lv_in_menu.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_basis.
    " only with P_BASIS (in dialog: Yes at the start). The technical catalogs go directly into the
    " role; the business catalog P_BCAT is a separate step (find_bcat)
    DATA(ls_content) = content( ).
    CHECK p_role IS NOT INITIAL AND ls_content-catalogs IS NOT INITIAL.
    DATA(lt_missing) = role_missing_catalogs( ).
    SELECT SINGLE agr_name FROM agr_define WHERE agr_name = @p_role INTO @DATA(lv_role).
    DATA(lv_exists) = xsdbool( sy-subrc = 0 ).
    " a role of the same name that the kit did not create belongs to the role administration:
    " never changed, extended or assigned by the kit (neither here nor on uninstall)
    IF lv_exists = abap_true AND role_by_kit( ) = abap_false.
      add( i_kind = c_follow i_category = 'BASIS_FOREIGN' i_object = 'ACGR' i_name = CONV #( p_role )
           i_info = |Role { p_role } exists, maintained outside the kit - not changed. Catalog(s) for the | &&
                    |role administration: { concat_lines_of( table = VALUE string_table(
                                            FOR ls_cat IN ls_content-catalogs ( ls_cat-id ) ) sep = `, ` ) }| ).
      RETURN.
    ENDIF.
    " the role takes its apps and authorizations from the launchpad content: wait until every
    " catalog exists (LP_CATALOG / LP_APP of this or an earlier round)
    LOOP AT ls_content-catalogs INTO DATA(ls_wait).
      SELECT SINGLE id FROM sui_tm_mm_cat WHERE id = @ls_wait-id INTO @DATA(lv_cat_id).
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.
      CLEAR lv_cat_id.
    ENDLOOP.
    " SU24 proposals written after the role was generated (SU24_MISSING runs in the same or a
    " later round): authorization objects in SU24 of the content apps, but not in the role
    DATA lt_lacks TYPE string_table.
    IF lv_exists = abap_true.
      LOOP AT ls_content-su24 INTO DATA(ls_su24).
        LOOP AT ls_su24-authorizations INTO DATA(ls_auth) WHERE okflag = `Y`.
          CHECK NOT line_exists( lt_lacks[ table_line = ls_auth-object ] ).
          SELECT SINGLE @abap_true FROM usobhash AS h
            INNER JOIN usobx_c AS x ON x~name = h~name AND x~type = 'HT'
            WHERE h~pgmid = 'R3TR' AND h~object = @ls_su24-object AND h~obj_name = @ls_su24-name
              AND x~object = @ls_auth-object
            INTO @DATA(lv_in_su24).
          CHECK sy-subrc = 0.
          SELECT SINGLE @abap_true FROM agr_1251
            WHERE agr_name = @p_role AND object = @ls_auth-object AND deleted = @space
            INTO @DATA(lv_in_role).
          IF sy-subrc <> 0.
            APPEND ls_auth-object TO lt_lacks.
          ENDIF.
          CLEAR: lv_in_su24, lv_in_role.
        ENDLOOP.
      ENDLOOP.
    ENDIF.
    SELECT SINGLE profile FROM agr_1016 WHERE agr_name = @p_role INTO @DATA(lv_profile).
    DATA(lv_has_profile) = xsdbool( sy-subrc = 0 ).
    IF lv_exists = abap_false OR lt_missing IS NOT INITIAL OR lv_has_profile = abap_false OR lt_lacks IS NOT INITIAL.
      add( i_kind = c_follow i_category = 'BASIS_ROLE' i_object = 'ACGR' i_name = CONV #( p_role )
           i_info = COND string(
                      WHEN lv_exists = abap_false THEN |Role { p_role } missing|
                      WHEN lt_missing IS NOT INITIAL
                        THEN |Role { p_role } lacks catalog(s) { concat_lines_of( table = lt_missing sep = `, ` ) }|
                      WHEN lt_lacks IS NOT INITIAL
                        THEN |Role { p_role } lacks SU24 authorization(s) { concat_lines_of( table = lt_lacks sep = `, ` ) }|
                      ELSE |Role { p_role } has no generated profile| )
           i_action = 'Create/extend role (PFCG API)' ).
    ENDIF.
    DATA(lv_user) = COND xubname( WHEN p_user IS INITIAL THEN sy-uname ELSE p_user ).
    SELECT SINGLE @abap_true FROM agr_users
      WHERE agr_name = @p_role AND uname = @lv_user AND from_dat <= @sy-datum AND to_dat >= @sy-datum
      INTO @DATA(lv_assigned).
    " assigned is not enough: the profile has to be in the user master (user comparison)
    SELECT SINGLE @abap_true FROM ust04 WHERE bname = @lv_user AND profile = @lv_profile
      INTO @DATA(lv_compared).
    IF lv_assigned = abap_false OR lv_compared = abap_false.
      add( i_kind = c_follow i_category = 'BASIS_USER' i_object = 'USER' i_name = CONV #( lv_user )
           i_info = COND string( WHEN lv_assigned = abap_false THEN |User { lv_user } does not have role { p_role }|
                                 ELSE |User { lv_user } has role { p_role }, but not its profile (user comparison)| )
           i_action = 'Assign role (PFCG API)' ).
    ENDIF.
    CLEAR: lv_assigned, lv_compared.
  ENDMETHOD.


  METHOD find_bcat.
    " only with P_BASIS and P_BCAT: business catalog that references the apps of the technical
    " catalog(s). A cross-client business catalog (configuration) belongs to the role administration:
    " the page builder API records it only with a dialog - never changed by the kit
    CHECK p_bcat IS NOT INITIAL AND content( )-catalogs IS NOT INITIAL.
    DATA(lv_page) = |X-SAP-UI2-CATALOGPAGE:{ p_bcat }|.
    SELECT SINGLE @abap_true FROM /ui2/pb_c_page WHERE id = @lv_page INTO @DATA(lv_conf).
    IF sy-subrc = 0.
      add( i_kind = c_follow i_category = 'BASIS_BCAT_FGN' i_object = 'UIAC' i_name = CONV #( p_bcat )
           i_info = |Business catalog { p_bcat } is cross-client (configuration) - not changed by the kit. | &&
                    |Add the apps of the technical catalog(s) in /UI2/FLPCM_CONF| ).
      RETURN.
    ENDIF.
    DATA(lv_todo) = fill_bcat( abap_true ).
    IF lv_todo IS NOT INITIAL.
      add( i_kind = c_follow i_category = 'BASIS_BCAT' i_object = 'UIAC' i_name = CONV #( p_bcat )
           i_info = lv_todo
           i_action = 'Fill business catalog (local)' ).
    ENDIF.
  ENDMETHOD.


  METHOD fill_bcat.
    " business catalog P_BCAT in the customizing layer of THIS client: one reference per tile and
    " target mapping of the technical catalog(s); references to apps that no longer exist are removed,
    " other entries stay. SAP's page builder API (/UI2/CL_PB_API_CATALOG_PUB) with transport
    " recording off: LOCAL, not transported - repeat in every client. Reference IDs are stable (same
    " business catalog and app = same ID). Empty result: nothing to do
    DATA lt_chip  TYPE /ui2/if_pb_api_catalog_extend=>tp_t_chip.
    DATA lt_title TYPE /ui2/if_pb_api_catalog_extend=>tp_t_langu_title.
    DATA lv_added   TYPE i.
    DATA lv_removed TYPE i.
    DATA(lv_page) = |X-SAP-UI2-CATALOGPAGE:{ p_bcat }|.
    SELECT SINGLE @abap_true FROM /ui2/pb_c_pagem WHERE id = @lv_page INTO @DATA(lv_exists).
    TRY.
        DATA(lo_bcat) = NEW /ui2/cl_pb_api_catalog_pub( i_catalog_id = lv_page i_is_read_only = abap_false ).
        IF lv_exists = abap_true.
          lo_bcat->/ui2/if_pb_api_catalog_extend~get_chips_cust( IMPORTING et_chip        = lt_chip
                                                                           et_langu_title = lt_title ).
        ELSE.
          lt_title = VALUE #( ( langu = sy-langu title = condense( CONV string( p_bcat ) ) ) ).
        ENDIF.
        LOOP AT content( )-catalogs INTO DATA(ls_catalog).
          DATA(lv_tech)   = |X-SAP-UI2-CATALOGPAGE:{ ls_catalog-id }|.
          DATA(lv_prefix) = |X-SAP-UI2-PAGE:{ lv_tech }:|.
          SELECT id, basechipid FROM /ui2/pb_c_chip WHERE parentid = @lv_tech INTO TABLE @DATA(lt_tech).
          LOOP AT lt_chip INTO DATA(ls_chip) WHERE ref_chip_id CP |{ lv_prefix }*|.
            IF NOT line_exists( lt_tech[ id = ls_chip-ref_chip_id ] ).
              DELETE TABLE lt_chip FROM ls_chip.
              lv_removed += 1.
            ENDIF.
          ENDLOOP.
          LOOP AT lt_tech INTO DATA(ls_tech).
            CHECK NOT line_exists( lt_chip[ ref_chip_id = CONV string( ls_tech-id ) ] ).
            DATA(lv_id) = stable_id( |{ lv_page }\|{ ls_tech-id }| ).
            IF lv_id IS INITIAL.
              lv_id = cl_system_uuid=>create_uuid_c32_static( ).
            ENDIF.
            INSERT VALUE #( id           = |X-SAP-UI2-PAGE:{ lv_page }:{ lv_id }|
                            base_chip_id = ls_tech-basechipid
                            ref_chip_id  = ls_tech-id ) INTO TABLE lt_chip.
            lv_added += 1.
          ENDLOOP.
        ENDLOOP.
        IF lv_added = 0 AND lv_removed = 0.
          RETURN.
        ENDIF.
        r = |Business catalog { p_bcat }{ COND string( WHEN lv_exists = abap_false THEN ` (new)` ) }: | &&
            |{ lv_added } reference(s) to add, { lv_removed } broken to remove - LOCAL in client { sy-mandt }, | &&
            |not transported|.
        IF i_test = abap_true.
          RETURN.
        ENDIF.
        lo_bcat->/ui2/if_pb_api_catalog_extend~modify_cust( it_chip              = lt_chip
                                                            it_langu_title       = lt_title
                                                            iv_transport_enabled = abap_false ).
        COMMIT WORK.
        r = |Business catalog { p_bcat }{ COND string( WHEN lv_exists = abap_false THEN ` created` ) }: | &&
            |{ lv_added } reference(s) added, { lv_removed } broken removed - LOCAL in client { sy-mandt }, | &&
            |not transported|.
      CATCH cx_root INTO DATA(lx).
        r = |ERROR business catalog { p_bcat }: { exception_text( lx ) }|.
    ENDTRY.
  ENDMETHOD.


  METHOD create_role.
    DATA(lt_missing) = role_missing_catalogs( ).
    DATA(lv_record) = COND string( WHEN p_rltrk IS NOT INITIAL THEN |, record in { p_rltrk }| ).
    IF i_test = abap_true.
      r = |Role { p_role }: create if missing, catalog(s) { concat_lines_of( table = lt_missing sep = `, ` ) } | &&
          |into the menu, SU24 authorizations (open fields *), generate profile{ lv_record }|.
      RETURN.
    ENDIF.
    DATA lt_return TYPE bapirettab.

    SELECT SINGLE agr_name FROM agr_define WHERE agr_name = @p_role INTO @DATA(lv_role).
    IF sy-subrc <> 0.
      CALL FUNCTION 'PRGN_RFC_CREATE_AGR_MULTIPLE'
        EXPORTING
          activity_group      = p_role
          activity_group_text = 'ABAP Processing Center: launchpad apps'
          comment_text_line_1 = 'Created by ZPRC_INSTALL_AND_REPAIR_KIT (Basis steps)'
          no_dialog           = abap_true
          request             = p_rltrk
        TABLES
          return              = lt_return
        EXCEPTIONS
          OTHERS              = 1.
      IF sy-subrc <> 0.
        r = |ERROR: role not created ({ sy-subrc }){ return_errors( lt_return ) }|.
        RETURN.
      ENDIF.
      COMMIT WORK.
    ENDIF.

    " PFCG takes the services of a catalog from the UI5 application index: after a new installation
    " it may not be calculated yet (periodic job) - calculate it for the apps of the content
    DATA(ls_content) = content( ).
    LOOP AT ls_content-apps INTO DATA(ls_app) WHERE bsp IS NOT INITIAL.
      DATA(lv_bsp) = to_upper( ls_app-bsp ).
      SELECT SINGLE @abap_true FROM o2appl WHERE applname = @lv_bsp INTO @DATA(lv_bsp_exists).
      CHECK sy-subrc = 0.
      SELECT SINGLE @abap_true FROM /ui5/appidx WHERE bsp_appl_name = @lv_bsp INTO @DATA(lv_indexed).
      IF sy-subrc <> 0.
        SUBMIT /ui5/app_index_calculate WITH p_repo = lv_bsp EXPORTING LIST TO MEMORY AND RETURN.
        CALL FUNCTION 'LIST_FREE_MEMORY'.
      ENDIF.
      CLEAR: lv_bsp_exists, lv_indexed.
    ENDLOOP.

    " catalogs into the menu; for catalogs already there the apps are calculated again (an earlier
    " round may have added the catalog before the application index or SU24 existed)
    DATA lt_nodes TYPE STANDARD TABLE OF agr_buffi-object_id WITH EMPTY KEY.
    LOOP AT ls_content-catalogs INTO DATA(ls_cat).
      DATA(lv_cat_pattern) = |X-SAP-UI2-CATALOGPAGE:{ ls_cat-id }%|.
      SELECT object_id FROM agr_buffi WHERE agr_name = @p_role AND url LIKE @lv_cat_pattern
        APPENDING TABLE @lt_nodes.
    ENDLOOP.
    IF lt_missing IS NOT INITIAL OR lt_nodes IS NOT INITIAL.
      cl_pfcg_menu_modify=>retrieve_for_update( EXPORTING iv_role   = p_role
                                                IMPORTING er_role   = DATA(lo_menu)
                                                          et_return = lt_return ).
      IF lo_menu IS NOT BOUND.
        r = |ERROR: role menu not changeable{ return_errors( lt_return ) }|.
        RETURN.
      ENDIF.
      LOOP AT lt_nodes INTO DATA(lv_node).
        lo_menu->update_appl_for_group( EXPORTING iv_object_id      = lv_node
                                                  iv_calculate_apps = abap_true
                                        IMPORTING et_return         = DATA(lt_update) ).
        " "data not changed" (S#302) is fine; errors are reported below
        APPEND LINES OF VALUE bapirettab( FOR ls_u IN lt_update WHERE ( type = 'E' OR type = 'A' ) ( ls_u ) )
          TO lt_return.
      ENDLOOP.
      LOOP AT lt_missing INTO DATA(lv_catalog).
        " menu text (required): catalog title in the logon language, else English, else the ID
        DATA(lv_text) = VALUE #( ls_content-catalogs[ id = lv_catalog ]-titles[ langu = sy-langu ]-title
                                 DEFAULT VALUE #( ls_content-catalogs[ id = lv_catalog ]-titles[ langu = 'E' ]-title
                                                  DEFAULT lv_catalog ) ).
        lo_menu->menu_add_application_group(
          EXPORTING iv_node_text      = CONV #( lv_text )
                    iv_url_type       = 'CAT_PROVIDER'
                    iv_url            = CONV #( |X-SAP-UI2-CATALOGPAGE:{ lv_catalog }?AUTH_DEFAULTS=X&DEST_FES=| )
                    iv_calculate_apps = abap_true
          IMPORTING et_return         = DATA(lt_add) ).
        APPEND LINES OF lt_add TO lt_return.
      ENDLOOP.
      IF p_rltrk IS NOT INITIAL.
        DATA(lv_request) = p_rltrk.
        TRY.
            lo_menu->role_add_to_request( EXPORTING iv_no_dialog = abap_true
                                          IMPORTING et_return    = DATA(lt_request)
                                          CHANGING  cv_request   = lv_request ).
            APPEND LINES OF lt_request TO lt_return.
          CATCH cx_root INTO DATA(lx_request).
            APPEND VALUE #( type = 'E' message = lx_request->get_text( ) ) TO lt_return.
        ENDTRY.
      ENDIF.
      cl_pfcg_menu_modify=>save( IMPORTING et_return = DATA(lt_save) ).
      APPEND LINES OF lt_save TO lt_return.
      COMMIT WORK.
    ENDIF.

    " authorizations from the menu (SU24 of the services), open fields *, profile generated
    DATA lt_generate TYPE bapirettab.
    CALL FUNCTION 'PRGN_AUTO_GENERATE_PROFILE_NEW'
      EXPORTING
        activity_group              = p_role
        no_dialog                   = abap_true
        rebuild_auth_data           = abap_true
        org_levels_with_star        = abap_true
        fill_empty_fields_with_star = abap_true
        generate_profile            = abap_true
        request                     = p_rltrk
      TABLES
        return                      = lt_generate
      EXCEPTIONS
        OTHERS                      = 1.
    DATA(lv_generate_rc) = sy-subrc.
    APPEND LINES OF lt_generate TO lt_return.
    COMMIT WORK.

    DATA(lt_still_missing) = role_missing_catalogs( ).
    SELECT SINGLE profile FROM agr_1016 WHERE agr_name = @p_role INTO @DATA(lv_profile).
    DATA(lv_has_profile) = xsdbool( sy-subrc = 0 ).
    SELECT COUNT(*) FROM agr_1251 WHERE agr_name = @p_role AND deleted = @space INTO @DATA(lv_values).
    r = COND #( WHEN lt_still_missing IS INITIAL AND lv_has_profile = abap_true
                  THEN |Role { p_role }: catalog(s) in the menu, { lv_values } authorization value(s), | &&
                       |profile { lv_profile }{ lv_record }|
                ELSE |ERROR: role { p_role } incomplete (catalogs missing: | &&
                     |{ concat_lines_of( table = lt_still_missing sep = `, ` ) }; profile: { lv_profile }; | &&
                     |generation rc { lv_generate_rc }){ return_errors( lt_return ) }| ).
  ENDMETHOD.


  METHOD assign_role.
    DATA(lv_user) = COND xubname( WHEN p_user IS INITIAL THEN sy-uname ELSE p_user ).
    IF i_test = abap_true.
      r = |Add role { p_role } to user { lv_user } (valid from today, other roles stay), clear launchpad cache|.
      RETURN.
    ENDIF.
    DATA lt_add          TYPE STANDARD TABLE OF str_agrs.
    DATA lt_unauthorized TYPE STANDARD TABLE OF str_agrs.
    DATA lt_enqueued     TYPE STANDARD TABLE OF str_agrs.
    DATA lt_not_existing TYPE STANDARD TABLE OF str_agrs.
    lt_add = VALUE #( ( agr_name = p_role uname = lv_user from_dat = sy-datum to_dat = '99991231' ) ).
    CALL FUNCTION 'PRGN_RFC_ADD_USERS'
      TABLES
        add_users_to_actgroups    = lt_add
        not_authorized            = lt_unauthorized
        enqueued                  = lt_enqueued
        not_existing              = lt_not_existing
      EXCEPTIONS
        central_user_maint_active = 1
        OTHERS                    = 2.
    DATA(lv_rc) = sy-subrc.
    COMMIT WORK.
    " user comparison for this role only (what PFUD does): profile into the user master
    SUBMIT rhautupd_new WITH s_agr    = p_role
                        WITH sr_prof  = abap_true
                        WITH sr_comp  = abap_true
                        WITH hr_mode  = abap_false
                        WITH show_err = abap_false
                        EXPORTING LIST TO MEMORY AND RETURN.
    CALL FUNCTION 'LIST_FREE_MEMORY'.
    " the launchpad caches the catalogs per user
    TRY.
        CALL METHOD ('/UI2/CL_CACHE_MANAGER')=>('INVALIDATE_CACHE')
          EXPORTING iv_all_users = abap_false iv_user = lv_user.
      CATCH cx_root.
    ENDTRY.

    SELECT SINGLE profile FROM agr_1016 WHERE agr_name = @p_role INTO @DATA(lv_profile).
    SELECT SINGLE @abap_true FROM agr_users
      WHERE agr_name = @p_role AND uname = @lv_user AND to_dat >= @sy-datum
      INTO @DATA(lv_assigned).
    SELECT SINGLE @abap_true FROM ust04 WHERE bname = @lv_user AND profile = @lv_profile
      INTO @DATA(lv_compared).
    r = COND #( WHEN lv_assigned = abap_true AND lv_compared = abap_true
                  THEN |Role { p_role } assigned to { lv_user }, profile { lv_profile } in the user master, cache cleared|
                WHEN lv_assigned = abap_true
                  THEN |ERROR: role assigned, but profile { lv_profile } not in the user master (run PFUD)|
                WHEN lv_rc = 1 THEN `ERROR: central user administration active - assign in the CUA`
                WHEN lt_unauthorized IS NOT INITIAL THEN `ERROR: no authorization to assign the role`
                WHEN lt_enqueued IS NOT INITIAL THEN `ERROR: user or role locked`
                WHEN lt_not_existing IS NOT INITIAL THEN `ERROR: user or role does not exist`
                ELSE |ERROR: not assigned (rc { lv_rc })| ).
  ENDMETHOD.


  METHOD create_su24.
    DATA(ls_content) = content( ).
    READ TABLE ls_content-su24 INTO DATA(ls_su24)
         WITH KEY object = CONV string( i_object ) name = CONV string( i_name ).
    IF sy-subrc <> 0.
      r = `ERROR: not in a deployment descriptor`.
      RETURN.
    ENDIF.
    SELECT SINGLE * FROM usobhash
      WHERE pgmid = 'R3TR' AND object = @i_object AND obj_name = @i_name
      INTO @DATA(ls_hash).
    IF sy-subrc <> 0.
      r = `ERROR: no USOBHASH entry (activate the service binding first)`.
      RETURN.
    ENDIF.

    DATA lr_x TYPE REF TO cl_su2x_api=>tt_usobx_c.
    DATA lr_t TYPE REF TO cl_su2x_api=>tt_usobt_c.
    CREATE DATA lr_x.
    CREATE DATA lr_t.
    DATA(lv_values) = 0.
    LOOP AT ls_su24-authorizations INTO DATA(ls_auth).
      INSERT VALUE usobx_c( name = ls_hash-name type = ls_hash-type object = ls_auth-object
                            okflag = ls_auth-okflag modifier = sy-uname moddate = sy-datum modtime = sy-uzeit )
             INTO TABLE lr_x->*.
      LOOP AT ls_auth-fields INTO DATA(ls_field).
        IF ls_field-values IS INITIAL.
          INSERT VALUE usobt_c( name = ls_hash-name type = ls_hash-type object = ls_auth-object
                                field = ls_field-field modifier = sy-uname moddate = sy-datum modtime = sy-uzeit )
                 INTO TABLE lr_t->*.
        ENDIF.
        LOOP AT ls_field-values INTO DATA(lv_value).
          INSERT VALUE usobt_c( name = ls_hash-name type = ls_hash-type object = ls_auth-object
                                field = ls_field-field low = lv_value
                                modifier = sy-uname moddate = sy-datum modtime = sy-uzeit )
                 INTO TABLE lr_t->*.
          lv_values += 1.
        ENDLOOP.
      ENDLOOP.
    ENDLOOP.
    IF i_test = abap_true.
      r = |Write { lines( lr_x->* ) } object(s), { lv_values } value(s) for hash { ls_hash-name } | &&
          |(SU24 API), record in { p_trkorr }|.
      RETURN.
    ENDIF.

    TRY.
        DATA(lo_api) = NEW cl_su2x_api( id_silent = abap_true id_trkorr_su24 = p_trkorr ).
        DATA(lt_appl) = VALUE usobkey_t( ( name = ls_hash-name type = ls_hash-type ) ).
        " the merge mode returns 'wrong call' (64) also on success - the result is the log and
        " the database afterwards
        lo_api->su24_set_data_buf( it_appl      = lt_appl
                                   ir_t_usobx_c = lr_x
                                   ir_t_usobt_c = lr_t ).
        DATA lt_log TYPE bapiret2_t.
        DATA(lv_rc) = lo_api->su2x_write_buffer_to_db( EXPORTING id_trkorr = p_trkorr
                                                                 id_area   = 'SU24'
                                                       IMPORTING et_log    = lt_log ).
        COMMIT WORK.
        DATA(lv_messages) = ``.
        LOOP AT lt_log INTO DATA(ls_log) WHERE type CA 'EAX'.
          lv_messages = |{ lv_messages } { ls_log-message }|.
        ENDLOOP.
        SELECT SINGLE @abap_true FROM usobx_c WHERE name = @ls_hash-name AND type = @ls_hash-type
          INTO @DATA(lv_written).
        r = COND #( WHEN lv_written = abap_true
                      THEN |Written: { lines( lr_x->* ) } object(s), { lv_values } value(s), recorded in { p_trkorr }|
                    ELSE |ERROR: SU24 API returned { lv_rc }:{ lv_messages }| ).
      CATCH cx_root INTO DATA(lx_error).
        r = |ERROR: { lx_error->get_text( ) }|.
    ENDTRY.
  ENDMETHOD.


  METHOD find_to_worklist.
    DATA(lt_types) = VALUE string_table( ( `DDLS` ) ( `DCLS` ) ( `DDLX` ) ( `BDEF` ) ( `SRVD` ) ( `SRVB` ) ).
    LOOP AT lt_types INTO DATA(lv_type).
      LOOP AT select_tadir( CONV #( lv_type ) ) INTO DATA(ls_row).
        add( i_kind = c_tool i_category = 'TO_WORKLIST' i_object = ls_row-object i_name = ls_row-obj_name
             i_devclass = ls_row-devclass
             i_info = `For the mass activation (ADT: Activate Inactive Objects)`
             i_action = 'To worklist' ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD has_blocking.
    " prio 0 always blocks; prio 1 and 2 block while a repair is open
    LOOP AT mt_issues TRANSPORTING NO FIELDS
         WHERE prio = 0 OR ( prio BETWEEN 1 AND 2 AND action IS NOT INITIAL AND status <> c_done ).
      r = abap_true.
      RETURN.
    ENDLOOP.
  ENDMETHOD.


  METHOD check_root.
    SELECT SINGLE package_kind FROM tdevc WHERE devclass = @p_all INTO @DATA(lv_kind).
    IF sy-subrc <> 0.
      add( i_prio = 0 i_kind = c_struct i_category = 'ROOT_MISSING' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Root package { p_all } does not exist: create it (ABAP for Cloud Development), then run the report again| ).
    ELSEIF lv_kind <> '5'.
      add( i_prio = 0 i_kind = c_struct i_category = 'ROOT_LANG' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Root package { p_all } is not ABAP for Cloud Development ('{ lv_kind }'): new subpackages | &&
                    |inherit it - create it again as ABAP for Cloud Development while it is empty| ).
    ENDIF.
    IF repo_selected( ) = abap_true AND abapgit_installed( ) = abap_false.
      add( i_prio = 0 i_kind = c_install i_category = 'ABAPGIT_ABSENT' i_object = 'CLAS'
           i_name = 'ZCL_ABAPGIT_REPO_SRV'
           i_info = `abapGit developer version missing - the standalone version is not enough (its classes are local ` &&
                    `to its program). In the standalone version: "New Online" https://github.com/abapGit/abapGit into ` &&
                    `a local package (e.g. $ABAPGIT), pull, then run the kit again` ).
    ENDIF.
  ENDMETHOD.


  METHOD root_tree.
    " the root package and all its subpackages; leftovers waiting for deletion (*TO_BE_DELETED*,
    " whole subtree) are not part of the installation
    rt = subtree( p_all ).
  ENDMETHOD.


  METHOD subtree.
    rt = VALUE #( ( i_root ) ).
    DATA(lv_index) = 1.
    WHILE lv_index <= lines( rt ).
      DATA(lv_parent) = rt[ lv_index ].
      SELECT devclass FROM tdevc WHERE parentcl = @lv_parent INTO TABLE @DATA(lt_sub).
      DELETE lt_sub WHERE table_line CP '*TO_BE_DELETED*'.
      APPEND LINES OF lt_sub TO rt.
      lv_index += 1.
    ENDWHILE.
  ENDMETHOD.


  METHOD system_release.
    SELECT SINGLE release FROM cvers WHERE component = 'SAP_BASIS' INTO @DATA(lv_release).
    r = COND #( WHEN lv_release CO '0123456789 ' AND lv_release IS NOT INITIAL THEN CONV i( lv_release ) ).
  ENDMETHOD.


  METHOD required_release.
    " package name suffix _YYYY = needs the on-premise release of that year (SAP_BASIS);
    " no suffix: 0 = any release
    DATA(lv_name) = condense( CONV string( i_devclass ) ).
    DATA(lv_len) = strlen( lv_name ).
    CHECK lv_len > 5.
    DATA(lv_year) = substring( val = lv_name off = lv_len - 4 len = 4 ).
    CHECK substring( val = lv_name off = lv_len - 5 len = 1 ) = '_' AND lv_year CO '0123456789'.
    r = SWITCH #( lv_year WHEN '2020' THEN 755 WHEN '2021' THEN 756 WHEN '2022' THEN 757
                          WHEN '2023' THEN 758 WHEN '2025' THEN 816
                          ELSE COND #( WHEN lv_year > '2025' THEN 817 ) ).
  ENDMETHOD.


  METHOD release_packages.
    " packages below i_root that need a newer release than this system (top of each subtree only,
    " the folder exclusion covers the subpackages)
    DATA lv_parent TYPE devclass.
    DATA(lv_system) = system_release( ).
    CHECK lv_system > 0.
    DATA(lt_tree) = subtree( i_root ).
    LOOP AT lt_tree INTO DATA(lv_pack).
      CHECK required_release( lv_pack ) > lv_system.
      CLEAR lv_parent.
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @lv_pack INTO @lv_parent.
      CHECK required_release( lv_parent ) <= lv_system.
      APPEND CONV string( lv_pack ) TO rt.
    ENDLOOP.
  ENDMETHOD.


  METHOD release_tree.
    " all packages (with subpackages) below the root that need a newer release
    LOOP AT release_packages( p_all ) INTO DATA(lv_pack).
      APPEND LINES OF subtree( CONV #( lv_pack ) ) TO rt.
    ENDLOOP.
  ENDMETHOD.


  METHOD transport_mix.
    " abapGit records one pull in one request; CTS asks with a popup (dump in background) when a
    " package's route does not fit that request. Packages without recording do not count.
    DATA lt_routes TYPE string_table.
    DATA(lt_tree) = subtree( i_root ).
    DATA(lt_skip) = release_tree( ).
    LOOP AT lt_tree INTO DATA(lv_pack).
      CHECK NOT line_exists( lt_skip[ table_line = lv_pack ] ).
      SELECT SINGLE korrflag, pdevclass FROM tdevc WHERE devclass = @lv_pack INTO @DATA(ls_pack).
      CHECK sy-subrc = 0 AND ls_pack-korrflag IS NOT INITIAL.
      DATA(lv_route) = COND string( WHEN ls_pack-pdevclass IS INITIAL THEN `local` ELSE CONV string( ls_pack-pdevclass ) ).
      IF NOT line_exists( lt_routes[ table_line = lv_route ] ).
        APPEND lv_route TO lt_routes.
      ENDIF.
    ENDLOOP.
    CHECK lt_routes IS NOT INITIAL.
    IF lines( lt_routes ) > 1.
      r = |packages record into different routes ({ concat_lines_of( table = lt_routes sep = `, ` ) })|.
      RETURN.
    ENDIF.
    CHECK p_trkorr IS NOT INITIAL.
    SELECT SINGLE strkorr, tarsystem FROM e070 WHERE trkorr = @p_trkorr INTO @DATA(ls_request).
    IF sy-subrc <> 0.
      r = |request { p_trkorr } does not exist|.
      RETURN.
    ENDIF.
    IF ls_request-strkorr IS NOT INITIAL.
      SELECT SINGLE tarsystem FROM e070 WHERE trkorr = @ls_request-strkorr INTO @ls_request-tarsystem.
    ENDIF.
    IF lt_routes[ 1 ] = `local` AND ls_request-tarsystem IS NOT INITIAL.
      r = |packages are local, request { p_trkorr } has target { ls_request-tarsystem }: use a local request|.
    ELSEIF lt_routes[ 1 ] <> `local` AND ls_request-tarsystem IS INITIAL.
      r = |packages have transport layer { lt_routes[ 1 ] }, request { p_trkorr } is local: use a request with that target|.
    ENDIF.
  ENDMETHOD.


  METHOD expected_packages.
    " package structure below the root from the installation descriptor (parent ROOT = P_ALL);
    " translations of the descriptions come with the repositories or the translation tool - the
    " kit writes no texts directly
    LOOP AT lcl_descriptor=>gs-packages INTO DATA(ls_package) WHERE name IS NOT INITIAL AND parent IS NOT INITIAL.
      APPEND VALUE #( devclass = ls_package-name
                      parentcl = COND #( WHEN ls_package-parent = `ROOT` THEN p_all ELSE CONV devclass( ls_package-parent ) )
                      text_en  = condense( ls_package-description ) ) TO rt.
    ENDLOOP.
  ENDMETHOD.


  METHOD package_exists.
    SELECT SINGLE @abap_true FROM tdevc WHERE devclass = @i_devclass INTO @r.
  ENDMETHOD.


  METHOD language_of.
    " explicit in the installation descriptor: the package itself or the nearest parent listed there
    " (templates and packages for manual content by their kind); the root and everything without
    " such a parent: ABAP for Cloud Development
    DATA lv_parent TYPE devclass.
    r = '5'.
    DATA(lv_pack) = i_devclass.
    DO 30 TIMES.
      IF lv_pack = p_tplnac OR lv_pack = p_mannac.
        r = space.
        RETURN.
      ELSEIF lv_pack = p_tplac OR lv_pack = p_man OR lv_pack = p_all.
        RETURN.
      ENDIF.
      READ TABLE lcl_descriptor=>gs-packages INTO DATA(ls_package) WITH KEY name = CONV string( lv_pack ).
      IF sy-subrc = 0.
        r = lcl_descriptor=>package_kind( ls_package-language_version ).
        RETURN.
      ENDIF.
      CLEAR lv_parent.
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @lv_pack INTO @lv_parent.
      IF lv_parent IS INITIAL.
        RETURN.
      ENDIF.
      lv_pack = lv_parent.
    ENDDO.
  ENDMETHOD.


  METHOD is_standard.
    r = xsdbool( language_of( i_devclass ) = space ).
  ENDMETHOD.


  METHOD tree_recording.
    " as the root package: a local root (no recording, e.g. 2025) cannot be switched to recording
    " ("No change recording for local packages"), so the whole tree follows the root
    SELECT SINGLE korrflag FROM tdevc WHERE devclass = @p_all INTO @r.
  ENDMETHOD.


  METHOD target_attributes.
    " language version from the installation descriptor; software component and transport layer from
    " the template of the same language version (they differ per system)
    CLEAR: e_source, es_attr.
    DATA(lv_nac) = is_standard( i_devclass ).
    DATA(lv_template) = COND devclass( WHEN lv_nac = abap_true THEN p_tplnac ELSE p_tplac ).
    IF lv_template IS NOT INITIAL AND lv_template <> i_devclass AND package_exists( lv_template ) = abap_true.
      SELECT SINGLE dlvunit, pdevclass FROM tdevc WHERE devclass = @lv_template
        INTO CORRESPONDING FIELDS OF @es_attr.
      e_source = |rule, template { lv_template }|.
    ELSE.
      " no template (or the template itself): keep component and transport layer; a package
      " that does not exist yet (e.g. after an uninstall the templates are gone too) takes
      " them from the root package
      SELECT SINGLE dlvunit, pdevclass FROM tdevc WHERE devclass = @i_devclass
        INTO CORRESPONDING FIELDS OF @es_attr.
      e_source = `rule`.
      IF sy-subrc <> 0.
        SELECT SINGLE dlvunit, pdevclass FROM tdevc WHERE devclass = @p_all
          INTO CORRESPONDING FIELDS OF @es_attr.
        e_source = |rule, root { p_all }|.
      ENDIF.
    ENDIF.
    es_attr-package_kind = COND #( WHEN lv_nac = abap_true THEN space ELSE '5' ).

    " Standard ABAP needs a software component that allows it: on some systems the local component
    " (e.g. ZLOCAL on 2023) allows ABAP for Cloud Development only (ABAP_LANGU_SWCMP) - then HOME.
    " Read dynamically: the table does not exist on every release
    IF lv_nac = abap_true AND es_attr-dlvunit IS NOT INITIAL.
      DATA lv_allowed TYPE string.
      DATA(lv_where) = |DLVUNIT = '{ es_attr-dlvunit }'|.
      TRY.
          SELECT SINGLE ('ALLOWED_ABAP_LANGUAGE_VERSIONS') FROM ('ABAP_LANGU_SWCMP') WHERE (lv_where)
            INTO @lv_allowed.
          IF sy-subrc = 0 AND condense( lv_allowed ) = '5'.
            e_source = |{ e_source }; component { es_attr-dlvunit } allows ABAP Cloud only -> HOME|.
            es_attr-dlvunit = 'HOME'.
          ENDIF.
        CATCH cx_sy_dynamic_osql_error.
          CLEAR lv_allowed.
      ENDTRY.
    ENDIF.
  ENDMETHOD.


  METHOD find_missing_packages.
    LOOP AT expected_packages( ) INTO DATA(ls_exp).
      CHECK package_exists( ls_exp-devclass ) = abap_false.
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_MISSING' i_object = 'DEVC'
           i_name = CONV #( ls_exp-devclass ) i_devclass = ls_exp-parentcl
           i_info = |Package of the descriptor structure missing below { ls_exp-parentcl }: create it before pulling the repositories|
           i_action = |Create ({ COND string( WHEN is_standard( ls_exp-devclass ) = abap_true
                                              THEN `Standard ABAP` ELSE `ABAP Cloud` ) })| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD find_package_attributes.
    IF p_tplac IS NOT INITIAL AND package_exists( p_tplac ) = abap_false.
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_ATTR' i_object = 'DEVC' i_name = CONV #( p_tplac )
           i_info = |Template { p_tplac } missing: component and transport layer of ABAP Cloud packages are not checked| ).
    ENDIF.
    IF p_tplnac IS NOT INITIAL AND package_exists( p_tplnac ) = abap_false.
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_ATTR' i_object = 'DEVC' i_name = CONV #( p_tplnac )
           i_info = |Template { p_tplnac } missing: component and transport layer of Standard ABAP packages are not checked| ).
    ENDIF.

    " only packages in the tree below the root: leftovers elsewhere (e.g. Z_TO_BE_DELETED) are not touched
    DATA(lt_tree) = root_tree( ).
    DATA(lv_root_korr) = tree_recording( ).
    " the root package itself (its other attributes are checked with prio 0)
    SELECT SINGLE korrflag FROM tdevc WHERE devclass = @p_all INTO @DATA(lv_root_now).
    IF sy-subrc = 0 AND lv_root_now <> lv_root_korr.
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_ATTR' i_object = 'DEVC' i_name = CONV #( p_all )
           i_devclass = p_all
           i_info = |Root package: change recording '{ lv_root_now }' -> '{ lv_root_korr }' (Standard ABAP | &&
                    |packages need HOME, HOME records changes)|
           i_action = 'Set attributes (package API)' ).
    ENDIF.
    LOOP AT lt_tree INTO DATA(lv_pack) FROM 2.   " line 1 = root package: prio 0
      DATA(ls_tadir) = VALUE ty_tadir( object = 'DEVC' obj_name = lv_pack devclass = lv_pack ).
      SELECT SINGLE dlvunit, package_kind, pdevclass, korrflag FROM tdevc WHERE devclass = @lv_pack INTO @DATA(ls_old).
      CHECK sy-subrc = 0.       " no TDEVC: ORPHAN_TADIR
      target_attributes( EXPORTING i_devclass = lv_pack IMPORTING e_source = DATA(lv_source) es_attr = DATA(ls_new) ).
      " language version: the package API cannot change it - hint only
      IF ls_old-package_kind <> ls_new-package_kind.
        add( i_prio = 1 i_kind = c_struct i_category = 'PKG_LANG' i_object = 'DEVC' i_name = ls_tadir-obj_name
             i_devclass = ls_tadir-devclass
             i_info = |Language version '{ ls_old-package_kind }', the installation descriptor expects | &&
                      |'{ ls_new-package_kind }' ({ COND string( WHEN ls_new-package_kind = space THEN `Standard ABAP`
                                                                ELSE `ABAP for Cloud Development` ) }): | &&
                      |delete the package while it is empty, the next run creates it again| ).
      ENDIF.
      DATA(lv_diff) = ``.
      IF ls_old-dlvunit <> ls_new-dlvunit.
        lv_diff = |{ lv_diff }{ COND string( WHEN lv_diff IS NOT INITIAL THEN `, ` ) }component { ls_old-dlvunit } -> { ls_new-dlvunit }|.
      ENDIF.
      IF ls_old-pdevclass <> ls_new-pdevclass.
        lv_diff = |{ lv_diff }{ COND string( WHEN lv_diff IS NOT INITIAL THEN `, ` ) }transport layer '{ ls_old-pdevclass }' -> '{ ls_new-pdevclass }'|.
      ENDIF.
      " change recording as in the root package: abapGit refuses a repository that mixes recording
      " and local packages ("Mix of transportable and non-transportable packages")
      " only switched on: a package CTS wants recording (HOME, PKG_RECORD) cannot be switched off
      IF lv_root_korr = abap_true AND ls_old-korrflag IS INITIAL.
        lv_diff = |{ lv_diff }{ COND string( WHEN lv_diff IS NOT INITIAL THEN `, ` ) }change recording | &&
                  |'{ ls_old-korrflag }' -> '{ lv_root_korr }' (as root { p_all })|.
      ENDIF.
      CHECK lv_diff IS NOT INITIAL.
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_ATTR' i_object = 'DEVC' i_name = ls_tadir-obj_name
           i_devclass = ls_tadir-devclass
           i_info = |{ COND string( WHEN ls_new-package_kind = space THEN `Standard ABAP`
                                    ELSE `ABAP for Cloud Development` ) } package ({ lv_source }): { lv_diff }|
           i_action = 'Set attributes (package API)' ).
    ENDLOOP.
  ENDMETHOD.


  METHOD create_package.
    DATA lo_package TYPE REF TO if_package.
    DATA(lv_pack) = CONV devclass( i_name ).
    DATA(lt_expected) = expected_packages( ).
    READ TABLE lt_expected INTO DATA(ls_exp) WITH KEY devclass = lv_pack.
    IF sy-subrc <> 0.
      r = `ERROR: not part of the standard structure`.
      RETURN.
    ENDIF.
    IF package_exists( lv_pack ) = abap_true.
      r = `Package exists`.
      RETURN.
    ENDIF.

    DATA(lv_prefix) = ``.
    IF package_exists( ls_exp-parentcl ) = abap_false.
      IF i_test = abap_true.
        r = |Possible after { ls_exp-parentcl } has been created|.
        RETURN.
      ENDIF.
      lv_prefix = |{ create_package( i_name = CONV #( ls_exp-parentcl ) i_test = abap_false ) } / |.
      IF lv_prefix CS 'ERROR'.
        r = lv_prefix.
        RETURN.
      ENDIF.
    ENDIF.

    IF i_test = abap_true.
      r = |Create below { ls_exp-parentcl } as { COND string( WHEN is_standard( lv_pack ) = abap_true
                                                               THEN `Standard ABAP` ELSE `ABAP Cloud` ) }|
       && COND string( WHEN p_trkorr IS NOT INITIAL THEN |, request { p_trkorr }| ).
      RETURN.
    ENDIF.

    " package API with the attributes by rule (language version, component, transport layer);
    " saving with P_TRKORR records R3TR DEVC in the request
    SELECT SINGLE korrflag, tpclass FROM tdevc
      WHERE devclass = @ls_exp-parentcl
      INTO @DATA(ls_parent).
    target_attributes( EXPORTING i_devclass = lv_pack IMPORTING es_attr = DATA(ls_attr) ).
    DATA(ls_data) = VALUE scompkdtln( devclass   = lv_pack
                                      ctext      = COND #( WHEN ls_exp-text_en IS NOT INITIAL
                                                           THEN ls_exp-text_en ELSE CONV #( lv_pack ) )
                                      parentcl   = ls_exp-parentcl
                                      dlvunit    = ls_attr-dlvunit
                                      " like the parent: below a local package CTS refuses change recording
                                      " on creation ("No change recording for local packages"); PKG_ATTR
                                      " switches a HOME package to recording in the next round
                                      korrflag   = ls_parent-korrflag
                                      pdevclass  = ls_attr-pdevclass
                                      tpclass    = ls_parent-tpclass
                                      packkind   = ls_attr-package_kind
                                      language   = 'E'
                                      masterlang = 'E'
                                      as4user    = sy-uname ).
    cl_package_factory=>create_new_package(
      EXPORTING
        i_reuse_deleted_object = abap_true
        i_suppress_dialog      = abap_true
      IMPORTING
        e_package              = lo_package
      CHANGING
        c_package_data         = ls_data
      EXCEPTIONS
        OTHERS                 = 1 ).
    IF sy-subrc <> 0 OR lo_package IS NOT BOUND.
      r = |{ lv_prefix }ERROR create: { last_message( ) }|.
      RETURN.
    ENDIF.
    lo_package->save( EXPORTING  i_transport_request = p_trkorr
                                 i_suppress_dialog   = abap_true
                      EXCEPTIONS OTHERS              = 1 ).
    IF sy-subrc <> 0.
      r = |{ lv_prefix }ERROR save: { last_message( ) }|.
      lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 1 ).
      RETURN.
    ENDIF.
    lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 1 ).
    r = |{ lv_prefix }Created ({ COND string( WHEN ls_attr-package_kind = space THEN `Standard ABAP`
                                              ELSE `ABAP Cloud` ) }, component { ls_attr-dlvunit }), | &&
        |recorded in { COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }|.
  ENDMETHOD.


  METHOD find_record_packages.
    " subpackages a pull could not create ("Change recording must be activated for package"): CTS
    " wants them recording (e.g. HOME), abapGit creates them like their parent. The kit creates them
    " with recording in P_TRKORR; the parent comes from the folder structure of the repository
    LOOP AT mt_record_pkgs INTO DATA(lv_entry).
      SPLIT lv_entry AT '|' INTO DATA(lv_pack) DATA(lv_repo).
      CHECK package_exists( CONV #( lv_pack ) ) = abap_false.
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_RECORD' i_object = 'DEVC' i_name = CONV #( lv_pack )
           i_devclass = CONV #( lv_repo )
           i_info = |Subpackage of { lv_repo }: abapGit cannot create it without change recording| &&
                    COND string( WHEN p_trkorr IS INITIAL THEN ` - enter a request (P_TRKORR)` )
           i_action = COND #( WHEN p_trkorr IS NOT INITIAL THEN 'Create with recording (API)' ) ).
    ENDLOOP.
  ENDMETHOD.


  METHOD create_record_package.
    DATA lo_package TYPE REF TO if_package.
    DATA lv_parent  TYPE devclass.
    DATA(lv_pack) = CONV devclass( i_name ).
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = |ERROR: { mv_pool_error }|.
      RETURN.
    ENDIF.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).
    PERFORM repo_package_parent IN PROGRAM (lv_pool) USING i_repo lv_pack lv_user lv_token CHANGING lv_parent.
    IF lv_parent IS INITIAL OR package_exists( lv_parent ) = abap_false.
      r = |ERROR: parent of { lv_pack } not found in the repository folders ('{ lv_parent }')|.
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |Create below { lv_parent } with change recording, request { p_trkorr }|.
      RETURN.
    ENDIF.
    " component and language version as the parent (the package itself is not there yet)
    target_attributes( EXPORTING i_devclass = lv_parent IMPORTING es_attr = DATA(ls_attr) ).
    DATA(ls_data) = VALUE scompkdtln( devclass   = lv_pack
                                      ctext      = CONV #( lv_pack )
                                      parentcl   = lv_parent
                                      dlvunit    = ls_attr-dlvunit
                                      korrflag   = abap_true
                                      pdevclass  = ls_attr-pdevclass
                                      packkind   = ls_attr-package_kind
                                      language   = 'E'
                                      masterlang = 'E'
                                      as4user    = sy-uname ).
    cl_package_factory=>create_new_package( EXPORTING  i_reuse_deleted_object = abap_true
                                                       i_suppress_dialog      = abap_true
                                            IMPORTING  e_package              = lo_package
                                            CHANGING   c_package_data         = ls_data
                                            EXCEPTIONS OTHERS                 = 1 ).
    IF sy-subrc <> 0 OR lo_package IS NOT BOUND.
      " the failed pull left the package in the buffer of the package API (same session): take
      " that one and give it change recording
      DATA(lv_create_error) = last_message( ).
      cl_package_factory=>load_package( EXPORTING  i_package_name = lv_pack
                                        IMPORTING  e_package      = lo_package
                                        EXCEPTIONS OTHERS         = 1 ).
      IF sy-subrc <> 0 OR lo_package IS NOT BOUND.
        r = |ERROR create: { lv_create_error }|.
        RETURN.
      ENDIF.
      lo_package->set_changeable( EXPORTING  i_changeable = abap_true i_suppress_dialog = abap_true
                                  EXCEPTIONS OTHERS = 1 ).
      lo_package->set_all_attributes(
        EXPORTING  i_package_data = ls_data
                   i_data_sign    = VALUE scompksign( korrflag = abap_true dlvunit = abap_true packkind = abap_true )
        EXCEPTIONS OTHERS         = 1 ).
      IF sy-subrc <> 0.
        r = |ERROR create: { lv_create_error } / buffer: { last_message( ) }|.
        lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 1 ).
        RETURN.
      ENDIF.
    ENDIF.
    lo_package->save( EXPORTING  i_transport_request = p_trkorr i_suppress_dialog = abap_true
                      EXCEPTIONS OTHERS              = 1 ).
    r = COND #( WHEN sy-subrc <> 0 THEN |ERROR save: { last_message( ) }|
                ELSE |Created below { lv_parent } with change recording (component { ls_attr-dlvunit }), | &&
                     |recorded in { p_trkorr } - the next pull fills it| ).
    lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 1 ).
  ENDMETHOD.


  METHOD copy_package_attributes.
    DATA(lv_pack) = CONV devclass( i_name ).
    target_attributes( EXPORTING i_devclass = lv_pack IMPORTING e_source = DATA(lv_source) es_attr = DATA(ls_new) ).
    IF i_test = abap_true.
      r = |Package API: component { ls_new-dlvunit }, | &&
          |transport layer '{ ls_new-pdevclass }' ({ lv_source })| &&
          COND string( WHEN p_trkorr IS NOT INITIAL THEN |, recorded in { p_trkorr }| ).
      RETURN.
    ENDIF.
    r = |{ save_package_attributes( i_devclass = lv_pack is_attr = ls_new ) } ({ lv_source })|.
  ENDMETHOD.


  METHOD save_package_attributes.
    " official package API (like SE21/ADT): software component, transport layer and change
    " recording (the language version of an existing package cannot be changed by API: PKG_LANG);
    " SAVE with P_TRKORR records R3TR DEVC, so a transport landscape gets the same attributes. SAP
    " refuses a change that does not fit the content - then the error is reported, nothing forced
    DATA lo_package TYPE REF TO if_package.
    cl_package_factory=>load_package( EXPORTING  i_package_name = i_devclass
                                                 i_force_reload = abap_true
                                      IMPORTING  e_package      = lo_package
                                      EXCEPTIONS OTHERS         = 1 ).
    IF sy-subrc <> 0 OR lo_package IS NOT BOUND.
      r = |ERROR load: { last_message( ) }|.
      RETURN.
    ENDIF.
    lo_package->set_changeable( EXPORTING  i_changeable = abap_true i_suppress_dialog = abap_true
                                EXCEPTIONS OTHERS = 1 ).
    IF sy-subrc <> 0.
      r = |ERROR lock: { last_message( ) }|.
      RETURN.
    ENDIF.
    DATA(lv_root_korr) = tree_recording( ).
    DATA(ls_data) = VALUE scompkdtln( devclass  = i_devclass
                                      dlvunit   = is_attr-dlvunit
                                      pdevclass = is_attr-pdevclass
                                      " change recording as in the root (see FIND_PACKAGE_ATTRIBUTES)
                                      korrflag  = lv_root_korr ).
    DATA(ls_sign) = VALUE scompksign( dlvunit = abap_true pdevclass = abap_true
                                      korrflag = lv_root_korr ).   " only switched on (see above)
    lo_package->set_all_attributes( EXPORTING  i_package_data = ls_data i_data_sign = ls_sign
                                    EXCEPTIONS OTHERS         = 1 ).
    IF sy-subrc <> 0.
      r = |ERROR attributes: { last_message( ) }|.
    ELSE.
      lo_package->save( EXPORTING  i_transport_request = p_trkorr i_suppress_dialog = abap_true
                        EXCEPTIONS OTHERS              = 1 ).
      r = COND #( WHEN sy-subrc <> 0 THEN |ERROR save: { last_message( ) }|
                  ELSE |Package API: attributes set, recorded in | &&
                       |{ COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }| ).
    ENDIF.
    lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 1 ).
  ENDMETHOD.


  METHOD find_manual_content.
    " service groups, SU22 values, technical catalogs and object types are installed manually
    " (decision 18.11.): in a repository tree abapGit would try to delete them on every pull
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pack IN root_tree( ) WHERE ( table_line <> p_man AND table_line <> p_mannac )
                       ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    CHECK lr_tree IS NOT INITIAL.
    SELECT object, obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND object IN ('G4BA','SUSH','UIAC','NONT','RONT')
        AND devclass IN @lr_tree AND delflag = @space
      INTO TABLE @DATA(lt_objects).
    LOOP AT lt_objects INTO DATA(ls_object).
      DATA(lv_target) = COND devclass( WHEN is_standard( ls_object-devclass ) = abap_true THEN p_mannac ELSE p_man ).
      CHECK lv_target IS NOT INITIAL.
      add( i_prio = 1 i_kind = c_struct i_category = 'MANUAL_CONTENT' i_object = ls_object-object
           i_name = ls_object-obj_name i_devclass = ls_object-devclass
           i_info = |Installed manually, not part of a repository: in { ls_object-devclass } abapGit would try to delete it on every pull|
           i_action = |Move to { lv_target }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD move_object.
    CALL FUNCTION 'TR_TADIR_INTERFACE'
      EXPORTING
        wi_test_modus     = i_test
        wi_tadir_pgmid    = 'R3TR'
        wi_tadir_object   = i_object
        wi_tadir_obj_name = i_name
        wi_tadir_devclass = i_target
      EXCEPTIONS
        OTHERS            = 1.
    IF sy-subrc = 0.
      r = |{ COND string( WHEN i_test = abap_true THEN `Possible:` ELSE `Moved:` ) } { i_target }|.
    ELSE.
      r = |ERROR: { last_message( ) }|.
    ENDIF.
  ENDMETHOD.


  METHOD repo_catalog.
    " installation order = order of the installation descriptor (ABAP-PRC: tools first - decoupled,
    " nothing depends on them -, core, demos and tests); selected in the repository popup or S_REPO
    DATA(lv_step) = 0.
    LOOP AT lcl_descriptor=>gs-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL.
      lv_step += 1.
      APPEND VALUE #( step     = lv_step
                      name     = condense( ls_repo-name )
                      url      = condense( ls_repo-url )
                      package  = ls_repo-package
                      depends  = ls_repo-depends_on
                      optional = ls_repo-optional
                      text     = ls_repo-description
                      selected = xsdbool( line_exists( mt_repo_sel[ table_line = to_upper( ls_repo-name ) ] ) ) )
             TO rt.
    ENDLOOP.
  ENDMETHOD.


  METHOD repo_selected.
    r = xsdbool( mt_repo_sel IS NOT INITIAL ).
  ENDMETHOD.


  METHOD abapgit_installed.
    SELECT SINGLE @abap_true FROM seoclass WHERE clsname = 'ZCL_ABAPGIT_REPO_SRV' INTO @r.
  ENDMETHOD.


  METHOD git_credentials.
    " public repositories need no login. A private repository is created once in abapGit with
    " login, then the kit runs again
    CLEAR: e_user, e_token.
  ENDMETHOD.


  METHOD git_pool.
    " The abapGit API is called statically typed from a subroutine pool generated at runtime:
    " the kit stays a single source without a static dependency on abapGit. Only the abapGit API
    " is used (repository service, pull with checks) - no own (de)serialization.
    DATA lv_message TYPE c LENGTH 240.
    DATA lv_line    TYPE i.

    IF mv_pool IS NOT INITIAL OR mv_pool_error IS NOT INITIAL.
      r = mv_pool.
      RETURN.
    ENDIF.

    DATA(lt_code) = VALUE string_table(
      ( `PROGRAM.` )
      ( `FORM get_repo USING iv_package TYPE devclass iv_user TYPE string iv_token TYPE string` )
      ( `             CHANGING ci_repo TYPE REF TO zif_abapgit_repo cv_error TYPE string.` )
      ( `  DATA lt_list   TYPE zif_abapgit_repo_srv=>ty_repo_list.` )
      ( `  DATA li_repo   TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_online TYPE REF TO zif_abapgit_repo_online.` )
      ( `  DATA lv_url    TYPE string.` )
      ( `  DATA lx_error  TYPE REF TO zcx_abapgit_exception.` )
      ( `  CLEAR ci_repo.` )
      ( `  TRY.` )
      ( `      lt_list = zcl_abapgit_repo_srv=>get_instance( )->list( ).` )
      ( `      LOOP AT lt_list INTO li_repo.` )
      ( `        IF li_repo->get_package( ) = iv_package AND li_repo->is_offline( ) = abap_false.` )
      ( `          ci_repo = li_repo.` )
      ( `          EXIT.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `      IF ci_repo IS BOUND AND iv_token IS NOT INITIAL.` )
      ( `        li_online ?= ci_repo.` )
      ( `        lv_url = li_online->get_url( ).` )
      ( `        zcl_abapgit_login_manager=>set_basic( iv_uri = lv_url iv_username = iv_user iv_password = iv_token ).` )
      ( `      ENDIF.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM repo_info USING iv_package TYPE devclass` )
      ( `              CHANGING cv_found TYPE abap_bool cv_url TYPE string cv_branch TYPE string cv_error TYPE string.` )
      ( `  DATA li_repo   TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_online TYPE REF TO zif_abapgit_repo_online.` )
      ( `  DATA lv_empty  TYPE string.` )
      ( `  PERFORM get_repo USING iv_package lv_empty lv_empty CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS BOUND.` )
      ( `    li_online ?= li_repo.` )
      ( `    cv_found  = abap_true.` )
      ( `    cv_url    = li_online->get_url( ).` )
      ( `    cv_branch = li_online->get_selected_branch( ).` )
      ( `  ENDIF.` )
      ( `ENDFORM.` )
      ( `FORM repo_register USING iv_package TYPE devclass iv_url TYPE string iv_user TYPE string iv_token TYPE string` )
      ( `                  CHANGING cv_error TYPE string.` )
      ( `  DATA lx_error TYPE REF TO zcx_abapgit_exception.` )
      ( `  TRY.` )
      ( `      IF iv_token IS NOT INITIAL.` )
      ( `        zcl_abapgit_login_manager=>set_basic( iv_uri = iv_url iv_username = iv_user iv_password = iv_token ).` )
      ( `      ENDIF.` )
      ( `      zcl_abapgit_repo_srv=>get_instance( )->new_online(` )
      ( `        iv_url            = iv_url` )
      ( `        iv_branch_name    = 'refs/heads/main'` )
      ( `        iv_package        = iv_package` )
      ( `        iv_folder_logic   = zif_abapgit_dot_abapgit=>c_folder_logic-full` )
      ( `        iv_abap_lang_vers = zif_abapgit_dot_abapgit=>c_abap_language_version-undefined ).` )
      ( `      COMMIT WORK.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM repo_exclude USING iv_package TYPE devclass it_sub TYPE string_table iv_apply TYPE abap_bool` )
      ( `                 CHANGING ct_missing TYPE string_table cv_error TYPE string.` )
      ( `  DATA li_repo     TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA ls_settings TYPE zif_abapgit_persistence=>ty_repo-local_settings.` )
      ( `  DATA lv_sub      TYPE string.` )
      ( `  DATA lv_devclass TYPE devclass.` )
      ( `  DATA lv_path     TYPE string.` )
      ( `  DATA lv_empty    TYPE string.` )
      ( `  DATA lx_error    TYPE REF TO zcx_abapgit_exception.` )
      ( `  CLEAR ct_missing.` )
      ( `  PERFORM get_repo USING iv_package lv_empty lv_empty CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      ls_settings = li_repo->get_local_settings( ).` )
      ( `      LOOP AT it_sub INTO lv_sub.` )
      ( `        lv_devclass = lv_sub.` )
      ( `        lv_path = zcl_abapgit_folder_logic=>get_instance( )->package_to_path(` )
      ( `          iv_top = iv_package io_dot = li_repo->get_dot_abapgit( ) iv_package = lv_devclass ).` )
      ( `        CONCATENATE lv_path '*' INTO lv_path.` )
      ( `        READ TABLE ls_settings-exclude_remote_paths WITH KEY table_line = lv_path TRANSPORTING NO FIELDS.` )
      ( `        IF sy-subrc <> 0.` )
      ( `          APPEND lv_path TO ct_missing.` )
      ( `          APPEND lv_path TO ls_settings-exclude_remote_paths.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `      IF iv_apply = abap_true AND ct_missing IS NOT INITIAL.` )
      ( `        li_repo->set_local_settings( ls_settings ).` )
      ( `        COMMIT WORK.` )
      ( `      ENDIF.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM objects_delete USING it_objects TYPE string_table iv_trkorr TYPE trkorr` )
      ( `                   CHANGING ct_messages TYPE string_table cv_error TYPE string.` )
      ( `  DATA lt_tadir    TYPE zif_abapgit_definitions=>ty_tadir_tt.` )
      ( `  DATA ls_tadir    TYPE zif_abapgit_definitions=>ty_tadir.` )
      ( `  DATA ls_checks   TYPE zif_abapgit_definitions=>ty_delete_checks.` )
      ( `  DATA li_log      TYPE REF TO zif_abapgit_log.` )
      ( `  DATA lt_messages TYPE zif_abapgit_log=>ty_log_outs.` )
      ( `  DATA ls_message  TYPE zif_abapgit_log=>ty_log_out.` )
      ( `  DATA lv_entry    TYPE string.` )
      ( `  DATA lv_line     TYPE string.` )
      ( `  DATA lx_error    TYPE REF TO zcx_abapgit_exception.` )
      ( `  LOOP AT it_objects INTO lv_entry.` )
      ( `    CLEAR ls_tadir.` )
      ( `    ls_tadir-pgmid = 'R3TR'.` )
      ( `    SPLIT lv_entry AT '|' INTO ls_tadir-object ls_tadir-obj_name ls_tadir-devclass.` )
      ( `    INSERT ls_tadir INTO TABLE lt_tadir.` )
      ( `  ENDLOOP.` )
      ( `  IF iv_trkorr IS NOT INITIAL.` )
      ( `    ls_checks-transport-required  = abap_true.` )
      ( `    ls_checks-transport-transport = iv_trkorr.` )
      ( `  ENDIF.` )
      ( `  CREATE OBJECT li_log TYPE zcl_abapgit_log.` )
      ( `  TRY.` )
      ( `      zcl_abapgit_objects=>delete( it_tadir = lt_tadir is_checks = ls_checks ii_log = li_log ).` )
      ( `      COMMIT WORK.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `  lt_messages = li_log->get_messages( ).` )
      ( `  LOOP AT lt_messages INTO ls_message WHERE type CA 'EWA'.` )
      ( `    CONCATENATE ls_message-type ls_message-obj_type ls_message-obj_name ls_message-text` )
      ( `      INTO lv_line SEPARATED BY space.` )
      ( `    APPEND lv_line TO ct_messages.` )
      ( `  ENDLOOP.` )
      ( `ENDFORM.` )
      ( `FORM repo_changes USING iv_package TYPE devclass iv_user TYPE string iv_token TYPE string` )
      ( `                 CHANGING cv_count TYPE i cv_i18n TYPE i cv_error TYPE string.` )
      ( `  DATA li_repo    TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lt_results TYPE zif_abapgit_definitions=>ty_results_tt.` )
      ( `  DATA ls_result  TYPE zif_abapgit_definitions=>ty_result.` )
      ( `  DATA lx_error   TYPE REF TO zcx_abapgit_exception.` )
      ( `  CLEAR: cv_count, cv_i18n.` )
      ( `  PERFORM get_repo USING iv_package iv_user iv_token CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      li_repo->refresh( iv_drop_cache = abap_true ).` )
      ( `      lt_results = zcl_abapgit_repo_status=>calculate( li_repo ).` )
      ( `      LOOP AT lt_results INTO ls_result WHERE rstate IS NOT INITIAL.` )
      ( `        IF ls_result-filename CP '*.i18n.*'.` )
      ( `          cv_i18n = cv_i18n + 1.` )
      ( `        ELSE.` )
      ( `          cv_count = cv_count + 1.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      " parent of a subpackage from the remote folders (folder logic FULL: folder = package name,
      " the start folder /src/ = the repository package)
      ( `FORM repo_package_parent USING iv_package TYPE devclass iv_sub TYPE devclass iv_user TYPE string` )
      ( `                               iv_token TYPE string CHANGING cv_parent TYPE devclass.` )
      ( `  DATA li_repo  TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lv_error TYPE string.` )
      ( `  DATA lt_parts TYPE string_table.` )
      ( `  DATA lv_count TYPE i.` )
      ( `  DATA lv_last  TYPE string.` )
      ( `  DATA lv_prev  TYPE string.` )
      ( `  DATA lv_sub   TYPE string.` )
      ( `  CLEAR cv_parent.` )
      ( `  PERFORM get_repo USING iv_package iv_user iv_token CHANGING li_repo lv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  lv_sub = to_lower( iv_sub ).` )
      ( `  TRY.` )
      ( `      DATA(lt_files) = li_repo->get_files_remote( ).` )
      ( `    CATCH zcx_abapgit_exception.` )
      ( `      RETURN.` )
      ( `  ENDTRY.` )
      ( `  LOOP AT lt_files ASSIGNING FIELD-SYMBOL(<ls_file>) WHERE filename = 'package.devc.xml'.` )
      ( `    SPLIT <ls_file>-path AT '/' INTO TABLE lt_parts.` )
      ( `    DELETE lt_parts WHERE table_line IS INITIAL.` )
      ( `    lv_count = lines( lt_parts ).` )
      ( `    IF lv_count < 2.` )
      ( `      CONTINUE.` )
      ( `    ENDIF.` )
      ( `    READ TABLE lt_parts INDEX lv_count INTO lv_last.` )
      ( `    IF lv_last <> lv_sub.` )
      ( `      CONTINUE.` )
      ( `    ENDIF.` )
      ( `    READ TABLE lt_parts INDEX lv_count - 1 INTO lv_prev.` )
      ( `    IF lv_count = 2.` )
      ( `      cv_parent = iv_package.` )
      ( `    ELSE.` )
      ( `      cv_parent = to_upper( lv_prev ).` )
      ( `    ENDIF.` )
      ( `    RETURN.` )
      ( `  ENDLOOP.` )
      ( `ENDFORM.` )
      ( `FORM repo_pull USING iv_package TYPE devclass iv_trkorr TYPE trkorr iv_user TYPE string iv_token TYPE string` )
      ( `              CHANGING ct_messages TYPE string_table cv_status TYPE sy-msgty cv_error TYPE string.` )
      ( `  DATA li_repo     TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_pull     TYPE REF TO zif_abapgit_repo_pull.` )
      ( `  DATA ls_checks   TYPE zif_abapgit_definitions=>ty_deserialize_checks.` )
      ( `  DATA li_log      TYPE REF TO zif_abapgit_log.` )
      ( `  DATA lt_messages TYPE zif_abapgit_log=>ty_log_outs.` )
      ( `  DATA ls_message  TYPE zif_abapgit_log=>ty_log_out.` )
      ( `  DATA lo_settings TYPE REF TO zcl_abapgit_settings.` )
      ( `  DATA lv_popup    TYPE abap_bool.` )
      ( `  DATA lv_line     TYPE string.` )
      ( `  DATA lx_error    TYPE REF TO zcx_abapgit_exception.` )
      ( `  FIELD-SYMBOLS <ls_item> TYPE zif_abapgit_definitions=>ty_overwrite.` )
      ( `  PERFORM get_repo USING iv_package iv_user iv_token CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      li_repo->refresh( iv_drop_cache = abap_true ).` )
      ( `      li_pull = zcl_abapgit_repo_factory=>get_repo_pull( li_repo ).` )
      ( `      ls_checks = li_pull->checks( ).` )
      ( `      LOOP AT ls_checks-overwrite ASSIGNING <ls_item>.` )
      ( `        <ls_item>-decision = zif_abapgit_definitions=>c_yes.` )
      ( `      ENDLOOP.` )
      ( `      LOOP AT ls_checks-warning_package ASSIGNING <ls_item>.` )
      ( `        <ls_item>-decision = zif_abapgit_definitions=>c_yes.` )
      ( `      ENDLOOP.` )
      ( `      LOOP AT ls_checks-data_loss ASSIGNING <ls_item>.` )
      ( `        <ls_item>-decision = zif_abapgit_definitions=>c_no.` )
      ( `        CONCATENATE 'W' <ls_item>-obj_type <ls_item>-obj_name 'skipped: data loss' INTO lv_line SEPARATED BY space.` )
      ( `        APPEND lv_line TO ct_messages.` )
      ( `      ENDLOOP.` )
      ( `      LOOP AT ls_checks-delete_tabl_with_data ASSIGNING <ls_item>.` )
      ( `        <ls_item>-decision = zif_abapgit_definitions=>c_no.` )
      ( `        CONCATENATE 'W' <ls_item>-obj_type <ls_item>-obj_name 'not deleted: table has data' INTO lv_line SEPARATED BY space.` )
      ( `        APPEND lv_line TO ct_messages.` )
      ( `      ENDLOOP.` )
      ( `      ls_checks-requirements-decision = zif_abapgit_definitions=>c_yes.` )
      ( `      ls_checks-dependencies-decision = zif_abapgit_definitions=>c_yes.` )
      ( `      IF ls_checks-transport-required = abap_true AND iv_trkorr IS INITIAL.` )
      ( `        cv_error = 'The packages record changes: enter a request (P_TRKORR)'.` )
      ( `        RETURN.` )
      ( `      ENDIF.` )
      " abapGit asks for a request only when the root package of the repository records changes;
      " subpackages that record (Standard ABAP in HOME) need it as well - given request always
      ( `      IF iv_trkorr IS NOT INITIAL.` )
      ( `        ls_checks-transport-required  = abap_true.` )
      ( `        ls_checks-transport-transport = iv_trkorr.` )
      ( `      ENDIF.` )
      ( `      IF ls_checks-customizing-required = abap_true.` )
      ( `        ls_checks-customizing-transport = iv_trkorr.` )
      ( `      ENDIF.` )
      ( `      lo_settings = zcl_abapgit_persist_factory=>get_settings( )->read( ).` )
      ( `      lv_popup = lo_settings->get_activate_wo_popup( ).` )
      ( `      lo_settings->set_activate_wo_popup( abap_true ).` )
      ( `      CREATE OBJECT li_log TYPE zcl_abapgit_log.` )
      ( `      li_pull->pull( is_checks = ls_checks ii_log = li_log ).` )
      ( `      COMMIT WORK.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `  IF lo_settings IS BOUND.` )
      ( `    lo_settings->set_activate_wo_popup( lv_popup ).` )
      ( `  ENDIF.` )
      ( `  " the abapGit log also after an exception: it names the objects that failed` )
      ( `  IF li_log IS BOUND.` )
      ( `    cv_status = li_log->get_status( ).` )
      ( `    lt_messages = li_log->get_messages( ).` )
      ( `    LOOP AT lt_messages INTO ls_message WHERE type CA 'EWA'.` )
      ( `      CONCATENATE ls_message-type ls_message-obj_type ls_message-obj_name ls_message-text` )
      ( `        INTO lv_line SEPARATED BY space.` )
      ( `      APPEND lv_line TO ct_messages.` )
      ( `    ENDLOOP.` )
      ( `  ENDIF.` )
      ( `ENDFORM.` )
      ( `FORM repo_purge USING iv_package TYPE devclass iv_trkorr TYPE trkorr` )
      ( `               CHANGING ct_messages TYPE string_table cv_error TYPE string.` )
      ( `  DATA li_repo     TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA ls_checks   TYPE zif_abapgit_definitions=>ty_delete_checks.` )
      ( `  DATA li_log      TYPE REF TO zif_abapgit_log.` )
      ( `  DATA lt_messages TYPE zif_abapgit_log=>ty_log_outs.` )
      ( `  DATA ls_message  TYPE zif_abapgit_log=>ty_log_out.` )
      ( `  DATA lv_line     TYPE string.` )
      ( `  DATA lv_empty    TYPE string.` )
      ( `  DATA lx_error    TYPE REF TO zcx_abapgit_exception.` )
      ( `  PERFORM get_repo USING iv_package lv_empty lv_empty CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  IF iv_trkorr IS NOT INITIAL.` )
      ( `    ls_checks-transport-required  = abap_true.` )
      ( `    ls_checks-transport-transport = iv_trkorr.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      li_log = zcl_abapgit_repo_srv=>get_instance( )->purge( ii_repo = li_repo is_checks = ls_checks` )
      ( `                                                             iv_keep_repo = abap_false ).` )
      ( `      COMMIT WORK.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `  IF li_log IS BOUND.` )
      ( `    lt_messages = li_log->get_messages( ).` )
      ( `    LOOP AT lt_messages INTO ls_message WHERE type CA 'EWA'.` )
      ( `      CONCATENATE ls_message-type ls_message-obj_type ls_message-obj_name ls_message-text` )
      ( `        INTO lv_line SEPARATED BY space.` )
      ( `      APPEND lv_line TO ct_messages.` )
      ( `    ENDLOOP.` )
      ( `  ENDIF.` )
      ( `ENDFORM.` )
      ( `FORM repo_exclude_remote USING iv_package TYPE devclass iv_user TYPE string iv_token TYPE string` )
      ( `                               iv_release TYPE i iv_apply TYPE abap_bool` )
      ( `                         CHANGING ct_missing TYPE string_table cv_error TYPE string.` )
      ( `  DATA li_repo     TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lt_files    TYPE zif_abapgit_git_definitions=>ty_files_tt.` )
      ( `  DATA ls_file     TYPE zif_abapgit_git_definitions=>ty_file.` )
      ( `  DATA ls_settings TYPE zif_abapgit_persistence=>ty_repo-local_settings.` )
      ( `  DATA lt_parts    TYPE string_table.` )
      ( `  DATA lv_part     TYPE string.` )
      ( `  DATA lv_path     TYPE string.` )
      ( `  DATA lv_pattern  TYPE string.` )
      ( `  DATA lv_len      TYPE i.` )
      ( `  DATA lv_off      TYPE i.` )
      ( `  DATA lv_year     TYPE string.` )
      ( `  DATA lv_sep      TYPE string.` )
      ( `  DATA lv_need     TYPE i.` )
      ( `  DATA lx_error    TYPE REF TO zcx_abapgit_exception.` )
      ( `  CLEAR ct_missing.` )
      ( `  PERFORM get_repo USING iv_package iv_user iv_token CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      lt_files = li_repo->get_files_remote( ).` )
      ( `      ls_settings = li_repo->get_local_settings( ).` )
      ( `      LOOP AT lt_files INTO ls_file.` )
      ( `        SPLIT ls_file-path AT '/' INTO TABLE lt_parts.` )
      ( `        CLEAR lv_path.` )
      ( `        LOOP AT lt_parts INTO lv_part.` )
      ( `          IF lv_part IS INITIAL.` )
      ( `            CONTINUE.` )
      ( `          ENDIF.` )
      ( `          CONCATENATE lv_path '/' lv_part INTO lv_path.` )
      ( `          lv_len = strlen( lv_part ).` )
      ( `          IF lv_len <= 5.` )
      ( `            CONTINUE.` )
      ( `          ENDIF.` )
      ( `          lv_off = lv_len - 4.` )
      ( `          lv_year = lv_part+lv_off(4).` )
      ( `          lv_off = lv_len - 5.` )
      ( `          lv_sep = lv_part+lv_off(1).` )
      ( `          IF lv_sep <> '_' OR lv_year CN '0123456789'.` )
      ( `            CONTINUE.` )
      ( `          ENDIF.` )
      ( `          CASE lv_year.` )
      ( `            WHEN '2020'. lv_need = 755.` )
      ( `            WHEN '2021'. lv_need = 756.` )
      ( `            WHEN '2022'. lv_need = 757.` )
      ( `            WHEN '2023'. lv_need = 758.` )
      ( `            WHEN OTHERS. lv_need = 816.` )
      ( `          ENDCASE.` )
      ( `          IF lv_need > iv_release.` )
      ( `            CONCATENATE lv_path '/*' INTO lv_pattern.` )
      ( `            READ TABLE ls_settings-exclude_remote_paths WITH KEY table_line = lv_pattern TRANSPORTING NO FIELDS.` )
      ( `            IF sy-subrc <> 0.` )
      ( `              APPEND lv_pattern TO ls_settings-exclude_remote_paths.` )
      ( `              APPEND lv_pattern TO ct_missing.` )
      ( `            ENDIF.` )
      ( `            EXIT.` )
      ( `          ENDIF.` )
      ( `        ENDLOOP.` )
      ( `      ENDLOOP.` )
      ( `      IF iv_apply = abap_true AND ct_missing IS NOT INITIAL.` )
      ( `        li_repo->set_local_settings( ls_settings ).` )
      ( `        COMMIT WORK.` )
      ( `      ENDIF.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM repo_delete USING iv_package TYPE devclass CHANGING cv_error TYPE string.` )
      ( `  DATA li_repo  TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lv_empty TYPE string.` )
      ( `  DATA lx_error TYPE REF TO zcx_abapgit_exception.` )
      ( `  PERFORM get_repo USING iv_package lv_empty lv_empty CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      zcl_abapgit_repo_srv=>get_instance( )->delete( li_repo ).` )
      ( `      COMMIT WORK.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` ) ).

    GENERATE SUBROUTINE POOL lt_code NAME mv_pool MESSAGE lv_message LINE lv_line.
    IF sy-subrc <> 0.
      mv_pool_error = |abapGit API not usable (generated line { lv_line }): { lv_message }|.
      CLEAR mv_pool.
    ENDIF.
    r = mv_pool.
  ENDMETHOD.


  METHOD find_repositories.
    " Prio 2 - one step per repository in catalog order; a step waits while a step it depends on
    " has an open action or an error (tools are decoupled: nothing waits for them)
    DATA lt_open TYPE string_table.

    CHECK repo_selected( ) = abap_true.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      add( i_prio = 2 i_kind = c_install i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = mv_pool_error ).
      RETURN.
    ENDIF.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).

    LOOP AT repo_catalog( ) INTO DATA(ls_repo) WHERE selected = abap_true.
      DATA(lv_name) = CONV sobj_name( ls_repo-package ).
      DATA(lv_waits_for) = ``.
      LOOP AT ls_repo-depends INTO DATA(lv_depends).
        IF line_exists( lt_open[ table_line = lv_depends ] ).
          lv_waits_for = |{ lv_waits_for }{ COND string( WHEN lv_waits_for IS NOT INITIAL THEN `, ` ) }{ lv_depends }|.
        ENDIF.
      ENDLOOP.
      IF lv_waits_for IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_WAITING' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name } waits for { lv_waits_for }: install that first, then run again| ).
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.

      DATA(lv_found)  = abap_false.
      DATA(lv_url)    = ``.
      DATA(lv_branch) = ``.
      DATA(lv_error)  = ``.
      PERFORM repo_info IN PROGRAM (lv_pool) USING ls_repo-package
                                             CHANGING lv_found lv_url lv_branch lv_error.
      IF lv_error IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: { lv_error }| ).
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.
      IF lv_found = abap_false.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_MISSING' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: no abapGit repository for { ls_repo-package } ({ ls_repo-url })|
             i_action = 'Register repository' ).
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.
      IF to_lower( lv_url ) NS to_lower( ls_repo-url ).
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_URL' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name } is connected to { lv_url } ({ lv_branch }), expected { ls_repo-url }| ).
      ENDIF.

      " packages for a newer release: exclude their folders locally before anything is pulled
      DATA(lt_release) = release_packages( ls_repo-package ).
      IF lt_release IS NOT INITIAL.
        DATA(lt_missing) = VALUE string_table( ).
        PERFORM repo_exclude IN PROGRAM (lv_pool) USING ls_repo-package lt_release abap_false
                                                  CHANGING lt_missing lv_error.
        IF lv_error IS NOT INITIAL.
          add( i_prio = 2 i_kind = c_install i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = lv_name
               i_info = |{ ls_repo-name }: { lv_error }| ).
          APPEND ls_repo-name TO lt_open.
          CONTINUE.
        ENDIF.
        IF lt_missing IS NOT INITIAL.
          add( i_prio = 2 i_kind = c_install i_category = 'REPO_RELEASE' i_object = 'DEVC' i_name = lv_name
               i_info = |{ ls_repo-name }: { concat_lines_of( table = lt_release sep = `, ` ) } need(s) a newer | &&
                        |release than SAP_BASIS { system_release( ) } - exclude { concat_lines_of( table = lt_missing sep = `, ` ) }|
               i_action = 'Exclude locally (abapGit)' ).
          APPEND ls_repo-name TO lt_open.
          CONTINUE.
        ENDIF.
      ENDIF.

      " one request per pull: all recording packages must fit P_TRKORR (no popup, no dump)
      DATA(lv_mix) = transport_mix( ls_repo-package ).
      IF lv_mix IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_category = 'TRANSPORT_MIX' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: { lv_mix } - no pull; align the transport layer of templates | &&
                      |{ p_tplac }/{ p_tplnac } (PKG_ATTR) or choose another request| ).
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.

      DATA(lv_count) = 0.
      DATA(lv_i18n)  = 0.
      PERFORM repo_changes IN PROGRAM (lv_pool) USING ls_repo-package lv_user lv_token
                                                CHANGING lv_count lv_i18n lv_error.
      IF lv_error IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: { lv_error }{ COND string( WHEN lv_token IS INITIAL
                                                                THEN ` - private repository? Create it once in abapGit ` &&
                                                                     `with login, then run the kit again` ) }| ).
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.
      IF lv_count > 0.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_PULL' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: { lv_count } object(s) differ from GitHub ({ lv_branch })|
             i_action = 'Pull (yes to all)' ).
        APPEND ls_repo-name TO lt_open.
      ENDIF.
      " translation files only (.i18n.*): abapGit cannot import all of them on every release, a pull
      " does not change them - hint, translate in the system if needed (tools: ZPRC_TRANSLATE_DE)
      IF lv_i18n > 0.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_I18N' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: { lv_i18n } translation file(s) differ from GitHub - not importable here, | &&
                      |harmless for the function (texts in the original language)| ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD inactive_objects.
    " inactive objects whose object directory entry is in the installation tree
    " - without packages of a newer release (they cannot be activated here)
    DATA lr_tree TYPE RANGE OF devclass.
    DATA(lt_skip) = release_tree( ).
    lr_tree = VALUE #( FOR lv_pack IN root_tree( ) WHERE ( table_line IS NOT INITIAL )
                       ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    LOOP AT lt_skip INTO DATA(lv_skip).
      DELETE lr_tree WHERE low = lv_skip.
    ENDLOOP.
    CHECK lr_tree IS NOT INITIAL.
    IF i_stale = abap_false.
      SELECT w~* FROM dwinactiv AS w
        INNER JOIN tadir AS t ON t~object = w~object AND t~obj_name = w~obj_name
        WHERE t~pgmid = 'R3TR' AND t~devclass IN @lr_tree
        INTO CORRESPONDING FIELDS OF TABLE @rt.
    ENDIF.

    " sub-objects without an own directory entry (e.g. REPS of a function group or of an
    " include): main object via the standard mapping LIMU -> R3TR (TR_CHECK_TYPE).
    " A source (REPS) without inactive version is a stale worklist entry (seen after abapGit
    " pulls on 2023): activation fails on it, removing it from the worklist is the repair
    DATA lt_sub TYPE tt_inactive.
    SELECT w~* FROM dwinactiv AS w
      WHERE NOT EXISTS ( SELECT obj_name FROM tadir
                           WHERE pgmid = 'R3TR' AND object = w~object AND obj_name = w~obj_name )
      INTO CORRESPONDING FIELDS OF TABLE @lt_sub.
    LOOP AT lt_sub INTO DATA(ls_sub).
      DATA ls_e071 TYPE e071.
      DATA ls_main TYPE tadir.
      CLEAR ls_main.
      ls_e071 = VALUE #( pgmid = 'LIMU' object = ls_sub-object obj_name = ls_sub-obj_name ).
      CALL FUNCTION 'TR_CHECK_TYPE'
        EXPORTING wi_e071  = ls_e071
        IMPORTING we_tadir = ls_main.
      CHECK ls_main-obj_name IS NOT INITIAL.
      SELECT SINGLE devclass FROM tadir
        WHERE pgmid = 'R3TR' AND object = @ls_main-object AND obj_name = @ls_main-obj_name
        INTO @DATA(lv_main_devclass).
      CHECK sy-subrc = 0 AND lv_main_devclass IN lr_tree.
      DATA(lv_stale) = abap_false.
      IF ls_sub-object = 'REPS'.
        SELECT SINGLE @abap_true FROM reposrc
          WHERE progname = @ls_sub-obj_name AND r3state = 'I'
          INTO @DATA(lv_has_inactive).
        lv_stale = xsdbool( sy-subrc <> 0 ).
        CLEAR lv_has_inactive.
      ENDIF.
      IF lv_stale = i_stale.
        APPEND ls_sub TO rt.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_inactive.
    " content of packages for a newer release (pulled before the exclusion, or by hand): one row
    " per release package, deleted together so that abapGit can sort the dependencies
    LOOP AT release_packages( p_all ) INTO DATA(lv_release).
      DATA(lt_content) = release_content( CONV #( lv_release ) ).
      CHECK lt_content IS NOT INITIAL.
      DATA(lv_names) = ``.
      LOOP AT lt_content INTO DATA(lv_entry) TO 6.
        SPLIT lv_entry AT '|' INTO DATA(lv_type) DATA(lv_obj) DATA(lv_dummy).
        lv_names = |{ lv_names } { lv_type } { lv_obj }|.
      ENDLOOP.
      add( i_prio = 2 i_kind = c_install i_category = 'RELEASE_OBJ' i_object = 'DEVC'
           i_name = CONV #( lv_release ) i_devclass = CONV #( lv_release )
           i_info = |{ lines( lt_content ) } object(s) for SAP_BASIS { required_release( CONV #( lv_release ) ) }| &&
                    | or higher (system { system_release( ) }):{ lv_names }| &&
                    COND string( WHEN lines( lt_content ) > 6 THEN ` ...` )
           i_action = 'Delete content (abapGit)' ).
    ENDLOOP.

    " stale worklist entries first: they are no inactive objects, but every activation stops on them
    LOOP AT inactive_objects( i_stale = abap_true ) INTO DATA(ls_stale).
      add( i_prio = 2 i_kind = c_install i_category = 'WORKLIST' i_object = ls_stale-object
           i_name = CONV #( ls_stale-obj_name )
           i_info = `In the inactive worklist, but there is no inactive version: every mass activation stumbles over it`
           i_action = 'Remove from worklist' ).
    ENDLOOP.

    DATA(lt_inactive) = inactive_objects( ).
    CHECK lt_inactive IS NOT INITIAL.
    DATA(lv_list) = ``.
    LOOP AT lt_inactive INTO DATA(ls_object) TO 5.
      lv_list = |{ lv_list } { ls_object-object } { ls_object-obj_name }|.
    ENDLOOP.
    add( i_prio = 2 i_kind = c_install i_category = 'INACTIVE' i_object = 'DEVC' i_name = CONV #( p_all )
         i_info = |{ lines( lt_inactive ) } inactive object(s) below the root:{ lv_list }|
               && COND string( WHEN lines( lt_inactive ) > 5 THEN ` ...` )
         i_action = 'Activate (mass, loop)' ).
  ENDMETHOD.


  METHOD register_repo.
    DATA(lt_catalog) = repo_catalog( ).
    READ TABLE lt_catalog INTO DATA(ls_repo) WITH KEY package = CONV devclass( i_name ).
    IF sy-subrc <> 0.
      r = `ERROR: not in the repository catalog`.
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |Register { ls_repo-url } for { ls_repo-package } (branch main, folder logic FULL, language version any)|.
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = |ERROR: { mv_pool_error }|.
      RETURN.
    ENDIF.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).
    DATA(lv_error) = ``.
    PERFORM repo_register IN PROGRAM (lv_pool) USING ls_repo-package ls_repo-url lv_user lv_token
                                               CHANGING lv_error.
    r = COND #( WHEN lv_error IS INITIAL THEN `Registered in abapGit` ELSE |ERROR: { lv_error }| ).
  ENDMETHOD.


  METHOD pull_repo.
    DATA lt_messages TYPE string_table.
    DATA lv_status   TYPE sy-msgty.

    DATA(lt_catalog) = repo_catalog( ).
    READ TABLE lt_catalog INTO DATA(ls_repo) WITH KEY package = CONV devclass( i_name ).
    IF sy-subrc <> 0.
      r = `ERROR: not in the repository catalog`.
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |Pull { ls_repo-name }: overwrite yes, data loss no, activation without popup|
       && COND string( WHEN p_trkorr IS NOT INITIAL THEN |, request { p_trkorr }| ).
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = |ERROR: { mv_pool_error }|.
      RETURN.
    ENDIF.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).
    DATA(lv_error) = ``.
    PERFORM repo_pull IN PROGRAM (lv_pool) USING ls_repo-package p_trkorr lv_user lv_token
                                           CHANGING lt_messages lv_status lv_error.

    " every warning and error of the pull as its own row (once): material to improve the kit.
    " Known harmless: abapGit cannot import translations of package texts (name > 30 characters
    " in the translation key) - one summary row
    DATA lt_seen TYPE string_table.
    DATA(lv_harmless) = 0.
    DATA(lv_errors)   = 0.
    LOOP AT lt_messages INTO DATA(lv_message).
      IF lv_message CS 'exceeds ABAP 30-characters' OR lv_message CS 'Import of translations for'.
        lv_harmless += 1.
        CONTINUE.
      ENDIF.
      IF lv_message CP 'E *' OR lv_message CP 'A *'.
        lv_errors += 1.
      ENDIF.
      " a subpackage abapGit cannot create without change recording: the kit creates it (PKG_RECORD)
      " (?-x): ABAP runs PCRE in extended mode, blanks in the pattern would be ignored
      FIND PCRE `(?-x)Change recording must be activated for package (\S+)` IN lv_message SUBMATCHES DATA(lv_rec_pkg).
      IF sy-subrc = 0 AND NOT line_exists( mt_record_pkgs[ table_line = |{ lv_rec_pkg }\|{ ls_repo-package }| ] ).
        APPEND |{ lv_rec_pkg }\|{ ls_repo-package }| TO mt_record_pkgs.
      ENDIF.
      CHECK NOT line_exists( lt_seen[ table_line = lv_message ] ).
      APPEND lv_message TO lt_seen.
      add( i_prio = 2 i_kind = c_install i_category = 'PULL_LOG' i_object = 'DEVC' i_name = i_name
           i_info = lv_message ).
    ENDLOOP.
    IF lv_harmless > 0.
      add( i_prio = 2 i_kind = c_install i_category = 'PULL_LOG' i_object = 'DEVC' i_name = i_name
           i_info = |{ lv_harmless } message(s) on translations of package texts ignored (known abapGit limit, harmless)| ).
    ENDIF.
    r = COND #( WHEN lv_error IS NOT INITIAL THEN |ERROR: { lv_error }|
                WHEN lv_status = 'E' AND lv_errors > 0
                                             THEN |ERROR: pulled with errors ({ lv_errors } error(s), see PULL_LOG)|
                WHEN lv_status = 'E'         THEN |Pulled (only known harmless translation messages)|
                ELSE |Pulled (status { lv_status }, { lines( lt_messages ) } warning(s), see PULL_LOG)| ).
  ENDMETHOD.


  METHOD exclude_release.
    " local abapGit setting exclude_remote_paths: the folders of packages for a newer release are
    " neither pulled nor treated as local objects to delete (the repository stays unchanged)
    DATA lt_missing TYPE string_table.
    DATA(lt_release) = release_packages( CONV #( i_name ) ).
    IF lt_release IS INITIAL.
      r = `Nothing to exclude`.
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = |ERROR: { mv_pool_error }|.
      RETURN.
    ENDIF.
    DATA(lv_error)   = ``.
    DATA(lv_package) = CONV devclass( i_name ).
    DATA(lv_apply)   = xsdbool( i_test = abap_false ).
    PERFORM repo_exclude IN PROGRAM (lv_pool) USING lv_package lt_release lv_apply
                                              CHANGING lt_missing lv_error.
    r = COND #( WHEN lv_error IS NOT INITIAL THEN |ERROR: { lv_error }|
                WHEN i_test = abap_true      THEN |Exclude { concat_lines_of( table = lt_missing sep = `, ` ) }|
                ELSE |Excluded { concat_lines_of( table = lt_missing sep = `, ` ) }| ).
  ENDMETHOD.


  METHOD exclude_release_remote.
    " before the first pull the packages for a newer release do not exist locally: the folders
    " are found in the remote file list (name suffix _YYYY) and excluded in the local abapGit
    " settings (not transported, the repository is unchanged)
    DATA lt_missing TYPE string_table.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = |ERROR: { mv_pool_error }|.
      RETURN.
    ENDIF.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).
    DATA(lv_package) = CONV devclass( i_name ).
    DATA(lv_release) = system_release( ).
    DATA(lv_apply)   = xsdbool( i_test = abap_false ).
    DATA(lv_error)   = ``.
    PERFORM repo_exclude_remote IN PROGRAM (lv_pool) USING lv_package lv_user lv_token lv_release lv_apply
                                                    CHANGING lt_missing lv_error.
    r = COND #( WHEN lv_error IS NOT INITIAL THEN |ERROR: { lv_error }|
                WHEN lt_missing IS INITIAL   THEN `Nothing to exclude (remote)`
                ELSE |Excluded before the first pull: { concat_lines_of( table = lt_missing sep = `, ` ) }| ).
  ENDMETHOD.


  METHOD release_content.
    " all objects (except packages) in the package and its subpackages: "TYPE|NAME|PACKAGE".
    " Deletion flag set = already deleted in an open request (TADIR goes with the release)
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pack IN subtree( i_package ) ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    SELECT object, obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND object <> 'DEVC' AND devclass IN @lr_tree AND delflag = @space
      ORDER BY object, obj_name
      INTO TABLE @DATA(lt_tadir).
    rt = VALUE #( FOR ls_tadir IN lt_tadir ( |{ ls_tadir-object }\|{ ls_tadir-obj_name }\|{ ls_tadir-devclass }| ) ).
  ENDMETHOD.


  METHOD delete_release_content.
    " objects for a newer release cannot work here (syntax of that release): delete them with the
    " abapGit API - it sorts the dependencies (projection before BO, BDEF before class, DDLS order)
    " and deletes active and inactive versions; the package stays (folder excluded locally)
    DATA lt_messages TYPE string_table.
    DATA(lt_content) = release_content( CONV #( i_name ) ).
    IF lt_content IS INITIAL.
      r = `Nothing to delete`.
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |Delete { lines( lt_content ) } object(s) via abapGit{ COND string( WHEN p_trkorr IS NOT INITIAL
                                                                         THEN |, request { p_trkorr }| ) }|.
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = |ERROR: { mv_pool_error }|.
      RETURN.
    ENDIF.
    DATA(lv_error) = ``.
    " abapGit may remove an object and fail afterwards (BDEF on 758: "... does not exist"), and an
    " object may only go once another one is gone (behavior pool after its BDEF): drop directory
    " entries without object and repeat with the rest while the number decreases (max. 3 passes)
    DATA(lv_ghosts) = 0.
    DATA(lv_pass)   = 0.
    WHILE lt_content IS NOT INITIAL AND lv_pass < 3.
      lv_pass += 1.
      DATA(lv_before) = lines( lt_content ).
      CLEAR lv_error.
      PERFORM objects_delete IN PROGRAM (lv_pool) USING lt_content p_trkorr
                                                  CHANGING lt_messages lv_error.
      lv_ghosts += remove_ghosts( CONV #( i_name ) ).
      lt_content = release_content( CONV #( i_name ) ).
      IF lines( lt_content ) >= lv_before.
        EXIT.   " no progress
      ENDIF.
    ENDWHILE.

    SORT lt_messages.
    DELETE ADJACENT DUPLICATES FROM lt_messages.
    LOOP AT lt_messages INTO DATA(lv_message).
      add( i_prio = 2 i_kind = c_install i_category = 'PULL_LOG' i_object = 'DEVC' i_name = i_name
           i_info = lv_message ).
    ENDLOOP.
    DATA(lv_left) = lines( release_content( CONV #( i_name ) ) ).
    " decisive is what is left, not abapGit's message about an object that is gone anyway
    r = COND #( WHEN lv_left > 0 THEN |ERROR: { lv_left } object(s) left, { lv_error } (see PULL_LOG)|
                ELSE |All objects deleted in { lv_pass } pass(es), deletion recorded in | &&
                     |{ COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }| &&
                     COND string( WHEN lv_ghosts > 0 THEN |, { lv_ghosts } left-over directory entr(y/ies) removed| ) ).
  ENDMETHOD.


  METHOD remove_ghosts.
    " directory entries (TADIR, worklist) in the package tree whose object no longer exists
    DATA(lt_primary) = primary_tables( ).
    LOOP AT release_content( i_package ) INTO DATA(lv_entry).
      SPLIT lv_entry AT '|' INTO DATA(lv_object) DATA(lv_name) DATA(lv_dummy).
      IF lv_object = 'APIS'.
        " API release state: name = object name + type; a ghost when that object is gone
        " (abapGit deletes the object first, then fails on its release state)
        SPLIT condense( lv_name ) AT space INTO DATA(lv_api_name) DATA(lv_api_type).
        SELECT SINGLE @abap_true FROM tadir
          WHERE pgmid = 'R3TR' AND object = @lv_api_type AND obj_name = @lv_api_name AND delflag = @space
          INTO @DATA(lv_api_alive).
        CHECK sy-subrc <> 0.
        CLEAR lv_api_alive.
      ELSE.
        READ TABLE lt_primary INTO DATA(ls_primary) WITH KEY object = CONV trobjtype( lv_object ).
        CHECK sy-subrc = 0.
        CHECK object_exists( i_object = CONV #( lv_object ) i_name = CONV #( lv_name )
                             i_table  = ls_primary-table  i_field = ls_primary-field ) = abap_false.
      ENDIF.
      delete_worklist( i_object = CONV #( lv_object ) i_name = CONV #( lv_name ) i_test = abap_false ).
      " not in an open request: delete the entry via the official API (TR_TADIR_INTERFACE)
      SELECT SINGLE e~trkorr FROM e071 AS e INNER JOIN e070 AS h ON h~trkorr = e~trkorr
        WHERE e~pgmid = 'R3TR' AND e~object = @lv_object AND e~obj_name = @lv_name
          AND h~trstatus IN ('D','L')
        INTO @DATA(lv_open).
      IF sy-subrc <> 0.
        delete_tadir( i_object = CONV #( lv_object ) i_name = CONV #( lv_name ) i_test = abap_false ).
        IF tadir_exists( i_object = CONV #( lv_object ) i_name = CONV #( lv_name ) ) = abap_false.
          r += 1.     " checked, not just sy-subrc
          CONTINUE.
        ENDIF.
      ENDIF.
      " in an open request TR_TADIR_INTERFACE refuses ("object is locked") and ignores IV_DELFLAG;
      " a release state whose object is gone is refused as well. There is no API for this: only
      " within a critical repair with go the entry is changed directly, the way CTS does it -
      " deletion flag (the request carries the deletion), release state entry removed
      CHECK mv_critical = abap_true.
      IF lv_object = 'APIS'.
        DELETE FROM tadir WHERE pgmid = 'R3TR' AND object = 'APIS' AND obj_name = @lv_name.
      ELSE.
        UPDATE tadir SET delflag = 'X'
          WHERE pgmid = 'R3TR' AND object = @lv_object AND obj_name = @lv_name.
      ENDIF.
      IF sy-subrc = 0.
        r += 1.
      ENDIF.
    ENDLOOP.
    COMMIT WORK.
  ENDMETHOD.


  METHOD record_objects.
    " record objects of recording packages in P_TRKORR when no open request holds them yet
    DATA lv_count TYPE i.
    CHECK p_trkorr IS NOT INITIAL.
    LOOP AT it_objects INTO DATA(ls_object).
      SELECT SINGLE devclass FROM tadir
        WHERE pgmid = 'R3TR' AND object = @ls_object-object AND obj_name = @ls_object-obj_name
        INTO @DATA(lv_devclass).
      CHECK sy-subrc = 0.
      SELECT SINGLE korrflag FROM tdevc WHERE devclass = @lv_devclass INTO @DATA(lv_korrflag).
      CHECK sy-subrc = 0 AND lv_korrflag IS NOT INITIAL.
      SELECT SINGLE e~trkorr FROM e071 AS e INNER JOIN e070 AS h ON h~trkorr = e~trkorr
        WHERE e~pgmid = 'R3TR' AND e~object = @ls_object-object AND e~obj_name = @ls_object-obj_name
          AND h~trstatus IN ('D','L')
        INTO @DATA(lv_open).
      CHECK sy-subrc <> 0.
      CALL FUNCTION 'RS_CORR_INSERT'
        EXPORTING
          object                   = ls_object-obj_name
          object_class             = ls_object-object
          global_lock              = abap_true
          devclass                 = lv_devclass
          korrnum                  = p_trkorr
          use_korrnum_immediatedly = abap_true
          suppress_dialog          = abap_true
        EXCEPTIONS
          OTHERS                   = 1.
      IF sy-subrc = 0.
        lv_count += 1.
      ENDIF.
    ENDLOOP.
    IF lv_count > 0.
      COMMIT WORK.
      r = |{ lv_count } object(s) recorded in { p_trkorr }; |.
    ENDIF.
  ENDMETHOD.


  METHOD activate_inactive.
    " mass activation of everything inactive below the root in up to 5 passes, as long as the
    " number decreases (solves order problems, e.g. CDS views with virtual elements whose class
    " uses CDS types)
    DATA(lt_objects) = inactive_objects( ).
    DATA(lv_before) = lines( lt_objects ).
    IF i_test = abap_true.
      r = |{ lv_before } object(s): record in { COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }| &&
          |, mass activation in up to 5 passes while the number decreases|.
      RETURN.
    ENDIF.

    " objects of recording packages that are in no open request (e.g. the request of a failed pull
    " was deleted): record them in P_TRKORR, otherwise the activation stops
    DATA(lv_recorded) = record_objects( lt_objects ).

    DATA(lv_count) = lv_before.
    DATA(lv_pass) = 0.
    WHILE lv_count > 0 AND lv_pass < 5.
      lv_pass += 1.
      CALL FUNCTION 'RS_WORKING_OBJECTS_ACTIVATE'
        EXPORTING
          activate_ddic_objects = abap_true
          with_popup            = abap_false
          ui_decoupled          = abap_true
        TABLES
          objects               = lt_objects
        EXCEPTIONS
          OTHERS                = 1.
      COMMIT WORK.
      lt_objects = inactive_objects( ).
      IF lines( lt_objects ) >= lv_count.
        lv_count = lines( lt_objects ).
        EXIT.   " no progress
      ENDIF.
      lv_count = lines( lt_objects ).
    ENDWHILE.
    r = |{ lv_recorded }{ lv_before } -> { lv_count } inactive after { lv_pass } pass(es)|
     && COND string( WHEN lv_count > 0 THEN ` - ERROR: still inactive, see ADT Activate Inactive Objects` ).
  ENDMETHOD.


  METHOD fix.
    IF cs_issue-action IS INITIAL OR cs_issue-status = c_done.
      RETURN.
    ENDIF.
    " only chosen steps run: critical ones with an explicit go (step popup, click, S_GO), safe ones
    " with P_SAFE / the step popup. The test run still shows what they would do, so the go can be
    " given on the basis of the test run and EXPLAIN
    IF i_test = abap_false AND may_execute( cs_issue-category ) = abap_false.
      cs_issue-result = COND #( WHEN is_critical( cs_issue-category ) = abap_true
                                THEN |GO NEEDED: critical - read EXPLAIN, then select it (dialog) or set S_GO { cs_issue-category }|
                                ELSE |NOT SELECTED: select the step (dialog) or set P_SAFE| ).
      cs_issue-status = c_open.
      RETURN.
    ENDIF.

    DATA(lv_result) = ``.
    mv_critical = xsdbool( i_test = abap_false AND is_critical( cs_issue-category ) = abap_true ).
    CASE cs_issue-category.
      WHEN 'PKG_MISSING'.
        lv_result = create_package( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'PKG_ATTR'.
        lv_result = copy_package_attributes( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'MANUAL_CONTENT'.
        lv_result = move_object( i_object = cs_issue-object
                                 i_name   = cs_issue-obj_name
                                 i_target = COND #( WHEN is_standard( cs_issue-devclass ) = abap_true
                                                    THEN p_mannac ELSE p_man )
                                 i_test   = i_test ).
        IF i_test = abap_false AND lv_result NS 'ERROR'.
          lv_result = |{ lv_result } / { record_object( i_object = cs_issue-object i_name = cs_issue-obj_name ) }|.
        ENDIF.
      WHEN 'REPO_MISSING'.
        lv_result = register_repo( i_name = cs_issue-obj_name i_test = i_test ).
        " folders for a newer release: excluded right away from the remote file list, before the
        " first pull (the local packages do not exist yet)
        IF lv_result NS 'ERROR' AND i_test = abap_false.
          lv_result = |{ lv_result } / { exclude_release_remote( i_name = cs_issue-obj_name i_test = i_test ) }|.
        ENDIF.
      WHEN 'TADIR_DELFLAG'.
        lv_result = clear_deletion_flag( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'REPO_RELEASE'.
        lv_result = exclude_release( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'RELEASE_OBJ'.
        lv_result = delete_release_content( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'REPO_PULL'.
        lv_result = pull_repo( i_name = cs_issue-obj_name i_test = i_test ).
        mv_gw_cache = xsdbool( mv_gw_cache = abap_true OR i_test = abap_false ).
      WHEN 'INACTIVE'.
        lv_result = activate_inactive( i_test ).
      WHEN 'UNINST_OBJ'.
        lv_result = purge_repo( i_name = cs_issue-obj_name i_test = i_test ).
        mv_gw_cache = xsdbool( mv_gw_cache = abap_true OR i_test = abap_false ).
      WHEN 'UNINST_PKG'.
        lv_result = delete_packages( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'UNINST_REPO'.
        lv_result = unregister_repo( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'PKG_RECORD'.
        lv_result = create_record_package( i_name = cs_issue-obj_name i_repo = cs_issue-devclass i_test = i_test ).
      WHEN 'TADIR_STALE'.
        lv_result = delete_tadir( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'ORPHAN_TADIR'.
        lv_result = delete_worklist( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test )
                 && ` / ` && delete_tadir( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'DRAFT_NOTADIR'.
        lv_result = delete_object_tables( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'NO_PACKAGE'.
        lv_result = move_package( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'LANG_DASH'.
        lv_result = set_language_version( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'WORKLIST'.
        lv_result = delete_worklist( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'LP_CATALOG'.
        lv_result = create_catalog( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'LP_APP'.
        lv_result = create_lp_app( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'SU24_MISSING'.
        lv_result = create_su24( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'UNINST_LP'.
        lv_result = delete_lp( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'BASIS_ROLE'.
        lv_result = create_role( i_test ).
      WHEN 'BASIS_USER'.
        lv_result = assign_role( i_test ).
      WHEN 'BASIS_BCAT'.
        lv_result = fill_bcat( i_test ).
      WHEN 'G4BA_NOHASH'.
        lv_result = delete_object_tables( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test )
                 && ` / ` && delete_tadir( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'SRVB_NO_G4BA' OR 'TO_WORKLIST'.
        lv_result = insert_worklist( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN OTHERS.
        " never report "done" for a category without a repair (e.g. a name longer than the field)
        lv_result = |ERROR: no repair implemented for category { cs_issue-category }|.
    ENDCASE.

    CLEAR mv_critical.
    cs_issue-result = lv_result.
    IF lv_result CS 'ERROR'.
      cs_issue-status = c_open.
    ELSEIF i_test = abap_false.
      cs_issue-status = c_done.
    ELSE.
      cs_issue-status = c_tested.
    ENDIF.
  ENDMETHOD.


  METHOD find_user_mail.
    " ABAP-PRC specific (hint only, harmless for other projects): run and error mails go to the
    " creator of the run (the job user); without a mail address the notification step fails
    " (ZPRC_NOTIFICATION/004) - checked for the user running the kit
    SELECT SINGLE a~smtp_addr FROM usr21 AS u
      INNER JOIN adr6 AS a ON a~addrnumber = u~addrnumber AND a~persnumber = u~persnumber
      WHERE u~bname = @sy-uname AND a~smtp_addr <> @space
      INTO @DATA(lv_mail).
    IF sy-subrc <> 0.
      add( i_prio = 3 i_kind = c_follow i_category = 'USER_NO_MAIL' i_object = 'USER' i_name = CONV #( sy-uname )
           i_info = |User { sy-uname } has no mail address (SU01): run and error mails of ABAP-PRC fail | &&
                    |(ZPRC_NOTIFICATION/004); maintain it for every user that schedules PRC jobs| ).
    ENDIF.
    CLEAR lv_mail.
  ENDMETHOD.


  METHOD detect_uninstall.
    " Uninstall (P_UNINST): repositories in reverse order of the installation descriptor (ABAP-PRC:
    " tests, demos, core, tools). A repository waits while repositories that depend on it are
    " installed. One step per repository and round: content (abapGit purge: objects, packages,
    " registration) -> left-over packages -> left-over registration. With all repositories also the
    " rest of the root tree (manual content); the empty root package stays for a new installation.
    DATA lt_waiting TYPE string_table.

    IF repo_selected( ) = abap_false.
      add( i_prio = 0 i_kind = c_uninst i_category = 'UNINST_NONE' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = `Uninstall: select the repositories to remove (S_REPO, empty = all)` ).
      RETURN.
    ENDIF.
    IF abapgit_installed( ) = abap_false OR git_pool( ) IS INITIAL.
      add( i_prio = 0 i_kind = c_uninst i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = COND #( WHEN mv_pool_error IS NOT INITIAL THEN mv_pool_error
                            ELSE `abapGit developer version missing (github.com/abapGit/abapGit)` ) ).
      RETURN.
    ENDIF.

    find_foreign_locks( ).
    " all deployment descriptors before anything is deleted (the purge removes their implementations)
    read_descriptors( ).
    add_content_findings( c_uninst ).

    DATA(lt_catalog) = repo_catalog( ).
    SORT lt_catalog BY step DESCENDING.
    " the first repository of the catalog (tools: the findings table of the kit) goes last, so a
    " run keeps its log while the others are removed
    DATA(lv_first_step) = COND i( WHEN lt_catalog IS NOT INITIAL THEN lt_catalog[ lines( lt_catalog ) ]-step ).
    DATA(lv_others)     = abap_false.
    LOOP AT lt_catalog INTO DATA(ls_repo).
      DATA(lv_name)       = CONV sobj_name( ls_repo-package ).
      DATA(lv_registered) = repo_registered( ls_repo-package ).
      DATA(lv_exists)     = package_exists( ls_repo-package ).
      CHECK lv_registered = abap_true OR lv_exists = abap_true.

      IF ls_repo-selected = abap_false.
        IF ls_repo-depends IS NOT INITIAL.
          APPEND LINES OF ls_repo-depends TO lt_waiting.
          add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_KEPT' i_object = 'DEVC' i_name = lv_name
               i_info = |{ ls_repo-name } stay installed, so { concat_lines_of( table = ls_repo-depends sep = `, ` ) } | &&
                        |stays as well (it is used)| ).
        ENDIF.
        CONTINUE.
      ENDIF.
      IF ls_repo-step <> lv_first_step.
        lv_others = abap_true.
      ELSEIF lv_others = abap_true.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_WAITING' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name } waits: uninstalled last (the kit's findings table is in it)| ).
        CONTINUE.
      ENDIF.
      IF line_exists( lt_waiting[ table_line = ls_repo-name ] ).
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_WAITING' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name } waits: the repositories that use it are uninstalled first| ).
        CONTINUE.
      ENDIF.

      " launchpad content (and the kit's role) first: the class that defines it goes with the purge
      DATA(lv_launchpad) = COND string( WHEN lv_exists = abap_true THEN lp_leftovers( ls_repo-package ) ).
      IF lv_launchpad IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_LP' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: { lv_launchpad } - deleted before the repository|
             i_action = 'Delete launchpad content (API)' ).
        content_of( EXPORTING i_root = ls_repo-package IMPORTING es_content = DATA(ls_lp_content) ).
        LOOP AT ls_lp_content-catalogs INTO DATA(ls_lp_catalog).
          DATA(lv_lp_refs) = catalog_references( i_catalog = ls_lp_catalog-id i_broken = abap_false ).
          IF lv_lp_refs IS NOT INITIAL.
            add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_LP_REF' i_object = 'UIAC'
                 i_name = CONV #( ls_lp_catalog-id )
                 i_info = |Used by business catalog(s) { lv_lp_refs }: they show nothing for these apps until | &&
                          |ABAP-PRC is installed again (same app IDs, references work again)| ).
          ENDIF.
        ENDLOOP.
        APPEND LINES OF ls_repo-depends TO lt_waiting.
        CONTINUE.
      ENDIF.
      DATA(lv_objects)  = COND i( WHEN lv_exists = abap_true THEN lines( release_content( ls_repo-package ) ) ).
      DATA(lv_packages) = COND i( WHEN lv_exists = abap_true THEN lines( subtree( ls_repo-package ) ) ).
      IF lv_objects > 0 OR ( lv_registered = abap_true AND lv_packages > 0 ).
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_OBJ' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: { lv_objects } object(s) in { lv_packages } package(s) - deleted with their data|
             i_action = 'Delete content (abapGit)' ).
      ELSEIF lv_packages > 0.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_PKG' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: { lv_packages } empty package(s) left|
             i_action = 'Delete packages' ).
      ELSE.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_REPO' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: objects gone, still registered in abapGit|
             i_action = 'Unregister in abapGit' ).
      ENDIF.
      APPEND LINES OF ls_repo-depends TO lt_waiting.
    ENDLOOP.

    " rest of the root tree (manual content): only when all repositories go and are gone
    CHECK all_selected( ) = abap_true.
    LOOP AT mt_issues TRANSPORTING NO FIELDS WHERE kind = c_uninst AND action IS NOT INITIAL.
      RETURN.
    ENDLOOP.
    CHECK package_exists( p_all ) = abap_true.
    DATA(lv_root_objects)  = lines( release_content( p_all ) ).
    DATA(lv_root_packages) = lines( subtree( p_all ) ) - 1.
    IF lv_root_objects > 0.
      add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_OBJ' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Root tree: { lv_root_objects } object(s) outside the repositories (manual content)|
           i_action = 'Delete content (abapGit)' ).
    ELSEIF lv_root_packages > 0.
      add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_PKG' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Root tree: { lv_root_packages } empty package(s) left (the root package stays)|
           i_action = 'Delete packages' ).
    ENDIF.
  ENDMETHOD.


  METHOD repo_registered.
    DATA lv_found  TYPE abap_bool.
    DATA lv_url    TYPE string.
    DATA lv_branch TYPE string.
    DATA lv_error  TYPE string.
    DATA(lv_pool) = git_pool( ).
    CHECK lv_pool IS NOT INITIAL.
    PERFORM repo_info IN PROGRAM (lv_pool) USING i_package CHANGING lv_found lv_url lv_branch lv_error.
    r = lv_found.
  ENDMETHOD.


  METHOD purge_repo.
    " abapGit purge: all objects of the repository (sorted by dependencies) incl. its packages,
    " then the registration. What is left (an object that needs another one gone first) is
    " deleted with the kit's own passes; without registration (or the root tree) only the latter
    DATA lt_messages TYPE string_table.
    DATA(lv_package)    = CONV devclass( i_name ).
    DATA(lv_registered) = repo_registered( lv_package ).
    DATA(lv_before)     = lines( release_content( lv_package ) ).
    IF i_test = abap_true.
      r = |{ COND string( WHEN lv_registered = abap_true THEN `abapGit purge` ELSE `abapGit delete` ) } | &&
          |of { lv_before } object(s) and their packages| &&
          COND string( WHEN p_trkorr IS NOT INITIAL THEN |, request { p_trkorr }| ).
      RETURN.
    ENDIF.

    DATA(lv_pool)  = git_pool( ).
    DATA(lv_error) = ``.
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_tree IN subtree( lv_package ) ( sign = 'I' option = 'EQ' low = lv_tree ) ).
    " directory entries whose object is already gone (a run that stopped halfway) go first: abapGit
    " cannot delete them and stops the run (WAPA: ASSERT after CL_O2_API_APPLICATION=>LOAD)
    remove_ghosts( lv_package ).
    IF lv_registered = abap_true.
      PERFORM repo_purge IN PROGRAM (lv_pool) USING lv_package p_trkorr CHANGING lt_messages lv_error.
      SORT lt_messages.
      DELETE ADJACENT DUPLICATES FROM lt_messages.
      LOOP AT lt_messages INTO DATA(lv_message).
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_LOG' i_object = 'DEVC' i_name = i_name
             i_info = lv_message ).
      ENDLOOP.
    ENDIF.

    DATA(lv_rest) = ``.
    IF package_exists( lv_package ) = abap_true AND release_content( lv_package ) IS NOT INITIAL.
      lv_rest = delete_release_content( i_name = i_name i_test = abap_false ).
    ENDIF.
    DATA(lv_left) = COND i( WHEN package_exists( lv_package ) = abap_true
                            THEN lines( release_content( lv_package ) ) ).
    " the purge deletes the packages as well, so UNINST_PKG does not run: the TADIR entries with
    " deletion flag of the open request are removed here (the request keeps the deletion).
    " Otherwise a new installation within the same request keeps the flag on objects whose
    " handler does not reset it (AUTH, SUSO) - a transport would delete them in the follow-on system
    IF lv_left = 0 AND mv_critical = abap_true AND lr_tree IS NOT INITIAL.
      DELETE FROM tadir WHERE pgmid = 'R3TR' AND object <> 'DEVC' AND devclass IN @lr_tree AND delflag = 'X'.
      COMMIT WORK.
    ENDIF.
    " fewer objects left = progress: the next round goes on (an object may only go once another
    " one is gone, e.g. an authorization field after its authorization object); none = error
    r = COND #( WHEN lv_left >= lv_before
                THEN |ERROR: { lv_left } of { lv_before } object(s) left| &&
                     COND string( WHEN lv_error IS NOT INITIAL THEN |, { lv_error }| ) &&
                     COND string( WHEN lv_rest IS NOT INITIAL THEN |; { lv_rest }| )
                WHEN lv_left > 0
                THEN |{ lv_before } -> { lv_left } object(s), the next round goes on (see UNINST_LOG/PULL_LOG)|
                ELSE |{ lv_before } object(s) deleted| &&
                     COND string( WHEN lv_registered = abap_true THEN ` (abapGit purge)` ) &&
                     COND string( WHEN lv_rest IS NOT INITIAL THEN |; rest: { lv_rest }| ) ).
  ENDMETHOD.


  METHOD delete_packages.
    " left-over packages bottom-up (subpackages before their parent) via the abapGit API;
    " the root package itself stays (a new installation needs it)
    DATA lt_messages TYPE string_table.
    DATA(lt_tree) = subtree( CONV #( i_name ) ).
    DELETE lt_tree WHERE table_line = p_all.
    IF i_test = abap_true.
      r = |Delete { lines( lt_tree ) } package(s) bottom-up|.
      RETURN.
    ENDIF.

    " objects deleted in an open request keep their TADIR entry with deletion flag until the request
    " is released (CTS) - a package with such entries cannot be deleted. On uninstall they go; the
    " request still records the deletion
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_tree IN lt_tree ( sign = 'I' option = 'EQ' low = lv_tree ) ).
    IF lr_tree IS NOT INITIAL.
      DELETE FROM tadir WHERE pgmid = 'R3TR' AND object <> 'DEVC' AND devclass IN @lr_tree AND delflag = 'X'.
      COMMIT WORK.
    ENDIF.

    DATA(lv_pool)  = git_pool( ).
    DATA(lv_error) = ``.
    DATA(lv_index) = lines( lt_tree ).
    WHILE lv_index > 0.
      DATA(lt_list) = VALUE string_table( ( |DEVC\|{ lt_tree[ lv_index ] }\|{ lt_tree[ lv_index ] }| ) ).
      PERFORM objects_delete IN PROGRAM (lv_pool) USING lt_list p_trkorr CHANGING lt_messages lv_error.
      lv_index -= 1.
    ENDWHILE.
    SORT lt_messages.
    DELETE ADJACENT DUPLICATES FROM lt_messages.
    LOOP AT lt_messages INTO DATA(lv_message).
      add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_LOG' i_object = 'DEVC' i_name = i_name
           i_info = lv_message ).
    ENDLOOP.

    DATA(lv_left) = 0.
    LOOP AT lt_tree INTO DATA(lv_pack).
      IF package_exists( lv_pack ) = abap_true.
        lv_left += 1.
      ENDIF.
    ENDLOOP.
    r = COND #( WHEN lv_left > 0
                THEN |ERROR: { lv_left } of { lines( lt_tree ) } package(s) left| &&
                     COND string( WHEN lv_error IS NOT INITIAL THEN |, { lv_error }| )
                ELSE |{ lines( lt_tree ) } package(s) deleted| ).
  ENDMETHOD.


  METHOD unregister_repo.
    IF i_test = abap_true.
      r = `Remove the registration in abapGit (the objects are gone)`.
      RETURN.
    ENDIF.
    DATA(lv_pool)    = git_pool( ).
    DATA(lv_package) = CONV devclass( i_name ).
    DATA(lv_error)   = ``.
    PERFORM repo_delete IN PROGRAM (lv_pool) USING lv_package CHANGING lv_error.
    r = COND #( WHEN lv_error IS NOT INITIAL                THEN |ERROR: { lv_error }|
                WHEN repo_registered( lv_package ) = abap_true THEN `ERROR: still registered in abapGit`
                ELSE `Unregistered in abapGit` ).
  ENDMETHOD.


  METHOD find_deletion_flag.
    " Prio 2 - TADIR entry with deletion flag although the object exists (e.g. deleted, the request
    " was cleaned up and a pull created it again): abapGit treats it as missing and wants to pull it
    " on every run. Checked only for types with a known primary table.
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pack IN root_tree( ) ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    CHECK lr_tree IS NOT INITIAL.
    DATA(lt_primary) = primary_tables( ).
    SELECT object, obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND delflag = 'X' AND devclass IN @lr_tree
      INTO TABLE @DATA(lt_flagged).
    LOOP AT lt_flagged INTO DATA(ls_flagged).
      READ TABLE lt_primary INTO DATA(ls_primary) WITH KEY object = ls_flagged-object.
      CHECK sy-subrc = 0.
      CHECK object_exists( i_object = ls_flagged-object i_name = ls_flagged-obj_name
                           i_table  = ls_primary-table  i_field = ls_primary-field ) = abap_true.
      add( i_prio = 2 i_kind = c_install i_category = 'TADIR_DELFLAG' i_object = ls_flagged-object
           i_name = ls_flagged-obj_name i_devclass = ls_flagged-devclass
           i_info = |Object exists ({ ls_primary-table }), but its TADIR entry has the deletion flag: | &&
                    |abapGit sees it as missing|
           i_action = 'Clear deletion flag' ).
    ENDLOOP.

    " stale entries: deletion flag, object gone, in no open request (released or deleted). CTS
    " still treats the name as recorded - a new package demands change recording, a new object
    " finds no task. Packages of the tree may be gone already: names from S_PREF as well
    DATA lt_stale LIKE lt_flagged.
    SELECT object, obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND delflag = 'X' AND devclass IN @lr_tree
      INTO TABLE @lt_stale.
    IF s_pref[] IS NOT INITIAL.
      SELECT object, obj_name, devclass FROM tadir
        WHERE pgmid = 'R3TR' AND delflag = 'X' AND obj_name IN @s_pref
        APPENDING TABLE @lt_stale.
    ENDIF.
    SORT lt_stale BY object obj_name.
    DELETE ADJACENT DUPLICATES FROM lt_stale COMPARING object obj_name.
    LOOP AT lt_stale INTO DATA(ls_stale).
      IF ls_stale-object = 'DEVC'.
        CHECK package_exists( CONV #( ls_stale-obj_name ) ) = abap_false.
      ELSE.
        READ TABLE lt_primary INTO DATA(ls_prim) WITH KEY object = ls_stale-object.
        CHECK sy-subrc = 0.        " unknown type: existence not checkable, left alone
        CHECK object_exists( i_object = ls_stale-object i_name = ls_stale-obj_name
                             i_table  = ls_prim-table   i_field = ls_prim-field ) = abap_false.
      ENDIF.
      SELECT SINGLE e~trkorr FROM e071 AS e INNER JOIN e070 AS h ON h~trkorr = e~trkorr
        WHERE e~pgmid = 'R3TR' AND e~object = @ls_stale-object AND e~obj_name = @ls_stale-obj_name
          AND h~trstatus IN ('D','L')
        INTO @DATA(lv_open_request).
      CHECK sy-subrc <> 0.
      add( i_prio = 2 i_kind = c_install i_category = 'TADIR_STALE' i_object = ls_stale-object
           i_name = ls_stale-obj_name i_devclass = ls_stale-devclass
           i_info = |Object gone, TADIR entry with deletion flag in no open request: CTS still treats | &&
                    |the name as recorded (new package/object would fail)|
           i_action = 'Delete TADIR entry (API)' ).
      CLEAR lv_open_request.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_foreign_locks.
    " objects of the installation locked in another open request than P_TRKORR (a task counts
    " for its request): one hint per request. Objects that exist outside the tree are not ours
    " (e.g. a Z*_PRC_* object of another application) and are skipped
    CHECK s_pref[] IS NOT INITIAL.
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pack IN root_tree( ) ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    SELECT h~trkorr, h~strkorr, e~object, e~obj_name
      FROM e071 AS e INNER JOIN e070 AS h ON h~trkorr = e~trkorr
      WHERE e~pgmid = 'R3TR' AND h~trstatus IN ('D','L') AND e~obj_name IN @s_pref
      INTO TABLE @DATA(lt_locks).
    TYPES: BEGIN OF ty_req,
             request TYPE trkorr,
             count   TYPE i,
             names   TYPE string,
           END OF ty_req.
    DATA lt_req TYPE SORTED TABLE OF ty_req WITH UNIQUE KEY request.
    LOOP AT lt_locks INTO DATA(ls_lock).
      DATA(lv_request) = COND trkorr( WHEN ls_lock-strkorr IS NOT INITIAL THEN ls_lock-strkorr ELSE ls_lock-trkorr ).
      CHECK lv_request <> p_trkorr.
      " APIS: name = object name + type
      DATA(lv_obj_name) = ls_lock-obj_name.
      DATA(lv_object)   = ls_lock-object.
      IF ls_lock-object = 'APIS'.
        SPLIT condense( ls_lock-obj_name ) AT space INTO DATA(lv_api_name) DATA(lv_api_type).
        lv_obj_name = lv_api_name.
        lv_object   = lv_api_type.
      ENDIF.
      SELECT SINGLE devclass, delflag FROM tadir
        WHERE pgmid = 'R3TR' AND object = @lv_object AND obj_name = @lv_obj_name
        INTO @DATA(ls_dir).
      IF sy-subrc = 0 AND ls_dir-delflag IS INITIAL AND lr_tree IS NOT INITIAL.
        CHECK ls_dir-devclass IN lr_tree.
      ENDIF.
      READ TABLE lt_req ASSIGNING FIELD-SYMBOL(<ls_req>) WITH KEY request = lv_request.
      IF sy-subrc <> 0.
        INSERT VALUE #( request = lv_request ) INTO TABLE lt_req ASSIGNING <ls_req>.
      ENDIF.
      <ls_req>-count += 1.
      IF <ls_req>-count <= 3.
        <ls_req>-names = |{ <ls_req>-names }{ COND string( WHEN <ls_req>-names IS NOT INITIAL THEN `, ` ) }| &&
                         |{ ls_lock-object } { condense( ls_lock-obj_name ) }|.
      ENDIF.
      CLEAR: ls_dir, lv_api_name, lv_api_type.
    ENDLOOP.
    LOOP AT lt_req INTO DATA(ls_req).
      SELECT SINGLE as4user FROM e070 WHERE trkorr = @ls_req-request INTO @DATA(lv_owner).
      add( i_prio = 2 i_kind = c_follow i_category = 'LOCK_FOREIGN' i_object = 'TRKO'
           i_name = CONV #( ls_req-request )
           i_info = |Request { ls_req-request } ({ lv_owner }): { ls_req-count } object(s) of the installation | &&
                    |locked there, e.g. { ls_req-names } - CTS records them only there, not in P_TRKORR. | &&
                    |Release it or merge it into P_TRKORR (SE09) before (un)installing| ).
      CLEAR lv_owner.
    ENDLOOP.
  ENDMETHOD.


  METHOD clear_deletion_flag.
    " via TR_TADIR_INTERFACE (IV_DELFLAG), then the object goes into P_TRKORR
    CALL FUNCTION 'TR_TADIR_INTERFACE'
      EXPORTING
        wi_test_modus     = i_test
        wi_tadir_pgmid    = 'R3TR'
        wi_tadir_object   = i_object
        wi_tadir_obj_name = i_name
        iv_delflag        = space
      EXCEPTIONS
        OTHERS            = 1.
    IF i_test = abap_true.
      r = |Clear the deletion flag (TR_TADIR_INTERFACE, else directly)| &&
          COND string( WHEN p_trkorr IS NOT INITIAL THEN |, record in { p_trkorr }| ).
      RETURN.
    ENDIF.
    " the API ignores IV_DELFLAG for entries locked in an open request: check the result and set
    " it directly if needed (critical category, runs only with go)
    SELECT SINGLE delflag FROM tadir
      WHERE pgmid = 'R3TR' AND object = @i_object AND obj_name = @i_name
      INTO @DATA(lv_flag).
    IF lv_flag = abap_true.
      UPDATE tadir SET delflag = @space
        WHERE pgmid = 'R3TR' AND object = @i_object AND obj_name = @i_name AND delflag = 'X'.
      IF sy-subrc <> 0.
        r = `ERROR: TADIR entry not changed`.
        RETURN.
      ENDIF.
    ENDIF.
    r = |Deletion flag cleared / { record_object( i_object = i_object i_name = i_name ) }|.
  ENDMETHOD.


  METHOD record_object.
    " record the object in P_TRKORR (like saving it in SE80/ADT) so that a transport landscape
    " gets the same state; objects of local packages ($TMP, no recording) are skipped
    IF p_trkorr IS INITIAL.
      r = `not recorded (no request P_TRKORR)`.
      RETURN.
    ENDIF.
    SELECT SINGLE devclass FROM tadir
      WHERE pgmid = 'R3TR' AND object = @i_object AND obj_name = @i_name
      INTO @DATA(lv_devclass).
    SELECT SINGLE korrflag FROM tdevc WHERE devclass = @lv_devclass INTO @DATA(lv_korrflag).
    IF lv_korrflag IS INITIAL.
      r = `not recorded (local package)`.
      RETURN.
    ENDIF.
    CALL FUNCTION 'RS_CORR_INSERT'
      EXPORTING
        object                   = i_name
        object_class             = i_object
        global_lock              = abap_true
        devclass                 = lv_devclass
        korrnum                  = p_trkorr
        use_korrnum_immediatedly = abap_true
        suppress_dialog          = abap_true
      EXCEPTIONS
        OTHERS                   = 1.
    r = COND #( WHEN sy-subrc = 0 THEN |recorded in { p_trkorr }| ELSE |ERROR record: { last_message( ) }| ).
  ENDMETHOD.


  METHOD delete_tadir.
    IF tadir_exists( i_object = i_object i_name = i_name ) = abap_false.
      r = `TADIR: no entry`.
      RETURN.
    ENDIF.
    CALL FUNCTION 'TR_TADIR_INTERFACE'
      EXPORTING
        wi_delete_tadir_entry = abap_true
        wi_test_modus         = i_test
        wi_tadir_pgmid        = 'R3TR'
        wi_tadir_object       = i_object
        wi_tadir_obj_name     = i_name
      EXCEPTIONS
        OTHERS                = 1.
    IF sy-subrc = 0.
      r = COND #( WHEN i_test = abap_true THEN `TADIR: can be deleted` ELSE `TADIR deleted` ).
    ELSE.
      r = |ERROR TADIR: { last_message( ) }|.
    ENDIF.
  ENDMETHOD.


  METHOD delete_object_tables.
    DATA lv_count TYPE i.
    DATA lv_total TYPE i.

    SELECT tobj_name FROM objsl
      WHERE objectname = @i_object AND objecttype = 'L' AND tobject = 'TABU'
      INTO TABLE @DATA(lt_tables).
    LOOP AT lt_tables INTO DATA(lv_tobj).
      DATA(lv_table) = CONV tabname( lv_tobj ).
      DATA(lv_field) = VALUE fieldname( ).
      TRY.
          DATA(lo_struct) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_name( lv_table ) ).
          LOOP AT lo_struct->get_ddic_field_list( ) INTO DATA(ls_field) WHERE keyflag = abap_true.
            CHECK ls_field-datatype <> 'CLNT'.
            lv_field = ls_field-fieldname.
            EXIT.
          ENDLOOP.
        CATCH cx_root.
          CONTINUE.
      ENDTRY.
      CHECK lv_field IS NOT INITIAL.
      DATA(lv_where) = |{ lv_field } = '{ i_name }'|.
      TRY.
          IF i_test = abap_true.
            SELECT COUNT(*) FROM (lv_table) WHERE (lv_where) INTO @lv_count.
          ELSE.
            DELETE FROM (lv_table) WHERE (lv_where).
            lv_count = sy-dbcnt.
          ENDIF.
          lv_total += lv_count.
        CATCH cx_sy_dynamic_osql_error.
      ENDTRY.
    ENDLOOP.

    r = |{ lv_total } row(s) { COND string( WHEN i_test = abap_true THEN `to delete` ELSE `deleted` ) }|
     && ` / ` && delete_worklist( i_object = i_object i_name = i_name i_test = i_test ).
  ENDMETHOD.


  METHOD delete_worklist.
    SELECT COUNT(*) FROM dwinactiv
      WHERE object = @i_object AND obj_name = @i_name
      INTO @DATA(lv_count).
    IF lv_count = 0.
      r = `Worklist: no entry`.
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |Worklist: { lv_count } entry/entries|.
      RETURN.
    ENDIF.
    CALL FUNCTION 'RS_DELETE_FROM_WORKING_AREA'
      EXPORTING
        object                 = i_object
        obj_name               = CONV trobj_name( i_name )
        immediate              = abap_true
        actualize_working_area = abap_true
      EXCEPTIONS
        OTHERS                 = 1.
    r = COND #( WHEN sy-subrc = 0 THEN `Worklist cleaned up` ELSE |ERROR worklist: { sy-subrc }| ).
  ENDMETHOD.


  METHOD insert_worklist.
    IF i_test = abap_true.
      r = `Will be added to the worklist`.
      RETURN.
    ENDIF.
    CALL FUNCTION 'RS_INSERT_INTO_WORKING_AREA'
      EXPORTING
        object            = i_object
        obj_name          = CONV trobj_name( i_name )
      EXCEPTIONS
        wrong_object_name = 1
        OTHERS            = 2.
    r = COND #( WHEN sy-subrc = 0 THEN `Added to the worklist - activate now` ELSE |ERROR: { last_message( ) }| ).
  ENDMETHOD.


  METHOD move_package.
    IF p_target IS INITIAL.
      r = `ERROR: target package P_TARGET missing`.
      RETURN.
    ENDIF.
    CALL FUNCTION 'TR_TADIR_INTERFACE'
      EXPORTING
        wi_test_modus     = i_test
        wi_tadir_pgmid    = 'R3TR'
        wi_tadir_object   = i_object
        wi_tadir_obj_name = i_name
        wi_tadir_devclass = p_target
      EXCEPTIONS
        OTHERS            = 1.
    IF sy-subrc = 0.
      r = |{ COND string( WHEN i_test = abap_true THEN `Possible:` ELSE `Moved:` ) } { p_target }|.
    ELSE.
      r = |ERROR: { last_message( ) }|.
    ENDIF.
  ENDMETHOD.


  METHOD set_language_version.
    DATA lv_count TYPE i.
    DATA(lv_table) = SWITCH tabname( i_object WHEN 'TABL' THEN 'DD02L' WHEN 'DDLS' THEN 'DDDDLSRC' ).
    DATA(lv_field) = SWITCH fieldname( i_object WHEN 'TABL' THEN 'TABNAME' WHEN 'DDLS' THEN 'DDLNAME' ).
    DATA(lv_where) = |{ lv_field } = '{ i_name }' AND ABAP_LANGUAGE_VERSION = '-'|.
    DATA(lv_set)   = |ABAP_LANGUAGE_VERSION = '{ p_langv }'|.
    TRY.
        IF i_test = abap_true.
          SELECT COUNT(*) FROM (lv_table) WHERE (lv_where) INTO @lv_count.
          r = |{ lv_count } row(s) in { lv_table } to change|.
        ELSE.
          UPDATE (lv_table) SET (lv_set) WHERE (lv_where).
          r = |{ sy-dbcnt } row(s) in { lv_table } changed - activate or delete the object now|.
        ENDIF.
      CATCH cx_sy_dynamic_osql_error INTO DATA(lx).
        r = |ERROR: { lx->get_text( ) }|.
    ENDTRY.
  ENDMETHOD.


  METHOD status_text.
    r = SWITCH #( is_issue-status
                  WHEN c_done   THEN `DONE`
                  WHEN c_tested THEN `TESTED`
                  WHEN c_hint   THEN `HINT`
                  ELSE COND #( WHEN is_issue-result CS 'ERROR' THEN `ERROR` ELSE `OPEN` ) ).
  ENDMETHOD.


  METHOD save.
    " findings for callers (SUBMIT ... AND RETURN, e.g. from a test) - also without log table
    EXPORT issues = mt_issues TO MEMORY ID c_memory.

    " findings log is optional: as a single source the report also runs without table ZPRC_GIT_FINDING
    DATA lr_db  TYPE REF TO data.
    DATA lv_ts  TYPE timestampl.
    DATA lv_seq TYPE i.
    FIELD-SYMBOLS <lt_db> TYPE STANDARD TABLE.

    SELECT SINGLE @abap_true FROM dd02l
      WHERE tabname = @c_log_tab AND as4local = 'A'
      INTO @DATA(lv_exists).
    IF lv_exists = abap_false.
      RETURN.
    ENDIF.
    TRY.
        CREATE DATA lr_db TYPE STANDARD TABLE OF (c_log_tab).
      CATCH cx_sy_create_data_error.
        RETURN.
    ENDTRY.
    ASSIGN lr_db->* TO <lt_db>.

    GET TIME STAMP FIELD lv_ts.
    LOOP AT mt_issues INTO DATA(ls_issue).
      lv_seq += 1.
      DATA(ls_finding) = VALUE ty_finding( seqno     = lv_seq
                                           prio      = ls_issue-prio
                                           run_ts    = lv_ts
                                           test_mode = p_test
                                           status    = status_text( ls_issue )
                                           kind      = ls_issue-kind
                                           category  = ls_issue-category
                                           object    = ls_issue-object
                                           obj_name  = ls_issue-obj_name
                                           devclass  = ls_issue-devclass
                                           finding   = ls_issue-info
                                           action    = ls_issue-action
                                           outcome   = ls_issue-result
                                           risk      = ls_issue-risk
                                           explanation = ls_issue-explain ).
      APPEND INITIAL LINE TO <lt_db> ASSIGNING FIELD-SYMBOL(<ls_db>).
      MOVE-CORRESPONDING ls_finding TO <ls_db>.
    ENDLOOP.

    TRY.
        DELETE FROM (c_log_tab).
        INSERT (c_log_tab) FROM TABLE @<lt_db>.
        COMMIT WORK.
      CATCH cx_sy_dynamic_osql_error.
        ROLLBACK WORK.
    ENDTRY.
  ENDMETHOD.


  METHOD last_message.
    MESSAGE ID sy-msgid TYPE 'S' NUMBER sy-msgno
      WITH sy-msgv1 sy-msgv2 sy-msgv3 sy-msgv4 INTO r.
  ENDMETHOD.


  METHOD display.
    TRY.
        cl_salv_table=>factory( IMPORTING r_salv_table = mo_alv
                                CHANGING  t_table      = mt_issues ).
      CATCH cx_salv_msg.
        RETURN.
    ENDTRY.

    mo_alv->get_functions( )->set_all( abap_true ).
    mo_alv->get_display_settings( )->set_list_header(
      |ABAP-PRC Installation and Repair Kit: { lines( mt_issues ) } row(s)|
   && COND string( WHEN mv_executed = abap_true THEN ` - steps executed` ) ).
    mo_alv->get_display_settings( )->set_striped_pattern( abap_true ).

    DATA(lo_columns) = mo_alv->get_columns( ).
    lo_columns->set_optimize( abap_true ).
    TRY.
        DATA(lo_status) = CAST cl_salv_column_table( lo_columns->get_column( 'STATUS' ) ).
        lo_status->set_icon( abap_true ).
        lo_status->set_long_text( 'Status' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'PRIO' ) )->set_long_text( 'Prio' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'KIND' ) )->set_long_text( 'Kind' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'CATEGORY' ) )->set_long_text( 'Category' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'INFO' ) )->set_long_text( 'Finding' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'RESULT' ) )->set_long_text( 'Result' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'RISK' ) )->set_long_text( 'Risk' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'EXPLAIN' ) )->set_long_text( 'Explanation (effect, transport)' ).
        DATA(lo_action) = CAST cl_salv_column_table( lo_columns->get_column( 'ACTION' ) ).
        lo_action->set_long_text( 'Action (click)' ).
        lo_action->set_cell_type( if_salv_c_cell_type=>hotspot ).
      CATCH cx_salv_not_found.
    ENDTRY.

    TRY.
        mo_alv->get_sorts( )->add_sort( columnname = 'PRIO' ).
        mo_alv->get_sorts( )->add_sort( columnname = 'KIND' ).
        mo_alv->get_sorts( )->add_sort( columnname = 'CATEGORY' ).
      CATCH cx_salv_not_found cx_salv_existing cx_salv_data_error.
    ENDTRY.

    SET HANDLER on_link_click FOR mo_alv->get_event( ).
    mo_alv->display( ).
  ENDMETHOD.


  METHOD on_link_click.
    DATA lv_answer TYPE c LENGTH 1.

    ASSIGN mt_issues[ row ] TO FIELD-SYMBOL(<issue>).
    IF sy-subrc <> 0 OR column <> 'ACTION' OR <issue>-action IS INITIAL OR <issue>-status = c_done.
      RETURN.
    ENDIF.

    " test run first, then confirm
    DATA(ls_test) = <issue>.
    fix( EXPORTING i_test = abap_true CHANGING cs_issue = ls_test ).

    DATA(lv_question) = |{ COND string( WHEN <issue>-risk = 'CRITICAL' THEN `CRITICAL (see EXPLAIN) - ` ) }| &&
                        |{ <issue>-action }: { <issue>-object } { <issue>-obj_name }? Test run: { ls_test-result }|.
    CALL FUNCTION 'POPUP_TO_CONFIRM'
      EXPORTING
        titlebar              = 'ABAP-PRC Installation and Repair Kit'
        text_question         = lv_question
        text_button_1         = 'Execute'
        text_button_2         = 'Cancel'
        display_cancel_button = abap_false
      IMPORTING
        answer                = lv_answer
      EXCEPTIONS
        OTHERS                = 1.
    IF sy-subrc <> 0 OR lv_answer <> '1'.
      RETURN.
    ENDIF.

    " the confirmation is the explicit go for this category
    IF may_execute( <issue>-category ) = abap_false.
      APPEND VALUE #( sign = 'I' option = 'EQ' low = <issue>-category ) TO mr_go.
    ENDIF.
    fix( EXPORTING i_test = abap_false CHANGING cs_issue = <issue> ).
    COMMIT WORK.
    save( ).
    mo_alv->refresh( ).
  ENDMETHOD.

ENDCLASS.


INITIALIZATION.
  lcl_kit=>set_texts( ).

AT SELECTION-SCREEN OUTPUT.
  " defaults from the installation descriptor, only the fields of the chosen mode
  lcl_kit=>screen_output( ).

AT SELECTION-SCREEN.
  lcl_kit=>screen_check( ).

" F1: what happens, critical, reversible, transported
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_inst.
  lcl_kit=>show_help( 'P_INST' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_uninst.
  lcl_kit=>show_help( 'P_UNINST' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_url.
  lcl_kit=>show_help( 'P_URL' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_all.
  lcl_kit=>show_help( 'P_ALL' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_trkorr.
  lcl_kit=>show_help( 'P_TRKORR' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_test.
  lcl_kit=>show_help( 'P_TEST' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_adv.
  lcl_kit=>show_help( 'P_ADV' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR s_repo-low.
  lcl_kit=>show_help( 'S_REPO' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_safe.
  lcl_kit=>show_help( 'P_SAFE' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR s_go-low.
  lcl_kit=>show_help( 'S_GO' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_nodisp.
  lcl_kit=>show_help( 'P_NODISP' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_tplac.
  lcl_kit=>show_help( 'P_TPLAC' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_tplnac.
  lcl_kit=>show_help( 'P_TPLNAC' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_man.
  lcl_kit=>show_help( 'P_MAN' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_mannac.
  lcl_kit=>show_help( 'P_MANNAC' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR s_root-low.
  lcl_kit=>show_help( 'S_ROOT' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR s_pref-low.
  lcl_kit=>show_help( 'S_PREF' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_basis.
  lcl_kit=>show_help( 'P_BASIS' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_user.
  lcl_kit=>show_help( 'P_USER' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_role.
  lcl_kit=>show_help( 'P_ROLE' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_bcat.
  lcl_kit=>show_help( 'P_BCAT' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_rltrk.
  lcl_kit=>show_help( 'P_RLTRK' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_target.
  lcl_kit=>show_help( 'P_TARGET' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_langv.
  lcl_kit=>show_help( 'P_LANGV' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_wl.
  lcl_kit=>show_help( 'P_WL' ).

START-OF-SELECTION.
  NEW lcl_kit( )->run( ).