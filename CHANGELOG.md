# Changelog

All notable changes to ABAP-PRC are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

> **While the major version is 0, minor releases may contain breaking changes.**
> Read the `Breaking changes` section of every version between your current one and
> the target before upgrading.

## [Unreleased]

### Fixed

- Demo *Equipment*: copying an equipment no longer dumps with a duplicate key, and creating an equipment
  after a copy works again (demo repository, on `main`).

### Changed

- Demo data: `ZCL_PRC_DEMO_COMMON_INIT` creates 50 service contracts instead of 20 (demo repository, on `main`).
- Documentation: authorization of the retry job for the first processing, recipient of the run mail, business
  catalog for roles, feedback instead of contributions.

## [0.2.0] - 2026-12-10

> **Upgrading from 0.1.0?** Read the [breaking changes](#breaking-changes) and the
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
- Non-transactional projections (e.g. `ZC_PRC_ProcessedObject`) to embed status and resume of processed objects in
  your own apps.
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
- Run app: status "Aborted" with reason, time filter. Starting a run from a host app (`initiateRun`) rejects invalid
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

What changed; what to do for each change: [Migration 0.1 → 0.2](docs/migration-0.1-to-0.2.md).

#### Installation and delivery
- Installation with the [ABAP Installation Kit](https://github.com/brandeis-consulting/abapgit-installation-kit)
  0.2 or newer from four repositories: `abap-prc` (core) and `abap-prc-tools` always, `abap-prc-demo` and
  `abap-prc-test` optional. The kit reads `installer/installation-descriptor.json`.
- The repositories no longer contain service groups (G4BA), authorization default values (SUSH), launchpad app
  descriptor items (LADI) or the technical catalog; the kit creates them.
- Process names of the examples start with `DEMO_`, of the tests with `TEST_` (`SRV_CTR_ADJ_RUN` →
  `DEMO_SRV_CTR_ADJ_RUN`, `PRC_TEST_*` → `TEST_*`); old data keeps the old name.

#### Authorizations and jobs
- New authorization object `ZPRC_RUN` for runs (01 start, 02 technical, 03 display, 06 delete).
- The run job checks `ZPRC_RUN` 01 for its application before it creates the run, also for a template scheduled
  directly. Without it the job is aborted (`ZPRC_RUN/014`): scheduled directly, no run is created; started via
  `initiateRun`, the run shows "Aborted".
- The error mail job `ZAJC_PRC_ERROR_MAIL` / `ZAJT_PRC_ERROR_MAIL` is replaced by Error Notification (via Mail),
  `ZAJC_PRC_ERROR_NOTIFICATION` / `ZAJT_PRC_ERROR_NOTIFICATION`, with mandatory `S_PROC`.

#### Process and transition
- `ZIF_PRC_PROCESS`: parameters renamed to `i_`/`r_`; `get_transition_handler` returns
  `REF TO zif_prc_transition_handler`; `perform_transition` returns the next state via `RETURNING r_new_state`.
- Transition handler: log methods and `close_failed` removed; parameters of `initialize` typed via the `ZI_` views;
  `get_message_prefix_for_log` has no `DEFAULT IGNORE` any more.
- The base class `ZCL_PRC_TRANSITION_HANDLR_BASE` returns no default success message (the engine sets
  `ZPRC_PROCESS_MESSAGE/017`) and has a new protected method `sy_message( )`. A success message of type E, A or X
  fails the step (`ZPRC_PROCESS_MESSAGE/023`).
- `ZCX_PRC_UNIT_OF_WORK_FAILED` is `CREATE PRIVATE`: only the message handler fails a step.
- `ZIF_PRC_PROCESSING_STEP~EXECUTE` (engine-internal) additionally raises `CX_ABAP_LOCK_FAILURE`; the short dump of a
  missing lock object is `CX_ABAP_LOCK_FAILURE` instead of `CX_SY_NO_HANDLER`.

#### Message handler
- `ZCL_PRC_MESSAGE_HANDLER=>create_message_handler` is private.
- `i_fail_on_error_message` is removed: every message of type E, A or X fails the step – also an E in `REPORTED` of
  EML without `FAILED` – except as a finding.
- `get_header( )` is removed.
- `ZIF_PRC_MESSAGE_HANDLER` has a new method `has_failed`; `has_errors` now includes findings.

#### Processing API
- The process name (`processName`) is mandatory when you create processed objects.
- `process_asynchronously_bgpf` / `process_asynchronously_job` raise `CX_BGMC` / `CX_APJ_RT` instead of silently
  tolerating scheduling errors.
- Resume (`resumeProcessing`) fails on save if bgPF cannot be scheduled.

#### Run
- A run job implements `select`, `get_process`, `get_application_name` and `get_parameters`. The old abstract
  methods, the attributes `mt_*`/`mv_*`, `set_total_number`, `execute`, `execute_synchronously` and the execution type
  are removed (entry point `if_apj_rt_exec_object~execute`).
- New run status "Aborted" (`AB`). `NumberOfSuccess` counts headers other than E.
- `initiateRun` returns the `%cid` of the caller in `mapped` (before: the job name) and rejects invalid templates
  and parameters.
- If the job of a new run cannot be scheduled in the save, the run is not saved (`failed-run`, whole LUW
  discarded); `ZPRC_RUN/009` is reported in `reported-run` instead of `reported-%other`.
- `ZIF_PRC_JOB_SCHEDULER` has two new methods, `can_schedule` and `get_template_parameters`.

#### Business objects, CDS views and tables
- Business objects renamed: `ZR_PRC_ProcessedObject`, `ZR_PRC_Run`, `ZR_PRC_Message` → `ZR_PRC_ProcessedObjectTP`,
  `ZR_PRC_RunTP`, `ZR_PRC_MessageTP`. The old `ZR_` views are read-only views now.
- App projections `ZC_…` → `ZC_…TP`; the non-transactional `ZC_` views changed; `ZR_PRC_RunErrors` and
  `ZR_PRC_RunSuccess` are deleted (now in `ZR_PRC_RunProgress`).
- Columns removed from `ZPRC_RUN` (`LOG_HANDLE`, `NUMBER_OF_ERRORS`, `NUMBER_OF_SUCCESS`,
  `CURRENTLY_PROCESSED_NUMBER`, `RUN_IN_BACKGROUND`) and the step header columns from `ZPRC_PROC_STEP`.
- New field `MessageTextTranslated` in all `ZC_` views; the stored `MessageText` is not displayed.
- `ZCL_PRC_PROC_OBJ_STEPS` is deleted; `ZCL_PRC_MESSAGE_TEXT=>translate` returns `string`.

#### Names, constants and types
- Public API names follow one convention: parameters `i_`/`e_`/`c_`/`r_`, constants `co_`.
- Job parameter constants are grouped in a structure `co_parameter` per job; their values are unchanged.
- Scenario-specific constants (application name, job template) are removed from the framework.
- Some public table types use `WITH EMPTY KEY` instead of `WITH DEFAULT KEY` (`ZIF_PRC_MESSAGE_HANDLER=>tt_bapiret2`
  unchanged).

#### Messages
- A step aborted by a short dump has the header `ZPRC_PROCESS_MESSAGE/025` "Runtime error …" instead of 018;
  messages `/011` and `/018` are deleted. The texts of 002 and 017 speak of "step"; 017 has no variable.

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
[Unreleased]: https://github.com/brandeis-consulting/abap-prc/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/brandeis-consulting/abap-prc/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/brandeis-consulting/abap-prc/releases/tag/v0.1.0
