# Authorizations and job setup

For **developers** who build a process, a run or a host app with ABAP-PRC. You maintain a few SU24 values yourself and
order roles and jobs from your basis admin. The two examples show exactly what to order; replace the demo names with
yours.

1. [The two authorization objects](#1-the-two-authorization-objects)
2. [Example 1: a new process](#2-example-1-a-new-process)
3. [Example 2: a new run with a Fiori app](#3-example-2-a-new-run-with-a-fiori-app)
4. [SU24 values](#4-su24-values)
5. [Set up the jobs](#5-set-up-the-jobs)
6. [Check that it works](#6-check-that-it-works)

*Documented to the best of our knowledge, without warranty or liability as set out in the [MIT License](../LICENSE).
Your own authorization concept takes precedence; check the roles in your system.*

## 1 The two authorization objects

- **`ZPRC_PROC`**, field `ZPRCNAME` = process name, which `get_process_name` of your process class returns.
- **`ZPRC_RUN`**, field `ZPRCRUNAPP` = run name, which `get_application_name` of your run job returns.

| `ACTVT` | `ZPRC_PROC` allows | `ZPRC_RUN` allows |
| --- | --- | --- |
| 01 | – | start a run |
| 03 | see the objects of the process with messages, input data and mail address | see the runs with creator and selection values |
| 16 | resume failed objects; the retry job: process objects | – |
| 06 | delete objects | delete runs, together with `ZPRC_PROC` 06 for their objects |

In the apps, 16 and 06 work only together with 03 of the same authorization object. Activities 01 and 02 of `ZPRC_PROC` and 02 of `ZPRC_RUN` are only for
code that calls the business objects of ABAP-PRC by EML: [What your own code
needs](building-an-application.md#what-your-own-code-needs).

- **The API does not check.** `ZCL_PRC_PROCESSING_API` creates and processes objects for every caller: check your
  business authorization before you call it. The apps and the jobs do check, each the user it runs under, also the retry
  job that the API method `create_and_schedule_job` starts.
- **Steps run under the user who triggers them:** whoever saves the business object, resumes it or starts the run, or
  the user a job runs under. Each of them needs the business authorizations your steps check.
- **Concrete names, never `*` in production.** `*` is acceptable only in a development or trial system. A prefix such as
  `ZSD_*` works if your names follow a convention.
- **A missing or empty name causes no error in lists and jobs:** the lists of the apps are empty, and the three jobs of
  ABAP-PRC skip the objects. A resume without authorization is refused, a run without authorization aborted or refused.
- **03 can show [personal data](operations.md#personal-data). 06 deletes:** give it only to the few who may delete.

## 2 Example 1: a new process

Assume `DEMO_EQUI_ASSIGN_CONTRACT` is your new process: it assigns a new equipment to a service contract. Your app, here
*Demo: Equipment*, creates the processed object when the user saves, and ABAP-PRC processes it in the background (bgPF).

**In SU24** you maintain nothing: the app only creates objects.

**Order three roles from your basis admin:**

| Role for | Role menu | `ZPRC_PROC` for `DEMO_EQUI_ASSIGN_CONTRACT` |
| --- | --- | --- |
| Business users | apps *Demo: Equipment*, *Processed Object*, *Processed Message* | `ACTVT` 03, 16 |
| The user the jobs run under | jobs `ZAJC_PRC_RETRY_JOB`, `ZAJC_PRC_CLEANUP_JOB` | `ACTVT` 16, 06 |
| You, in the development system | all of these, and the SAP app *Application Jobs* | `ACTVT` 03, 16, 06 |

All three also need the business authorizations your steps check, e.g. to change a contract. The demo checks nothing.
Also name the technical catalog that contains your app.

- **In PFCG** the menu entries propose `ZPRC_PROC` with an empty name: the admin enters the process name. The clean-up
  job also proposes `ZPRC_RUN`: the admin deactivates it, there is no run.
- **Users who only save** an equipment need the app and the business authorizations, but no `ZPRC_PROC`. Users who only
  display get 03 without 16 and need no business authorizations.
- **Order two jobs** for the user the jobs run under: the retry job with *Process Name* = `DEMO_EQUI_ASSIGN_CONTRACT`,
  and the clean-up job. Templates and intervals: [Set up the jobs](#5-set-up-the-jobs).
- **Your process sends error mails**, because your code passes `mailAddress` when it creates the object? Then the user
  the jobs run under also needs the job `ZAJC_PRC_ERROR_NOTIFICATION` in the role menu, `ZPRC_PROC` 03 for
  `DEMO_EQUI_ASSIGN_CONTRACT`, and `ZPRC_PROC` 16 and 06 for `PRC_ERROR_NOTIFY`, the process that sends the mail. Order
  the error notification job with *Process Name* = `DEMO_EQUI_ASSIGN_CONTRACT`, too, and the retry job a second time with
  *Process Name* = `PRC_ERROR_NOTIFY`, which repeats failed mails.

## 3 Example 2: a new run with a Fiori app

Assume `DEMO_RATE_ADJUSTMENT` is your new run: it adjusts the rates of many service contracts, each as one object of the
process `DEMO_SRV_CTR_ADJ_RUN`. Users start it in your app, here *Demo: Service Contracts*. Your run job has the job
catalog entry `ZAJC_PRC_DEMO_ADJUST_RUN`.

**In SU24** you maintain `ZPRC_RUN` with `ACTVT` 01 and `ZPRCRUNAPP` = `DEMO_RATE_ADJUSTMENT` twice: for the service
group of the app (`R3TR` `G4BA` `ZUI_PRC_DEMO_SRVCTR_O4`) and for the job catalog entry of the run job (`R3TR` `SAJC`
`ZAJC_PRC_DEMO_ADJUST_RUN`). For the demo, the kit has done this.

**Order three roles from your basis admin:**

| Role for | Role menu | `ZPRC_RUN` for `DEMO_RATE_ADJUSTMENT` | `ZPRC_PROC` for `DEMO_SRV_CTR_ADJ_RUN` |
| --- | --- | --- | --- |
| Business users | apps *Demo: Service Contracts*, *Run*, *Processed Object*, *Processed Message*; job `ZAJC_PRC_DEMO_ADJUST_RUN` | `ACTVT` 01, 03 | `ACTVT` 03, 16 |
| The user the jobs run under | jobs `ZAJC_PRC_RETRY_JOB`, `ZAJC_PRC_CLEANUP_JOB` | `ACTVT` 06 | `ACTVT` 16, 06 |
| You, in the development system | all of these, and the SAP app *Application Jobs* | `ACTVT` 01, 03, 06 | `ACTVT` 03, 16, 06 |

All three also need the business authorizations your steps check. The demo checks nothing. Also name the technical catalog
that contains your app.

- **The run job runs under the user who starts the run.** So the business users have the run job in the role menu. They
  get the mail at the end of the run and need a mail address in their user.
- **The mail at the end of the run** is a process of its own, `PRC_RUN_COMPLETED`: the user the jobs run under also
  needs `ZPRC_PROC` 16 and 06 for it. Order the retry job a second time with *Process Name* = `PRC_RUN_COMPLETED`, which
  repeats failed mails. Leave both out if your run job returns `abap_false` in `notify_on_completion`.
- **In PFCG** `ZPRC_RUN` 01 is proposed with the run name from SU24, everything else with an empty name: the admin
  enters the names. The demo app starts a second run, so `DEMO_CONS_CHECK` is proposed as well.
- **Order two jobs** for the user the jobs run under: the retry job with *Process Name* = `DEMO_SRV_CTR_ADJ_RUN`, and
  the clean-up job: [Set up the jobs](#5-set-up-the-jobs). Objects of a run get no error mail, so the error notification
  job is not needed.

## 4 SU24 values

### Delivered with ABAP-PRC

The [abapGit Installation Kit](https://github.com/brandeis-consulting/abapgit-installation-kit) creates these default
values from the [installation descriptor](../installer/installation-descriptor.json). With abapGit alone they are
missing, as is the launchpad content. The names are proposed empty.

| App or job | Menu entry in PFCG | `ZPRC_PROC` | `ZPRC_RUN` |
| --- | --- | --- | --- |
| *Processed Object* | `G4BA` `ZUI_PRC_PROCESSED_OBJECT_O4` | 03, 16 | – |
| *Processed Message* | `G4BA` `ZUI_PRC_PROCESSED_MESSAGES_O4` | 03, 16 | – |
| *Run* | `G4BA` `ZUI_PRC_RUN_O4` | 03, 16 | 03 |
| Retry job | `SAJC` `ZAJC_PRC_RETRY_JOB` | 16 | – |
| Error notification job | `SAJC` `ZAJC_PRC_ERROR_NOTIFICATION` | 03 | – |
| Clean-up job | `SAJC` `ZAJC_PRC_CLEANUP_JOB` | 06 | 06 |

- **A job comes into a role by its job catalog entry** (`SAJC`), not by its job template. The entry brings `S_START`.
- **The three apps** are in the technical catalog `ZABAP_PROCESSING_CENTER`. For your users, reference them and your own
  app in a business catalog of your own ([Fiori apps](apps.md#overview)).
- **Update from 0.2.0:** [clean up SU24](installation.md#4-update) before you run the kit. Otherwise its old values, `*`
  and 06, come back into your roles.
- **After every update of ABAP-PRC,** have your roles merged again: the default values can have changed.
- **The role `ZABAP_PROCESSING_CENTER`** of the kit is a quick start for a development or trial system, not a role for
  your users: [Installation – Role](installation.md#role).

### Your host app

A [host app](apps.md#include-processed-objects-in-a-host-app) is the app of your business object; it can include the
processed objects of ABAP-PRC. Maintain for its service group (`R3TR` `G4BA`), with your concrete names:

| The host app | SU24 values | Demo app |
| --- | --- | --- |
| only creates objects | none | *Demo: Equipment* |
| shows processed objects | `ZPRC_PROC` 03 | – |
| shows and resumes them | `ZPRC_PROC` 03, 16 | *Demo: Inbound Equipment* |
| starts a run | `ZPRC_RUN` 01, also for the job catalog entry of the run job | *Demo: Service Contracts* |

If your code calls the business objects of ABAP-PRC by EML or schedules the retry job itself: [What your own code
needs](building-an-application.md#what-your-own-code-needs).

## 5 Set up the jobs

The jobs are scheduled in each system, in the app *Application Jobs*. **A job processes only what the user it runs under
is authorized for.** Give your basis admin the names of your processes and runs and this table; the intervals are
suggestions. What each job does: [Jobs](jobs.md).

| Job template | Interval | Parameters | The user needs |
| --- | --- | --- | --- |
| `ZAJT_PRC_RETRY_JOB` | every 5 minutes | *Process Name*: your processes | `ZPRC_PROC` 16 for them |
| `ZAJT_PRC_RETRY_JOB` a second time, for failed mails | hourly | *Process Name*: `PRC_ERROR_NOTIFY`, `PRC_RUN_COMPLETED` | `ZPRC_PROC` 16 for these two |
| `ZAJT_PRC_ERROR_NOTIFICATION`, only with error mails | daily | *Process Name*: your processes, never empty | `ZPRC_PROC` 03 for them |
| `ZAJT_PRC_CLEANUP_JOB` | daily at night | *Retention period (days)*: 28 or your period | `ZPRC_PROC` 06 for your processes and the two of the mails, `ZPRC_RUN` 06 for your runs |
| your run job, if it also runs on a schedule | as you decide | as you decide | `ZPRC_RUN` 01 for its run name |

- **Business authorizations:** the user the jobs run under needs those of your steps, because the retry job runs them.
- **Mail address:** the user needs one. It is the sender of the mails these jobs send ([Operations –
  Mails](operations.md#mails)).
- **A new process or run:** its name goes into the role of this user and, where filled, into *Process Name*. Otherwise
  the jobs skip it without a message. From then on the clean-up job that is already scheduled deletes its finished
  objects, too, after the retention period of that job.
- **Scheduling for another user:** whoever schedules a job needs `S_START` for its job catalog entry. If the job is to
  run under another user, that user needs it, too, and whoever schedules also needs `S_APJ_NAM` with `ACTVT` 01,
  `BTCUNAME` = the user the job runs under and `JCENAME` = the job catalog entry.
- **The mails cannot be separated by process:** whoever has `ZPRC_PROC` for `PRC_ERROR_NOTIFY` or `PRC_RUN_COMPLETED`
  has it for the mails of all processes and runs. Give 03, and 16 to resume, only to support users who may see all
  mails: they contain mail addresses, object IDs and error messages.
- **In a development system,** schedule the retry job only to test retries, and only for your own processes. The other
  jobs are optional there.

## 6 Check that it works

Test with a user without `SAP_ALL`. For a failed object, use the demo process `DEMO_SRV_CTR_ADJ_RUN` ([Look at an
error](getting-started.md#4-look-at-an-error)) and add its name to the test roles. For the error mail you need a failed
object of your own process with a mail address.

| As | Do this | If it does not work |
| --- | --- | --- |
| Business user | open *Processed Object*, for a run also *Run* | empty list, no message: 03 or the name is missing |
| Business user | resume a failed object | not possible: `ZPRC_PROC` 16 is missing, or the object is finished, locked, or its *Process From* is in the future |
| Business user | start the run in your app | `ZPRC_RUN/010`: the job template does not exist, or `S_START` for the run job is missing. Run aborted with `ZPRC_RUN/014`, or start rejected with `ZPRC_PROCESS_MESSAGE/003`: `ZPRC_RUN` 01 is missing |
| User the jobs run under | run the retry job for a failed object whose next retry time has passed | no error, but the object has no new step: `ZPRC_PROC` 16 is missing, or the process is not in *Process Name* |
| User the jobs run under | run the clean-up job with *Simulate (count only)* | the log of the job in *Application Jobs* counts fewer objects than expected: `ZPRC_PROC` 06 or `ZPRC_RUN` 06 is missing, or the objects belong to a run that has not ended or has open, failed or recently changed objects |
| User the jobs run under | run the error notification job for a failed object with a mail address | no mail: `ZPRC_PROC` 03 or the process in *Process Name* is missing. Or the mail failed: a user with `ZPRC_PROC` 03 for `PRC_ERROR_NOTIFY` sees it in *Processed Object* |
| Whoever schedules for another user | schedule the retry job for that user | refused with `APJ_RT/107`: `S_APJ_NAM` for that user or this job is missing, or `S_START` of that user for the job |
