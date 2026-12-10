# Jobs

ABAP-PRC delivers three application jobs. A fourth kind of job – the run job – belongs to your application.

| Job | Job catalog entry | Job template | Class | Purpose |
| --- | --- | --- | --- | --- |
| Retry Job | `ZAJC_PRC_RETRY_JOB` | `ZAJT_PRC_RETRY_JOB` | `ZCL_PRC_RETRY_JOB` | process due and failed objects again |
| Error Notification (via Mail) | `ZAJC_PRC_ERROR_NOTIFICATION` | `ZAJT_PRC_ERROR_NOTIFICATION` | `ZCL_PRC_ERROR_MAIL_JOB` | mail about objects whose last step failed |
| Clean-up Job | `ZAJC_PRC_CLEANUP_JOB` | `ZAJT_PRC_CLEANUP_JOB` | `ZCL_PRC_CLEANUP_JOB` | delete old finished objects and runs |
| Your run job | yours | yours | inherits from `ZCL_PRC_RUN_JOB` | create the objects of a run and process them |

The **run notification** needs no job: the run job sends it at the end of each run (process `PRC_RUN_COMPLETED`).

## How to schedule

1. Open the app **Application Jobs**.
2. Create a job from the template (table above), preferably under a **technical job user**.
3. Set the recurrence and the parameters as described below.
4. Give the job user the authorizations of the job (see [Authorizations](authorizations.md#who-needs-what)).

Application jobs start in the cycle of the job scheduler (profile parameter `rdisp/btctime`), not immediately.
Mails need SMTP (SCOT).

## Recommended schedule

Intervals are suggestions. In **development systems** schedule the retry job only to test retries (restricted to
your processes), the notification jobs usually not, the clean-up job optionally; in test and production all of them.

| Job (template) | Interval | Parameters | What happens |
| --- | --- | --- | --- |
| **Retry Job** for your business processes (`ZAJT_PRC_RETRY_JOB`) | every 5 minutes | `S_PROC`: your business processes; empty = all processes for which the job user has `ZPRC_PROC` 16. **Restrict it in development systems**, otherwise test and demo objects are processed as well. Do not set `P_IGNR` and `S_UUID` (one-off runs or internal use). | processes due objects; [retry intervals](error-handling.md#retry), [queue rule](transactional-model.md#due-objects-and-queues) |
| **Retry Job** for the notifications (`ZAJT_PRC_RETRY_JOB`, scheduled separately) | hourly | `S_PROC`: `PRC_ERROR_NOTIFY`, `PRC_RUN_COMPLETED` | repeats failed mails (e.g. SMTP down, run creator without mail address – after the address has been maintained) |
| **Error Notification (via Mail)** (`ZAJT_PRC_ERROR_NOTIFICATION`) | daily | `S_PROC` (mandatory): your business processes | one mail per process and mail address with all objects whose last step is an error (max. 50 rows + link); repeated daily as long as the error exists; objects created today are included; objects without mail address and objects of a simulation run are not reported (the run mail covers simulations) |
| **Clean-up Job** (`ZAJT_PRC_CLEANUP_JOB`) | daily at night | leave `P_DAYS` empty: default **28 days** since the last change; the first time with `P_TEST` (only counts); `S_PROC` optional | see [Clean-up job](#clean-up-job) |
| **Your run job** (template of your application) | as the business requires | selection of your application | see [Run jobs](#run-jobs) |

## Retry Job

- Processes due and failed objects of the selected processes.
- Parameter `P_IGNR` ("Overrule Resume Scheduling", checkbox) ignores the retry schedule – for one-off runs, not for
  the periodic job.
- When an object is due again after a failure: [Error handling – Retry](error-handling.md#retry).
- Checks `ZPRC_PROC` 16 per process, like resume in the apps.

## Error Notification (via Mail)

- The error mail is a process of its own (`PRC_ERROR_NOTIFY`); failed mails are repeated by the retry job for the
  notifications – see [Error handling – Notifications](error-handling.md#notifications).
- Recipient and mail setup: [Operations – Mails](operations.md#mails). Simulation objects are never reported.
- The job sees only processes its user may display (`ZPRC_PROC` 03).
- On S/4HANA 2023, `S_PROC` is not marked as mandatory in the template – always enter the processes.
- Channels can be extended via BAdI `ZPRC_NOTIFICATION_CHANNEL`; the default channel is mail.

## Clean-up job

- Deletes only FINISHED objects; failed and open objects stay.
- Objects of a run are deleted only with the run (run finished or aborted, all objects FINISHED). Runs that never
  started stay.
- Deleting runs needs `ZPRC_RUN` 06 for the application – without it, the runs of the application and their objects
  stay.
- Application logs expire after 28 days **independently** of `P_DAYS`.

## Run jobs

A run processes many objects of one application as a whole: one run, one log, one mail at the end. You build the run
job; ABAP-PRC provides the base class.

- **Job class:** inherits from `ZCL_PRC_RUN_JOB` and implements `select` (which objects), `get_process` (which
  process), `get_application_name` (the application of the run, checked in `ZPRC_RUN`) and `get_parameters` (the
  job parameters). Optional: `notify_on_completion` (run mail on or off) and `is_simulation` (default no – e.g. from
  a parameter of your own). The class may be ABAP Cloud or Standard ABAP. Details:
  [API reference – ZCL_PRC_RUN_JOB](api-reference.md#zcl_prc_run_job).
- **Parameter `P_UUID`:** declare it in `get_parameters` and the template and leave it empty. `initiateRun` fills it
  with the run it created; scheduled directly, the job creates its own run.
- **Job catalog entry and template:** create them in ADT for your class – ABAP Cloud or Standard ABAP.
- **Start:** schedule the template directly in *Application Jobs*, or start it from your own app via the action
  `initiateRun` (or `ZCL_PRC_RUN_INITIATOR`). A Standard ABAP template can be started from an app where
  `ZCL_PRC_JOB_SCHEDULER_NAC` is installed (on premise).
- **Authorization:** the job user needs `ZPRC_RUN` 01 for the application – also when the template is scheduled
  directly. Without it the job is aborted with `ZPRC_RUN/014`: scheduled directly, no run and no objects are created;
  started from an app via `initiateRun`, the run exists already and shows "Aborted" with this reason.
- **What happens:** the run job creates the run and its objects and processes them directly. The log of the
  application job contains the start with the number of objects, all messages of the objects and the end or the
  reason of an abort (`ZPRC_RUN/012`, `/013`). At the end, the creator gets a mail (`PRC_RUN_COMPLETED`), also when
  the run was aborted; a simulation is marked `[SIMULATION]`.
- If the job of a new run cannot be scheduled when `initiateRun` is saved, the run is not created and the calling app
  shows the reason (`ZPRC_RUN/009`).
- Monitor runs in the app *Processing Center – Run*.

Example: the rate adjustment run of the demo *Service Contracts* (application `DEMO_RATE_ADJUSTMENT`, run job
`ZCL_PRC_DEMO_ADJUST_RUN_JOB`, template `ZAJT_PRC_DEMO_ADJUST_RUN`), also as a simulation.
