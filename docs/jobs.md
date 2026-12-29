# Jobs

What each job does and its parameters, for administrators and for developers who build a run job. To schedule the jobs,
with intervals, parameters and authorizations: [Set up the jobs](authorizations.md#5-set-up-the-jobs).

ABAP-PRC delivers three application jobs. A fourth kind of job – the run job – belongs to your application.

| Job | Application job template | Purpose |
| --- | --- | --- |
| Retry job | `ZAJT_PRC_RETRY_JOB` | process new and failed objects that are due |
| Error notification job | `ZAJT_PRC_ERROR_NOTIFICATION` | send mails about objects whose last step failed |
| Clean-up job | `ZAJT_PRC_CLEANUP_JOB` | delete old finished objects and runs |
| Your run job | yours | create the objects of a run and process them |

In the app *Application Jobs*, the texts of the three templates start with *ABAP Processing Center:*. The application
job catalog entries have the same names with `ZAJC_` instead of `ZAJT_`.

The mail at the end of a run needs no job of its own: the run job sends it.

## Retry Job

Processes the objects that are due: new ones, and failed ones whose [retry time](error-handling.md#retry) has come.
Objects in a queue wait for their predecessors ([queue rule](transactional-model.md#due-objects-and-queues)).

- ***Process Name*** (`S_PROC`): empty means all processes for which the user has `ZPRC_PROC` 16, including the
  notifications, tests and demos.
- ***Overrule Resume Scheduling*** (`P_IGNR`): also processes failed objects whose retry time has not come yet. Only for
  one-off runs, not for the periodic job.
- `S_UUID` is for internal use: leave it empty.
- Without `ZPRC_PROC` 16 for a process, **the job ends without an error and does not process its objects**. Check after
  the first run: a due failed object has a new step.

## Error Notification (via Mail)

Sends one mail per process and mail address. It lists the objects whose last step is an error, at most 50, with links to
the apps. An object is reported in every run of the job until the error is solved.

- ***Process Name*** (`S_PROC`): always enter your processes. On SAP S/4HANA 2023 the template does not mark the field
  as mandatory.
- **Not reported:** objects without a mail address, among them all objects that a run job creates, and
  objects that [ended with an error](error-handling.md#end-with-an-error).
- Without `ZPRC_PROC` 03 for a process, the job does not see its objects and sends no mail about them.
- The retry job for the notifications repeats failed mails. Recipient and mail setup:
  [Operations – Mails](operations.md#mails).

## Clean-up job

Deletes FINISHED objects, also those that [ended with an error](error-handling.md#end-with-an-error), and old runs.
Failed and open objects stay.

- ***Retention period (days)*** (`P_DAYS`): days since the last change, proposed 28. Below 1 day the job ends with an
  error (`ZPRC_RUN/020`) and deletes nothing.
- ***Simulate (count only)*** (`P_TEST`): deletes nothing and only counts.
- ***Process Name*** (`S_PROC`): optional. If filled, only runs whose objects all belong to these processes are deleted;
  runs without objects stay.
- **Runs:** a run is deleted together with its objects when it is finished or aborted, all its objects are FINISHED, and
  its end and the last change of its objects are older than the retention period. A run in status *Planned* or *Started*
  stays, e.g. if its job was cancelled: delete it in the app *Run*.
- **Missing authorization:** the data stays, and the job reports no error. A run is deleted only if the user may delete it
  and the objects of all its processes.
- **Result:** the log of the job in *Application Jobs* shows the number of deleted objects and runs (`ZPRC_RUN/018`), or
  in a simulation the number that would be deleted (`ZPRC_RUN/019`).

## Run jobs

A run processes many objects of one process as a whole: one run, one log, one mail at the end. You build the run job;
ABAP-PRC provides the base class `ZCL_PRC_RUN_JOB`.

- **Build it:** [Building an application](building-an-application.md#6-build-a-run-job-for-mass-processing) shows the
  class, the job catalog entry and the template. All methods: [API reference](api-reference.md#zcl_prc_run_job).
- **Start it:** schedule the template in *Application Jobs*, or start it from your own app with the action `initiateRun`
  or with `ZCL_PRC_RUN_INITIATOR`. If the run job is written in Standard ABAP, starting it from an app needs
  `ZCL_PRC_JOB_SCHEDULER_NAC` (Standard ABAP part of ABAP-PRC).
- **Leave the parameter `P_UUID` empty** when you schedule the template. It is only filled when an app starts the run.
- **What happens:** the run job creates the run and its objects and processes them directly. Follow it in the app
  [*Run*](apps.md#processing-center--run).
- **Log:** the log of the job in *Application Jobs* contains the start with the number of objects (`ZPRC_RUN/012`), all
  messages of the objects, and the end (`ZPRC_RUN/013`) or the reason of an abort.
- **Mail:** at the end the user who started the run gets a mail, also when the run was aborted. There is no mail if the
  job is aborted before its run exists. The mail about a simulation is marked `[SIMULATION]`.

Example: the rate adjustment run of the demo *Service Contracts* (run name `DEMO_RATE_ADJUSTMENT`, run job
`ZCL_PRC_DEMO_ADJUST_RUN_JOB`, template `ZAJT_PRC_DEMO_ADJUST_RUN`), also as a simulation.
