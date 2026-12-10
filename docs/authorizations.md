# Authorizations

## Principles

- **Two authorization objects**, both with `ACTVT`:

  | Object | Field | Value |
  | --- | --- | --- |
  | `ZPRC_PROC` | `ZPRCNAME` | process name (`co_process_name` of the process class) |
  | `ZPRC_RUN` | `ZPRCRUNAPP` | application name of a run |

- **Always grant concrete process and application names, never `*`.** Maintain them in PFCG, in the role of the
  respective user group. The apps come with a business catalog – see [Role maintenance](#role-maintenance).
- **The engine checks nothing; apps and jobs check.** A job checks like the app that does the same: the run job like
  `initiateRun` (`ZPRC_RUN` 01), the retry job like resume (`ZPRC_PROC` 16), the clean-up job like deleting (06), the
  error mail job via the access control of the views (03).
- **Whoever creates, processes – except in a job.** Creating an object (01) includes its first processing directly
  or via bgPF. Objects processed by a job – created with `create` or `create_and_schedule_job` – are processed by the
  retry job, which checks `ZPRC_PROC` 16 of its user, also for the first processing. Triggering an object again
  (resume, retry job) is a separate task – typically for support – and needs 16.
- Scheduling job templates is additionally checked by the application job framework (`S_APJ_*`, per catalog and
  template).

## Activities

| Activity | `ZPRC_PROC` (per process) | `ZPRC_RUN` (per application) |
| --- | --- | --- |
| 01 Create | create processed objects via the RAP action `createProcessedObject` (precheck) | start a run: `create`, `initiateRun` (host apps, API) and every run job |
| 02 Change | technical (update, `triggerChangedEvent`), not needed for users | technical |
| 03 Display | apps; selection of the error mail job (access control of the views) | Run app |
| 06 Delete | delete in the apps, clean-up job | delete runs in the Run app, clean-up job |
| 16 Execute | resume (Processed Object app, Processed Message app), retry job | – |

`ZCL_PRC_PROCESSING_API` does not check authorizations. The RAP action `createProcessedObject` without
`PRIVILEGED` checks `ZPRC_PROC` 01.

## Who needs what

The technical names of the apps (app ID, BSP, intent, service) are in [Fiori apps](apps.md#overview), those of the
jobs (catalog entry, template) in [Jobs](jobs.md).

### Processing Center without runs

| App / job | Standard | Expert (additionally) |
| --- | --- | --- |
| **App Processing Center – Processed Object**: monitor objects, resume | `ZPRC_PROC` 03, 16 | `ZPRC_PROC` 06 |
| **App Processing Center – Processed Message**: errors grouped, resume per group | `ZPRC_PROC` 03, 16 | – |
| **Retry Job**: process due and failed objects | `ZPRC_PROC` 16 | – |
| **Error Notification (via Mail)** | `ZPRC_PROC` 03 | – |
| **Clean-up Job**: delete old objects | `ZPRC_PROC` 06 | – |
| **Your own host app** (not part of ABAP-PRC): resume from your app via the non-transactional projection `ZC_PRC_ProcessedObject` | `ZPRC_PROC` 16 | – |
| **Your own code** (not part of ABAP-PRC): create objects via the RAP action `createProcessedObject` or `ZCL_PRC_PROCESSING_API` | – (the API does not check; the action without `PRIVILEGED`: `ZPRC_PROC` 01) | – |

### Additionally with runs

| App / job | Standard | Expert (additionally) |
| --- | --- | --- |
| **App Processing Center – Run**: monitor runs (runs are started by host apps and jobs, not by this app) | `ZPRC_RUN` 03 | `ZPRC_RUN` 06 |
| **Your own app that starts a run** (not part of ABAP-PRC, e.g. demo Service Contracts) via the action `initiateRun` or `ZCL_PRC_RUN_INITIATOR` | `ZPRC_RUN` 01 | – |
| **Your own run job** (not part of ABAP-PRC; ABAP Cloud or Standard ABAP) | `ZPRC_RUN` 01 for the application – also when scheduled directly (creating and processing are privileged after that check) | – |
| **Clean-up Job**: delete runs | additionally `ZPRC_RUN` 06 – without it, the runs of the application and their objects stay | – |

### Notifications

The error mail (`PRC_ERROR_NOTIFY`) and the run mail (`PRC_RUN_COMPLETED`) are processes of their own:

- The error mail job checks nothing itself; through the access control it only sees processes its user may display
  (`ZPRC_PROC` 03). The mail process then reads privileged; the recipient is the mail address of the object.
- The run mail is a technical part of the run (privileged); the recipient is the user the run job runs under – whoever started the run from an app, or the job user of a scheduled job.
- To display them you need `ZPRC_PROC` 03, to process them again (resume or retry job) `ZPRC_PROC` 16 on
  `PRC_ERROR_NOTIFY` and `PRC_RUN_COMPLETED`. **Give the retry job user 16 on both**, otherwise failed mails are not
  repeated.

## Template roles

ABAP-PRC delivers no roles for your users.

**Developer role (quick start).** The installation kit can create the role `ZABAP_PROCESSING_CENTER`
([how](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/install-a-project.md)). It
takes the SU24 values of the apps in the catalog, with `*` for the names:

| Object | `ACTVT` | Name field |
| --- | --- | --- |
| `ZPRC_PROC` | 03, 06, 16 | `ZPRCNAME` = `*` |
| `ZPRC_RUN` | 03, 06 | `ZPRCRUNAPP` = `*` |
| `ZPRC_RUN` (with the demo) | 01 | `ZPRCRUNAPP` = `DEMO_RATE_ADJUSTMENT`, `DEMO_CONS_CHECK` (the runs the app *Demo: Service Contracts* starts) |

**User roles.** Suggested roles – never `*`: every role names its processes and applications and the activities
explicitly:

| Role | Apps | `ZPRC_PROC` `ACTVT` | `ZPRC_RUN` `ACTVT` |
| --- | --- | --- | --- |
| Display | Processed Object, Processed Message, Run | 03 | 03 |
| Business user per process | as above, plus resume | 03, 16 | 03 |
| Support / IT | as above, plus delete | 03, 06, 16 | 03, 06 |
| Technical job user | – | 16 (retry), 03 (error mail), 06 (clean-up) – incl. `PRC_ERROR_NOTIFY`, `PRC_RUN_COMPLETED` for retry | 01 (own run jobs), 06 (clean-up) |

Users who start runs from your own app additionally need `ZPRC_RUN` 01 for that application.

Example with the two standard demos – rate adjustment run and equipment assignment –, business user:

| Object | `ACTVT` | Name field |
| --- | --- | --- |
| `ZPRC_PROC` | 03, 16 | `ZPRCNAME` = `DEMO_SRV_CTR_ADJ_RUN`, `DEMO_EQUI_ASSIGN_CONTRACT` |
| `ZPRC_RUN` | 01, 03 | `ZPRCRUNAPP` = `DEMO_RATE_ADJUSTMENT` |

The retry job user of the same system: `ZPRC_PROC` 16 with `ZPRCNAME` = `DEMO_SRV_CTR_ADJ_RUN`, `DEMO_EQUI_ASSIGN_CONTRACT`, `PRC_ERROR_NOTIFY`,
`PRC_RUN_COMPLETED`.

## SU24 default values

The installation kit maintains these values in your system
([installation kit](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/install-a-project.md)).
The proposals for the process and application names (`ZPRCNAME`, `ZPRCRUNAPP`) are `*`: replace them in every role
with concrete names.

| Application (type) | `S_START` | `ZPRC_PROC` (`ACTVT`) | `ZPRC_RUN` (`ACTVT`) |
| --- | --- | --- | --- |
| `ZUI_PRC_RUN_O4` (OData V4) | yes | 03, 06, 16 | 03, 06 |
| `ZUI_PRC_PROCESSED_OBJECT_O4` (OData V4) | yes | 03, 06, 16 | – |
| `ZUI_PRC_PROCESSED_MESSAGES_O4` (OData V4) | yes | 03, 16 | – |
| `ZAJC_PRC_RETRY_JOB` (job catalog) | yes | 16 | – |
| `ZAJC_PRC_ERROR_NOTIFICATION` (job catalog) | yes | 03 | – |
| `ZAJC_PRC_CLEANUP_JOB` (job catalog) | yes | 06 | 06 |

SU24 finds an OData V4 service only after its binding has been activated regularly. The Run app does not start runs
(its projection offers only read and delete) – `ZPRC_RUN` 01 is needed by whoever starts a run via a host app, the
API or a run job.

Demo and test repository (from the same descriptor, with concrete names):

| Application (type) | `S_START` | `ZPRC_PROC` (`ACTVT`, name) | `ZPRC_RUN` (`ACTVT`, name) |
| --- | --- | --- | --- |
| `ZUI_PRC_DEMO_BR_ACTION_O4`, `ZUI_PRC_DEMO_BR_PPPRC_O4` (OData V4) | yes | 03, `DEMO_BAPI_RAP` | – |
| `ZUI_PRC_DEMO_SRVCTR_O4` (OData V4) | yes | – | 01, `DEMO_RATE_ADJUSTMENT`, `DEMO_CONS_CHECK` |
| other demo services `ZUI_PRC_DEMO_*` (OData V4) | yes | – | – |
| `ZAJC_PRC_DEMO_BJ_PRC_JOB` (job catalog) | yes | – | 01, `DEMO_BAPI_JOB` |
| `ZAJC_PRC_DEMO_CONS_CHECK` (job catalog) | yes | – | 01, `DEMO_CONS_CHECK` |
| `ZAJC_PRC_DEMO_ADJUST_RUN` (job catalog) | yes | – | 01, `DEMO_RATE_ADJUSTMENT` |
| `ZAJC_PRC_DEMO_BJ_PLAIN_JOB` (job catalog) | yes | – | – |
| `ZAJC_PRC_TEST_NAC_RUN_JOB` (job catalog, test) | yes | – | 01, `TEST_RUN` |

## Role maintenance

In PFCG: add the business catalog `ZBC_ABAP_PROCESSING_CENTER` (created by the kit in the step *Basis*; use it or
copy it) – or the apps of the technical catalog `ZABAP_PROCESSING_CENTER` in a business catalog of your own – and
the service groups to the role menu, derive the
authorizations from the SU24 values and maintain concrete process and application names.
