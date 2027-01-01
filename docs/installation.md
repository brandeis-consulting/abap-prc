# Installation

For developers and administrators who install, update or remove ABAP-PRC on **SAP S/4HANA 2023 or 2025**, on
premise or as SAP S/4HANA Cloud Private Edition.

## 1 Install with the kit

Follow the [quickstart](../README.md#quickstart-install-abap-prc). Install, update and repair are the same run of the
[abapGit Installation Kit](https://github.com/brandeis-consulting/abapgit-installation-kit). Every field and step of the kit:
[Install a project](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/install-a-project.md).

| Repository | Package | Installed |
| --- | --- | --- |
| [abap-prc](https://github.com/brandeis-consulting/abap-prc) | `ZABAP_PROCESSING_CENTER` | always – engine, APIs, apps, jobs |
| [abap-prc-tools](https://github.com/brandeis-consulting/abap-prc-tools) | `ZABAP_PROCESSING_CENTER_TOOLS` | always – test and demo data clean-up, German texts |
| [abap-prc-demo](https://github.com/brandeis-consulting/abap-prc-demo) | `ZABAP_PROCESSING_CENTER_DEMO` | optional – examples, not for productive systems |
| [abap-prc-test](https://github.com/brandeis-consulting/abap-prc-test) | `ZABAP_PROCESSING_CENTER_TEST` | optional – tests to verify an installation |

## 2 After the installation

### Role

The role `ZABAP_PROCESSING_CENTER` that the kit creates at the levels *Basis* and *My user* is a quick start for
developers, not a role for your users: it contains all apps and jobs, also the clean-up job, which may delete (06). Enter
the process and run names in its open fields `ZPRCNAME` and `ZPRCRUNAPP` and generate it: with empty names the lists of
the apps are empty, without an error. You need the role even with `SAP_ALL`: it brings the tiles.

Build the roles of your users, also of those the jobs run under, as described in
[Authorizations](authorizations.md#2-example-1-a-new-process).

### Jobs

Schedule them per system: [Set up the jobs](authorizations.md#5-set-up-the-jobs).

## 3 Follow-on systems

The kit installs in the development system; test and production systems get ABAP-PRC with your transport. Do not transport
the demos and tests into productive systems. Your transport does not cover these points. Record the first one once in the
development system, do the others in each system:

- **Published service groups:** the kit publishes them in the development system but records this in no request. Record
  the publishing and the system alias `LOCAL` (`/IWFND/V4_ADMIN`) for `ZUI_PRC_PROCESSED_OBJECT_O4`,
  `ZUI_PRC_PROCESSED_MESSAGES_O4` and `ZUI_PRC_RUN_O4`.
- **Active ICF nodes:** activate `zuiprcrun`, `zuiprcprocobj` and `zuiprcprocmsg`, each below `/sap/bc/ui5_ui5/sap` and
  `/sap/bc/bsp/sap`.
- **Gateway cache:** clear it after the import with `/IWFND/CACHE_CLEANUP`, otherwise the apps may not start ("Service
  alias cache … outdated").
- **bgPF:** set it up with the inbound destination `BGPF` ([prerequisites](../README.md#quickstart-install-abap-prc)).
- **Users:** assign your [roles](authorizations.md#2-example-1-a-new-process). They and your business catalog come with your own
  transports.
- **Jobs:** [schedule them](authorizations.md#5-set-up-the-jobs).
- **Mail:** maintain the [mail service and the mail addresses](operations.md#mails).

## 4 Update

**From 0.2 or newer**, in the development system first:

1. Read the breaking changes in the [CHANGELOG](../CHANGELOG.md).
2. Update the kit to 0.4.0 or newer; it also updates its app deployer (0.3.0 or newer). If your users log on in German,
   also update abapGit ([German texts](#known-issues)).
3. **If 0.2.0 is installed, clean up SU24 before you run the kit.** The kit only adds default values and never removes
   any. The old ones, `*` and delete (06), would come back into the role `ZABAP_PROCESSING_CENTER` and at the next merge
   into your own roles. The test run of the kit names them (`SU24_DIFFERS`): remove them in transaction SU24 and record
   the change in a workbench request. Keep 06 for `ZAJC_PRC_CLEANUP_JOB`.
4. Run the kit with the same root package, up to the level *Basis* or *My user* if you use the role
   `ZABAP_PROCESSING_CENTER`: it gets the new apps and the jobs. Choose a workbench request that you transport: older kits
   wrote the SU24 values but did not record them in a request. The new kit records them now, in rows with `SU24_UPDATE`.
5. Right after the run, enter the process and run names in this role, remove 06 (from the clean-up job) if its users must
   not delete, and generate it. Until then the old authorizations stay active, with `*` and 06.
6. Merge and check your own roles as well, above all those of the job users ([Example
   roles](authorizations.md#2-example-1-a-new-process)). Whoever has `ZPRC_PROC` 03 now sees the payload in the app, which can hold
   personal data ([Payload](apps.md#payload)).
7. Check that the three apps show their lists, then transport. In each target system check your roles and the mail address
   of the user the jobs run under.

**From 0.1:** read [Migration 0.1 → 0.2](migration-0.1-to-0.2.md) first. Then create a root package, make it the
superpackage of your existing `ZABAP_PROCESSING_CENTER` (and `…_DEMO`, `…_TEST`), and run the kit with this root.

## 5 Uninstall

Run the kit in mode **Uninstall** with your root package and a request, first as a test run. It deletes the repositories,
their scheduled jobs and application logs, the launchpad content it created – and **all data of ABAP-PRC**.

**Before you import the request into a follow-on system**, follow [Install a project –
Uninstall](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/install-a-project.md#uninstall).
For ABAP-PRC, this concerns the [scheduled jobs](authorizations.md#5-set-up-the-jobs), your run jobs included, and the logs
of the object `ZBALI_PRC`. SLG2 deletes these logs only after their expiry, 28 days after they were written: run it again
then.

Business catalogs of your own that contain the apps show nothing for them until ABAP-PRC is installed again; a new
installation creates the apps with the same IDs.

## Known issues

- **Error messages from the test packages:** if you install `abap-prc-test`, a popup "UPDATE_ERROR: MESSAGE E in update
  task" and a short dump `MESSAGE_TYPE_X` in `SAPLZPRC_TEST_BAPIERR` can appear. The tests provoke them on purpose: close
  the popup. An error that names an object without `_TEST_` in its name is a real one.
- **German texts are missing** if your [abapGit developer
  version](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/abapgit-developer-version.md) is
  older than 2026-12-22 ([abapGit#8129](https://github.com/abapGit/abapGit/pull/8129)): some labels and headings appear in
  English. Update abapGit before you install or update ABAP-PRC. If ABAP-PRC is already installed, update abapGit, then pull
  the ABAP-PRC repositories once in abapGit itself and select the objects it lists as *overwrite*.
