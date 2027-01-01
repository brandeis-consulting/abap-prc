# Changelog

All notable changes to ABAP-PRC are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

> **From 1.0.0 on, breaking changes to the public API come only with a new major version.**
> Read the `Breaking changes` section of every version between your current one and
> the target before upgrading.

## [1.0.0] - 2026-12-29

### Breaking changes

- `ZCL_PRC_PROCESSING_API`: create the instance only with `get_instance( )`. `NEW zcl_prc_processing_api( )` and
  `CREATE OBJECT` no longer compile; replace them with `zcl_prc_processing_api=>get_instance( )`.
- `ZCL_PRC_RETRY_JOB`: the constants of 0.1.0 were renamed in 0.2.0, and 1.0.0 does not bring the old names back. The
  values are unchanged; scheduled jobs are not affected. If you come from 0.1.0, change your code:

  | Old name (0.1.0) | New name (since 0.2.0) |
  | --- | --- |
  | `c_process_name` | `co_parameter-process_name` |
  | `p_ignore_restart` | `co_parameter-ignore_restart` |
  | `s_uuid` | `co_parameter-uuid` |
  | `c_apj_template_name` | `co_apj_template_name` |

- `ZCL_PRC_RETRY_JOB` is `FINAL`, also if you come from 0.2.0: a class of yours that inherits from it no longer
  compiles. Only its constants are public API. To process objects from your own job, call
  `ZCL_PRC_PROCESSING_API->process_synchronously` and pass the process names; without a selection it processes the due
  objects of all processes. Unlike the retry job it does not check `ZPRC_PROC` 16: check it in your job.

- `ZR_PRC_ProcessedObjectTP` and `ZR_PRC_RunTP`: without `PRIVILEGED`, the fields that ABAP-PRC sets (e.g. state,
  input data, mail address, status and creator of a run) and the parameters of a run can no longer be written by EML;
  the call is rejected with the new message `ZPRC_PROCESS_MESSAGE/034`. When a run is created by EML, only the
  run name and the job name can be passed. Fields of your extensions are not affected.
- Steps and messages of a processed object can no longer be created, changed or deleted by EML, also not with
  `PRIVILEGED`: such a call ends in a short dump. Only the processing engine writes them.
- RAP action `createProcessedObject` without `PRIVILEGED`: with a `runUUID`, the run must exist and the caller needs
  `ZPRC_RUN` 01 for its run name; otherwise the call is rejected with the new message `ZPRC_PROCESS_MESSAGE/031`.
- A run job continues only runs with its own run name. If the run in `P_UUID` has another one, the job stops with
  the new message `ZPRC_RUN/015` and does not change the run. If your app starts a run, pass the same run name
  as `get_application_name` of the job returns (constant of the job class, as in the demos).
