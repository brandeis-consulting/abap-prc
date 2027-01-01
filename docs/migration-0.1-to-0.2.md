# Migration 0.1 → 0.2

Most changes in 0.2.0 break existing code or installations. This page says what to do, grouped by who is affected. If
you update from 0.1 to a version after 0.2.0, also read the breaking changes of the later versions in the
[CHANGELOG](../CHANGELOG.md).

Recommended order:

1. Prepare the system: [before the update](#1-installation-and-delivery).
2. Update with the installation kit: [Installation – Update](installation.md#4-update).
3. Adapt authorizations and jobs.
4. Adapt your code until it has no syntax errors, then check the behavior changes.
5. Run your tests.

## 1 Installation and delivery

| Change | What to do |
| --- | --- |
| Installation with the abapGit Installation Kit 0.2 or newer from four repositories: `abap-prc` and `abap-prc-tools` always, `abap-prc-demo` and `abap-prc-test` optional | install the kit; create a root package and make it the superpackage of your existing packages |
| The repositories no longer contain service groups, authorization default values, launchpad descriptor items and the technical catalog | nothing: the kit creates them |
| Fiori apps call their service via their own service group | activate the service bindings; delete service groups created by table copy (no SU24 registration) and activate the bindings again |
| Process names of the examples `DEMO_`, of the tests `TEST_`; demo process `SRV_CTR_ADJ_RUN` → `DEMO_SRV_CTR_ADJ_RUN`, test processes `PRC_TEST_*` → `TEST_*` | nothing; existing data stays under the old name |

## 2 Authorizations and jobs

| Change | What to do |
| --- | --- |
| **The run job checks `ZPRC_RUN` 01** for its application before it creates the run – also for a template scheduled directly. Without it the job is aborted with `ZPRC_RUN/014`: scheduled directly, there is no run; started from an app with `ZCL_PRC_RUN_INITIATOR`, the run shows "Aborted". Your own call of `initiateRun` without `PRIVILEGED` is rejected with `ZPRC_PROCESS_MESSAGE/003`. | add the job users of all your run jobs to a role with `ZPRC_RUN` 01 for the application |
| Error mail job `ZAJT_PRC_ERROR_MAIL` replaced by Error Notification `ZAJT_PRC_ERROR_NOTIFICATION` | delete the old scheduled job; schedule the new template with `S_PROC` (mandatory); its user needs `ZPRC_PROC` 03 |
| New authorization object `ZPRC_RUN` for runs | add it to the roles of the Run app users (03, 06) and of everyone who starts runs (01) |
| New job Clean-up (`ZAJT_PRC_CLEANUP_JOB`) | schedule it; the job user needs `ZPRC_PROC` 06 and, for runs, `ZPRC_RUN` 06 |
| Notifications are processes (`PRC_ERROR_NOTIFY`, `PRC_RUN_COMPLETED`) | schedule a second retry job for them; give its user `ZPRC_PROC` 16 on both |
| An aborted run sends the run mail as well | switch it off as before with `notify_on_completion` in your run job if not wanted |

See [Authorizations](authorizations.md) and [Jobs](jobs.md).

## 3 Changes that cause syntax errors in your code

(Test classes not included.)

| Where in your code | Change | What to do |
| --- | --- | --- |
| Process class (`ZIF_PRC_PROCESS`) | parameters `iv_`/`rv_` → `i_`/`r_` | rename the parameters in the method bodies |
| Process class | `get_transition_handler` returns `REF TO zif_prc_transition_handler` | type variables and return values with the interface |
| Transition | `perform_transition` returns the next state via `RETURNING` | adapt the signature usage and the assignment |
| Transition | log methods and `close_failed` removed | remove the calls; report messages via the message handler |
| Transition | parameters of `initialize` typed via `ZI_` | align your variables when calling or redefining |
| Transition (interface implemented directly) | `get_message_prefix_for_log` without `DEFAULT IGNORE` | implement the method or inherit from `ZCL_PRC_TRANSITION_HANDLR_BASE` |
| Transition | new method `sy_message( )` in the base class | rename an own method with the same name |
| Transition / message handler | `get_header( )` removed | remove the call |
| Transition | `ZCX_PRC_UNIT_OF_WORK_FAILED` is `CREATE PRIVATE` | replace `RAISE EXCEPTION NEW …` by an error via the message handler |
| Engine (internal) | `ZIF_PRC_PROCESSING_STEP~EXECUTE` raises `CX_ABAP_LOCK_FAILURE`; a missing lock object dumps with it instead of `CX_SY_NO_HANDLER` | only if you implement or call this interface yourself: add the exception to your implementation or catch it |
| Message handler | `create_message_handler` is private | do not create handlers yourself; in tests use `ZCL_PRC_MSG_HANDLER_FOR_TEST=>create( )` |
| Message handler | `i_fail_on_error_message` removed | remove the parameter from the call |
| Own implementation of `ZIF_PRC_MESSAGE_HANDLER` (e.g. test double) | new method `has_failed` | implement it |
| Own implementation of `ZIF_PRC_JOB_SCHEDULER` (e.g. test double) | new methods `can_schedule`, `get_template_parameters` | implement them |
| Processing API | the process name (`processName`) is mandatory | fill it for every object you create |
| Run job (`ZCL_PRC_RUN_JOB`) | implement `select`, `get_process`, `get_application_name`, `get_parameters`; old abstract methods, attributes `mt_*`/`mv_*`, `set_total_number`, `execute`, `execute_synchronously` removed | rebuild your job on these four methods |
| Run job | execution type (parameter and constant) removed | remove its use |
| EML on the business objects | `ZR_PRC_ProcessedObject` / `Run` / `Message` are no longer business objects | switch to `ZR_PRC_ProcessedObjectTP`, `ZR_PRC_RunTP`, `ZR_PRC_MessageTP` |
| CDS / SELECT | app projections `ZC_…` → `ZC_…TP`; non-transactional `ZC_` views changed; `ZR_PRC_RunErrors` / `ZR_PRC_RunSuccess` deleted | switch to the new views or `ZR_PRC_RunProgress` |
| SELECT on tables | columns removed from `ZPRC_RUN` (`LOG_HANDLE`, `NUMBER_OF_ERRORS`, `NUMBER_OF_SUCCESS`, `CURRENTLY_PROCESSED_NUMBER`, `RUN_IN_BACKGROUND`); step header columns removed from `ZPRC_PROC_STEP` | read via the `ZI_` views |
| Classes | `ZCL_PRC_PROC_OBJ_STEPS` deleted | nothing (was unused) |
| `ZCL_PRC_MESSAGE_TEXT=>translate` | returns `string` instead of `ZPRC_MESSAGE_TEXT` | adapt the receiving variable |
| Public API (run initiator, run job, processing API, job classes) | parameters `i_`/`e_`/`c_`/`r_`, constants `co_` | rename parameters and constants in the call |
| Job classes | parameter constants in `co_parameter`, values unchanged | access them via the structure; scheduled jobs are not affected |
| Framework | scenario-specific constants (application name, job template) removed | define them in your own job |
| Public table types | some use `WITH EMPTY KEY` instead of `WITH DEFAULT KEY` (`ZIF_PRC_MESSAGE_HANDLER=>tt_bapiret2` unchanged) | adapt key access, `SORT` and `DELETE ADJACENT DUPLICATES` (`BY table_line`) |

## 4 Behavior changes without syntax error

| Change | What to check |
| --- | --- |
| Every message of type E, A or X fails the step – also an E in `REPORTED` of EML without `FAILED` | RAP processes that ignored such messages now fail; report expected errors as findings (`i_fail_step = abap_false`) |
| No default success message from the base class; the engine writes `ZPRC_PROCESS_MESSAGE/017` | return your own success message if you need one – type S, I or W; E, A or X fails the step (023) |
| `has_errors` is also true for findings | use `has_failed` where you mean "the step has failed" |
| `process_asynchronously_bgpf` / `_job` raise `CX_BGMC` / `CX_APJ_RT` | add a `CATCH` (otherwise syntax warning, short dump in case of an error) |
| `create_processed_objects` is deprecated | move to `create`, `create_and_process`, `create_and_schedule_bgpf` or `create_and_schedule_job`; in a transition never `create_and_process` (see [golden rules](golden-rules.md)) |
| Resume fails on save if bgPF cannot be scheduled | handle the error in your host app |
| `initiateRun` returns the `%cid` of the caller in `mapped` (before: the job name) and rejects invalid templates and parameters | adapt the evaluation of `mapped` |
| If the job of a new run cannot be scheduled in the save, the run is not saved: `failed-run`, `ZPRC_RUN/009` in `reported-run` (before: `reported-%other`) | EML callers read the message from the run |
| Run status "Aborted" (`AB`); `NumberOfSuccess` counts headers other than E | adapt own evaluations of runs |
| Short dump: header `ZPRC_PROCESS_MESSAGE/025` instead of 018, no 011 (both messages deleted). The texts of 002 and 017 speak of "step"; 017 has no variable | tests that expect 018/011 expect 025 now |
| New field `MessageTextTranslated` in the `ZC_` views; `MessageText` is not displayed | use the translated field in own UIs |
| Metadata extensions in layer `#PARTNER` | override with `#CUSTOMER` |
