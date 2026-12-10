# Installation

For developers and administrators who install, update or remove ABAP-PRC on **SAP S/4HANA 2023 or 2025** (on
premise, private cloud). It covers what you do after the installation, follow-on systems, updates and uninstall.

## 1 Install with the kit

Follow the [quickstart](../README.md#quickstart-install-abap-prc). The [ABAP Installation
Kit](https://github.com/brandeis-consulting/abapgit-installation-kit) reads the
[installation descriptor](../installer/installation-descriptor.json) of this repository and brings your system to the
described state – empty, half installed or an older version: install, update and repair are the same run. Every field
and step of the kit: [Install a project](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/install-a-project.md).

| Repository | Package | Installed |
| --- | --- | --- |
| [abap-prc](https://github.com/brandeis-consulting/abap-prc) | `ZABAP_PROCESSING_CENTER` | always |
| [abap-prc-tools](https://github.com/brandeis-consulting/abap-prc-tools) | `ZABAP_PROCESSING_CENTER_TOOLS` | always |
| [abap-prc-demo](https://github.com/brandeis-consulting/abap-prc-demo) | `ZABAP_PROCESSING_CENTER_DEMO` | optional – examples, not for productive systems |
| [abap-prc-test](https://github.com/brandeis-consulting/abap-prc-test) | `ZABAP_PROCESSING_CENTER_TEST` | optional – tests to verify an installation |

## 2 After the installation

### Role – basis team

The role `ZABAP_PROCESSING_CENTER` that the kit creates in the steps *Basis* and *My user* is a quick start for
developers, not a role for your users. Build the roles of your users and job users as described in
[Authorizations](authorizations.md): the business catalog `ZBC_ABAP_PROCESSING_CENTER` (use or copy it) in your
roles, concrete process and application names instead of `*`.

Then open the apps, e.g. `/sap/bc/ui2/flp#ABAP_PRC_Run-show`.

### Jobs – you

Schedule them in the app *Application Jobs* under a technical job user, per system: the retry job, the retry job
for the notifications, the error notification and the clean-up job. Schedule, parameters and the job users'
authorizations: [Jobs](jobs.md#recommended-schedule).

### Demos

If you installed the demos, each demo scenario says in its package documentation (KTD) how to try it; the
[demo repository](https://github.com/brandeis-consulting/abap-prc-demo) gives the overview.

## 3 Follow-on systems

The kit installs in the development system; test and production systems get ABAP-PRC with your transport.

- **Service publishing:** abapGit and the kit publish the service groups but record this in no request. In the
  development system, `/IWFND/V4_ADMIN`: for each service group *Transport Publishing*, and at system alias `LOCAL`
  *Transport Routing Assignment*, into a request.
- **ICF nodes** arrive inactive. Ask the basis team to activate them in SICF:

  | App | ICF nodes |
  | --- | --- |
  | Run | `/sap/bc/ui5_ui5/sap/zuiprcrun`, `/sap/bc/bsp/sap/zuiprcrun` |
  | Processed Object | `/sap/bc/ui5_ui5/sap/zuiprcprocobj`, `/sap/bc/bsp/sap/zuiprcprocobj` |
  | Processed Message | `/sap/bc/ui5_ui5/sap/zuiprcprocmsg`, `/sap/bc/bsp/sap/zuiprcprocmsg` |

- **Gateway cache:** clear it after the import (`/IWFND/CACHE_CLEANUP`), otherwise the apps may not start
  ("Service alias cache … outdated").
- **Roles and jobs:** as in [After the installation](#2-after-the-installation). The demos and tests do not belong
  into productive systems.

## 4 Update

- **From 0.2 or newer:** the same kit run with the same root package. The kit proposes the root ABAP-PRC is
  installed below and updates every installed repository.
- **From 0.1:** 0.2.0 has many breaking changes. Read [Migration 0.1 → 0.2](migration-0.1-to-0.2.md) first. Then
  create a root package and make it the superpackage of your existing `ZABAP_PROCESSING_CENTER` (and `…_DEMO`,
  `…_TEST`), and run the kit with this root.

## 5 Uninstall

The kit in mode **Uninstall** with your root package and a request. It removes the repositories in reverse order,
their scheduled jobs and application logs, and the launchpad content it created – **including all data of
ABAP-PRC**. Test run first. Details and blockers: [Install a project – Uninstall](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/install-a-project.md#uninstall).

Business catalogs of your own that contain the apps show nothing for them until ABAP-PRC is installed again; a new
installation creates the apps with the same IDs.

## Known issues

- **2023:** German texts of some objects do not arrive with the pull; the apps then appear in English. The kit
  lists translation files that were not imported. The report `ZPRC_TRANSLATE_DE` of
  [abap-prc-tools](https://github.com/brandeis-consulting/abap-prc-tools#german-texts) writes them.