- SU24 default values of the core apps and jobs: the names (`ZPRCNAME`, `ZPRCRUNAPP`) are empty instead of `*`, and the apps
  *Processed Object* and *Run* no longer propose delete (06). The authorization checks do not change. The installation kit
  does not remove old values: clean up SU24 **before** you run the kit, then generate the role `ZABAP_PROCESSING_CENTER`.
  Until then `*` and 06 stay active. In roles generated without names, the lists of the apps are empty and the jobs skip
  the objects, without an error.
  Steps: [Installation – Update](docs/installation.md#4-update).
- Clean-up job: *Retention period (days)* (`P_DAYS`) must be at least 1. With 0 or a negative number, which deleted all
  finished data before, the job ends with an error (`ZPRC_RUN/020`) and deletes nothing.
- Event `zz_runChanged` (internal, SAP S/4HANA 2025) is raised only when the run itself changes. Own apps that used it for
  the progress of a run use `zz_runProgressed`. The `zz_` events are not public API.
- Mails: the fixed sender address is gone. The sender is the mail address of the user the mail is sent under, e.g. the job
  user. Without an address, and without a sender from the SAP BAdI `BCS_SEND_ADDRESSES`, the mail fails with
  `ZPRC_NOTIFICATION/004` and is retried. See [Mails](docs/operations.md#mails).
- App *Run*: deleting a run also deletes its processed objects with their steps and messages; before, they stayed. It
  needs `ZPRC_PROC` 06 for their processes in addition to `ZPRC_RUN` 06.
- `ZCL_PRC_RUN_JOB` has the new public method `get_application_name_text`. If a run job of yours already has a method with
  this name, rename it: it no longer compiles.

### Added

- An object can end with an error when a retry would not help: declare `errors_allowed` at the transition
  `START` → `FINISHED` (`ZIF_PRC_PROCESS=>ty_transition`) and add the error with `i_fail_step = abap_false`. The changes
  of the step are rolled back, except what it committed itself or changed in another system (message
  `ZPRC_PROCESS_MESSAGE/030`), and the object is `FINISHED` with the error, without retry and resume. See
  [Error handling](docs/error-handling.md#end-with-an-error).
- App *Processed Object*: select several objects and resume them together. Objects that cannot be resumed are left out.
- App *Processed Object*: the new section *Payload* on the object page shows the input data of an object as a tree or as
  the original text. Everybody who may display the object (`ZPRC_PROC` 03) sees it, and it can hold personal data; there
  is no separate authorization for it. The OData services of the apps already delivered it to these users in earlier
  versions. Check who has `ZPRC_PROC` 03 for such processes. See [Fiori apps](docs/apps.md#payload).
- App *Processed Message*: select several messages and resume their objects; an object with more than one of them is
  resumed once.
- The mail about objects with errors also links to the errors grouped by message.
- Apps: process, state and run name are shown with a text in the logon language next to the technical name. Your process
  class returns the texts with the new optional methods `ZIF_PRC_PROCESS~get_process_name_text` and `~get_state_text`,
  your run job with `ZCL_PRC_RUN_JOB->get_application_name_text`. Existing classes run without a change and show the
  technical names as before. A run gets its text once a run job with this name has started after the update. See
  [Building an application](docs/building-an-application.md#texts-for-the-apps).
- Demo *Billing run*: a mass run with an error that is final and an error that can be corrected (demo repository).
- App *Demo: Inbound Equipment*: the RFC inbound demo stores every received record in a staging table and starts its
  processing in the same commit. The app searches the records, shows their processed objects, and lets you correct a
  wrong record and resume it. The errors of the demo are no longer random (demo repository).
- The public API is released for ABAP Cloud (C1), so code in other software components can use it. See
  [API reference](docs/api-reference.md).
- If a transition commits itself, e.g. with a `COMMIT WORK` in a BAPI, the step gets the warning
  `ZPRC_PROCESS_MESSAGE/036`: changes made before the commit cannot be rolled back. State, retry and header of the step
  do not change. Not every commit is detected; see
  [Error handling](docs/error-handling.md#a-commit-in-the-transition).
- The constant `ZIF_PRC_VERSION=>CO_VERSION` returns the installed version, e.g. `1.0.0`.

### Changed

- App *Run*: the field *App Name* is called *Run Name*, also in the messages of runs, and is a column of the list and a
  field of the object page. App *Processed Object*: the process name is a filter and a field of the object page; you
  can add it to the list in the table settings. Method, parameter and field names of the API do not change
  (`get_application_name`, `ZPRCRUNAPP`).
- A process class can return its process name with the new optional method `ZIF_PRC_PROCESS~get_process_name`. With
  it, process name and process class of a new object must match. Otherwise the action `createProcessedObject` rejects
  the object, `ZCL_PRC_PROCESSING_API` raises the unchecked exception `ZCX_PRC_PROCESS_DEFINITION`, and a run job
  aborts its run (`ZPRC_PROCESS_MESSAGE/032`). Existing process classes run without a change: without the method
  nothing is compared, and each new object gets the warning `033` (*Additional Messages* in the app). It does not
  change the result of the object. Recommended: implement the method in all your process classes. Objects that exist
  already are processed as before.
- German texts of the apps, jobs and application logs come with the installation. This needs an abapGit from 2026-12-22 or
  later ([abapGit#8129](https://github.com/abapGit/abapGit/pull/8129)); see
  [Installation](docs/installation.md#known-issues).
- Error mails, run mails and the parameter names of the retry job, the error notification job and the clean-up job are
  in German for the logon language German and in English for every other one; before, they were in English only. For mails
  the language of the session that prepares them counts. If a mailbox rule or another tool reads the English subject,
  adapt it. See [Mails](docs/operations.md#mails).
- Clean-up job: objects whose run does not exist any more are deleted like objects without a run – finished, older than
  the retention period, `ZPRC_PROC` 06.
- App *Processed Message*: shows every error of the latest step of an object, not only its header. An object with several
  errors is in several rows. The message with the most affected objects comes first. The app opens with errors only;
  remove the filter *Message Severity* to see all messages.
- Host apps with `ZC_PRC_ProcessedObject`: the object page shows the newest steps and messages first, as in the app
  *Processed Object*. If you annotate `@UI.facet` of this view yourself, use the metadata layer `#CUSTOMER`.
- **Visible change** for host apps with `ZC_PRC_ProcessedObject`: they show no button *Resume Processing* any more,
  neither in the table nor on the page of the processed object. The action itself stays. If your users resume with this
  button, bring it back with a metadata extension: [Fiori apps](docs/apps.md#add-the-button-of-abap-prc).
- App *Processed Object*: the header of the object page shows the process name and the process state; the message stays in
  *Current Status*. The filter bar no longer starts with *Created At* and *Created By*; add them with *Adapt Filters*.
  Clearer labels: *Process State* (was *State*), *Steps* (was *Processed Steps*), *Process From* (was *Do Not Process
  Before*). Host apps with `ZC_PRC_ProcessedObject` show the same. Names of fields and APIs do not change.
- Apps *Processed Object* and *Processed Message*: the search field is stricter and finds fewer texts that are only
  similar. A search for an ID can still find a message with a similar ID; for exactly one object use the filter
  *Processed Object* in the app *Processed Object*.
- `ZCL_PRC_PROCESSING_API` and `ZCL_PRC_RUN_INITIATOR`: the selection of the `process_*` methods and the run UUID
  returned by `schedule_run` have released types (`IF_APJ_RT_EXEC_OBJECT=>TT_TEMPL_VAL`, `SYSUUID_X16`). Existing
  callers do not change.
- Descriptions of technical objects, e.g. classes, packages and tables, are in English only. Texts in the apps, messages
  and jobs stay in English and German.
- Demo data: the new class `ZCL_PRC_DEMO_ALL_INIT` deletes and rebuilds the data of all demos in one step, also your changes to it.
  `ZCL_PRC_DEMO_COMMON_INIT` creates 50 service contracts instead of 20 (demo repository).
- App *Run* on SAP S/4HANA 2025: while a run is processed, only the figures and the lists of objects are read again, and
  no message is shown per refresh.

### Fixed

- A long text without message class (`SY/499`), e.g. of an exception, is cut between two words. Before, the apps showed a
  space inside a word after every 50 characters. Messages that are already stored do not change.
- A step that ends with a short dump names the runtime error in its header also when the step started in the last half
  second of a minute. Before, the error was not found in this case.
- The mail of a run that was aborted before it started no longer shows a start time of `0000-00-00`.
- A process class without the C1 release it needs is reported with `ZPRC_PROCESS_MESSAGE/035` instead of
  ending in a short dump. A run with a process class that cannot be used is aborted with the reason.
- A run that selects nothing says so in the log of its application job (`ZPRC_RUN/016`).
- The clean-up job writes the number of deleted objects and runs to the log of its application job, with *Simulate
  (count only)* the numbers that would be deleted.
- Starting a run from an app: filters with *contains*, *starts with* and *ends with* work as patterns; an unknown operator
  is rejected with `ZPRC_RUN/017`.
- A run started from an app has its creator from the start: the run mail also reaches the creator when the job stops
  early.
- `ZI_PRC_ProcessedObjectAggr` (step counter of a processed object) has an access control: like the other views, it
  returns only objects of processes with `ZPRC_PROC` 03.
- App *Run* on SAP S/4HANA 2023: the lists *Processed Objects with Errors* and *Processed Objects with Success* show
  only the objects with and without an error; before, both showed all objects of the run.
- App *Processed Message*: objects that are `FINISHED` are not resumed; without any other object in the group, the
  action *Resume Processing* is not available.
- App *Run*: the labels read *Number of Errors* and *Number of Successes*.
- Demo *Equipment*: copying an equipment no longer dumps with a duplicate key (demo repository).

## [0.2.0] - 2026-12-10

> **Upgrading from 0.1.0?** Read the [breaking changes](#breaking-changes-1) and the
> [migration guide](docs/migration-0.1-to-0.2.md) before you update.

The engine was rebuilt: a procedural class became a layered architecture (list → object → step), each layer with
one task and tested on its own.

### Added
- Isolation per step: every step runs in its own session. A short dump, `MESSAGE A/X`, an unhandled `MESSAGE E` or
  a syntax error in a process class becomes a failed step with retry; the run continues.
- The short dump of an aborted step is assigned to the step exactly; the header names the runtime error and its
  cause (for `MESSAGE X` the text of the message), program and error analysis follow as messages.
- Lock per object with a classic lock object shared by the business object and the engine.
- Processing API with one method per use case: `create`, `create_and_process`, `create_and_schedule_bgpf`,
  `create_and_schedule_job`. Scheduling errors of bgPF and jobs reach the caller.
- App Processing Center – Processed Message: errors grouped by cause, resume per group, object page.
- Clean-up job (`ZAJC_PRC_CLEANUP_JOB` / `ZAJT_PRC_CLEANUP_JOB`) with a retention period; objects of a run are
  deleted with the run, failed and open objects stay.
- Run notification: mail to the creator at the end of a run with result and link.
- Error notification is a process of its own (`PRC_ERROR_NOTIFY`) with retry and monitoring: HTML mail with links to
  the objects; send errors are visible and repeated. Notification channels via BAdI `ZPRC_NOTIFICATION_CHANNEL`.
- Test base `ZCL_PRC_TRANSITION_HANDLR_TEST`: test transitions like the engine, without persistence; header via
  `assert_header`. Test doubles for job and bgPF scheduling (injectors `FOR TESTING`).
- Non-transactional projections (e.g. `ZC_PRC_ProcessedObject`): a host app, the app of your business object, includes
  the status and resume of processed objects.
- `ZR_PRC_MessageTP` and `ZC_PRC_MessageTP` are `extensible`; new action `triggerChangedEvent`.
- Findings: every `add_*` method of the message handler has `i_fail_step` (default `abap_true`). With `abap_false`
  an error is a finding – recorded without failing the step, e.g. for a consistency check that reports all errors.
  A transition with findings returns its start state; the step is committed with its changes and stays erroneous
  until it is processed again. Findings with another end state fail the step (`ZPRC_PROCESS_MESSAGE/024`).
- `ZIF_PRC_MESSAGE_HANDLER=>has_failed`: whether the step has failed.
- Simulation runs: the run job decides (`ZCL_PRC_RUN_JOB->is_simulation`, default no – e.g. from a parameter of its
  own; started from an app or scheduled directly). A simulation processes the objects of a run and saves only the
  steps and messages, not the changes. A process allows it with the optional method
  `ZIF_PRC_PROCESS~supports_simulation` and may know no states but START and FINISHED. Every object ends in FINISHED
  after one step, without retry; a run with a process that does not allow simulation is aborted before any object
  exists (`ZPRC_PROCESS_MESSAGE/026`, `/027`). The Runs app shows the flag; the message app leaves simulation objects
  out; the run notification is marked `[SIMULATION]`; simulation objects are not part of the error mail.
- The run job writes a log to its application job: start with the number of objects, all messages of the objects,
  end or reason of the abort (`ZPRC_RUN/012`, `/013`).
- `ZCL_PRC_JOB_SCHEDULER_NAC` (Standard ABAP, released for ABAP Cloud): run jobs may be ABAP Cloud or Standard ABAP,
  also when started from an app via `initiateRun`.
- `ZCL_PRC_RUN_INITIATOR=>schedule_run` has an optional `e_messages` and returns an empty run UUID when it rejects
  the input (before: short dump via `ASSERT`).
- Run app: status "Aborted" with reason, time filter. Starting a run from your own app (`initiateRun`) rejects invalid
  input with a message.
- Processed Objects app: time filter, filter by user, navigation directly to the object page.
- Apps refresh themselves during processing (S/4HANA 2025).
- Texts in English and German; message texts in the logon language, also for objects processed earlier.
- Demo "BAPIs in application jobs": the same chain of BAPIs in a job without and with ABAP-PRC.
- Demo "Consistency check": findings, a run over all unreleased service contracts, check and release from the app.
- Demo service contracts: the adjustment run can be started as a simulation.
- New message `ZPRC_PROCESS_MESSAGE/021` (process loader).

### Changed
- Every E fails the step; only the message handler fails a step; the header of a step is determined in one place;
  a failed step never shows a success message.
- No `ASSERT` any more in the API, the run job and the Run app: messages to the caller or run abort with reason.
- `COMMIT WORK` and `ROLLBACK WORK` also on the error paths: registered updates of a failed step are discarded.
- Queue rule: a successor runs only when all predecessors are finished.
- Parallel work packages per queue or object; run progress per object, visible live in the apps.
- One log per run and package, every message prefixed with its object; logs expire after 28 days.
- An aborted run sends the run notification as well, with the reason of the abort.
- `ZIF_PRC_MESSAGE_HANDLER=>has_errors` returns whether an error has been collected, findings included. Use
  `has_failed` for "the step has failed". Without findings both are equal.
- The test base `ZCL_PRC_TRANSITION_HANDLR_TEST` handles findings like the engine.
- The tables of steps and additional messages on the object page show the newest first.
- The header of a step aborted by a runtime error names the error and its cause – for `MESSAGE X` the
  text of the message.
- Yes/no parameters of the jobs are shown as checkboxes (retry job: `P_IGNR`, "Overrule Resume Scheduling").
- The Fiori apps call their OData service via their own service group, not via `/IWBEP/ALL`.
- German translation of every object with texts – also descriptions of classes, interfaces, packages, access
  controls, ICF nodes, MIME folders, services and BSPs; behavior definitions have none.
- The calculation classes of the CDS views (`ZCL_PRC_MESSAGE_TEXT`, `ZCL_PRC_PROC_OBJ_LINK`) have no static
  dependency on other objects of the processing center.
- Metadata extensions use layer `#PARTNER`; override them with `#CUSTOMER`.
- The message app counts only objects with a current message; groups with 0 stay readable (`HasAffectedObjects`).
- Navigation from the message app to a processed object and from another app to a run opens the object page
  directly (URL with key instead of intent).
- `get_behv_authorization` of the authorization classes uses `if_abap_behv=>t_xflag` (technically identical).
- Code comments and ABAP Doc reviewed and corrected; ABAP Doc on the whole public API.

### Deprecated
- `ZCL_PRC_PROCESSING_API->create_processed_objects`: behavior unchanged, will be removed in a later version. Use
  the methods per use case.

### Fixed
- RAP business objects with own buffers clear them after `ROLLBACK ENTITIES` (`and cleanup`): nothing of a
  rolled-back LUW reaches a later save.
- Texts spread over message variables keep their blanks at the borders of the variables.
- A run can be started from an app (`initiateRun`) with a job template in Standard ABAP. Before, the template was
  rejected (`ZPRC_RUN/010`): the application job framework does not let an ABAP Cloud caller check or schedule a
  Standard ABAP template. Checking and scheduling now go through `ZCL_PRC_JOB_SCHEDULER_NAC` where it is installed
  (on premise).
- `ZCL_PRC_RUN_JOB=>get_range` works for job classes in Standard ABAP (runtime error `GETWA_NOT_ASSIGNED` before).
- The application job of a run shows a log again.
- Starting a run from an app whose job cannot be scheduled in the save no longer fails with a technical error
  ("'' is not an entity", `CX_ABAP_BEHVDESCR`); the app shows the reason (`ZPRC_RUN/009`) and no run is left behind
  in status "planned".
- Errors of user code become visible instead of being corrected silently (e.g. a success message of type E fails
  the step).
- Error mail: objects created today are reported as well.

### Breaking changes

Every change with what to do: [Migration 0.1 → 0.2](docs/migration-0.1-to-0.2.md). In short:

- **Installation:** with the abapGit Installation Kit from four repositories; names of demo and test processes.
- **Authorizations and jobs:** the new object `ZPRC_RUN`, checked by every run job; a new error notification job.
- **Process classes and transitions:** parameters of `ZIF_PRC_PROCESS` and the transition handler; only the message handler
  fails a step, and every error does unless it is a finding.
- **Processing API and runs:** the process name is mandatory, scheduling errors are raised, run jobs implement four new
  methods, run status "Aborted".
- **Business objects, CDS views and tables:** new names ending in `TP`, removed views and columns.
- **Names, types and messages:** parameters `i_`/`e_`/`c_`/`r_`, constants `co_`, header `/025` for short dumps.

## [0.1.0] - 2026-09-20

First public beta release.

### Added
- Process definition and execution runtime
- Monitoring of running and completed processes, down to step and message level per object.
- Retry: automatic retry job for lock and race-condition errors, manual resume on the
  failed step after the root cause has been fixed.
- Installation via abapGit.

### Known limitations

- The public API is not stable. Expect breaking changes in `0.2.0`.
- No migration path between 0.x versions.

<!-- Comparison links. -->
[Unreleased]: https://github.com/brandeis-consulting/abap-prc/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/brandeis-consulting/abap-prc/compare/v0.2.0...v1.0.0
[0.2.0]: https://github.com/brandeis-consulting/abap-prc/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/brandeis-consulting/abap-prc/releases/tag/v0.1.0
