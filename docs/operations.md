# Operations

For administrators and support teams who run ABAP-PRC in test and production systems. This page covers what to set
up per system, the daily monitoring, what to do with failed objects, retention, logs and mails, updates, and a
troubleshooting table. Installation itself: [Installation](installation.md).

## Set up a system

Data, jobs and mail settings are not transported. The complete list for test and production systems:
[Installation – Follow-on systems](installation.md#3-follow-on-systems). A development system also needs bgPF, roles, jobs
and mail; the kit does the rest.

## Jobs

ABAP-PRC delivers three application jobs; your applications add their run jobs. Which to schedule, how often, with
which parameters and under which user: [Set up the jobs](authorizations.md#5-set-up-the-jobs).

- Without the retry job, failed objects are not retried and objects created with `create` of the processing API are
  never processed.
- Monitor the jobs themselves in the app *Application Jobs*. A run job that cannot continue ends with an error and
  marks its run *Aborted*, if it had already created or taken over the run.

## Monitoring routine

1. **Read the error mail.** It lists, per process and mail address, the objects whose latest step failed, and links to
   them, to the list of all objects with errors and to the errors grouped by message.
2. **Open *Processing Center – Processed Message*.** All current errors are grouped by message, the one with the
   most affected objects first. Start there.
3. **Open *Processing Center – Run*.** Filter *Execution Status* = *Aborted*; the *Abort Reason* says why. Check the
   *Number of Errors* of finished runs.
4. **Check the notifications.** In *Processing Center – Processed Object*, filter *Process Name* =
   `PRC_ERROR_NOTIFY`, `PRC_RUN_COMPLETED` and *Message Severity* = E. These are mails that could not be sent.
5. **Act on the failed objects** as below.

The apps are described in [Fiori apps](apps.md).

## Failed objects

A failed object keeps the state of its last successful step. The retry job repeats the failed step a few times
([Retry](error-handling.md#retry)); after that the object waits for a manual resume. The *Next Retry* and
*Retry Count* fields show where it stands.

1. **Read the cause.** The *Message* column shows the header of the latest step. The object page lists all steps and
   their messages, newest first. For an aborted step the header names the runtime error and its cause
   (`ZPRC_PROCESS_MESSAGE/025`); the information message `ZPRC_PROCESS_MESSAGE/013` names the short dump in ST22.
   How to read the messages: [Error handling](error-handling.md).
2. **Decide.**
   - Temporary cause (lock, unavailable system, missing master data that someone is maintaining): wait for the next
     retry, or resume.
   - Data or customizing: fix it, then resume.
   - Program error: fix the code, transport it, then resume. If the object still has retries left, the retry job
     processes it without a resume. At *Retry Count* 99999 it has none.
   - The object will never succeed: delete it.
3. **Resume** in *Processed Object* for one or several objects, or in *Processed Message* for all objects of a message
   group – see [Error handling – Manual resume](error-handling.md#manual-resume).
4. **Delete** in *Processed Object*. It removes the processed object with its steps and messages, not business data,
   and cannot be undone – see [Fiori apps](apps.md#actions).

Objects of a simulation run are always FINISHED; there is nothing to resume.

## Clean-up and retention

- The [clean-up job](jobs.md#clean-up-job) deletes old FINISHED objects and runs after a retention period.
- Failed and open objects stay until they are processed or deleted. Check their number regularly.

## Personal data

Check these places against your data protection concept: who may see them, how long they are kept, and which external
mail addresses your processes store.

- **Processed objects:** the input data (shown in the section [Payload](apps.md#payload) of the app *Processed Object*,
  and readable through the OData service for every process), the mail address for error mails, the external ID, the
  messages, and who created and changed the object. Visible with `ZPRC_PROC` 03 for the process.
- **Mail objects** (`PRC_ERROR_NOTIFY`, `PRC_RUN_COMPLETED`): the content of the mail and the recipient's address – also
  in the message of the send step, and for error mails in the external ID (cut to 50 characters), so visible in lists.
  They belong to no area: `ZPRC_PROC` 03 on them shows the mails of all areas.
- **Runs:** who started the run, the job name and the selection values of the job. Visible with `ZPRC_RUN` 03 for the
  run name.
- **Application logs** hold a copy of the step messages. They are protected by SAP's authorizations for application
  logs, not by `ZPRC_PROC`.
- **How long:** the [clean-up job](jobs.md#clean-up-job) deletes only finished objects and ended runs. An open or failed
  object keeps its data; in a run it keeps the whole run with all its objects. Resume or delete it. A run that never
  ended has to be deleted. Nobody records who deleted an object.
- **The clean-up job does not delete application logs and sent mails**, which SAP's mail API stores. Schedule the deletion
  of expired logs (SLG2, object `ZBALI_PRC`) and of the mails (`SBCS_MAIL_REORG`).

## Application logs

- Log object `ZBALI_PRC`, subobject `PRC_RETRY`.
- **External ID:** the run UUID for objects of a run, the process name for objects without a run.
- One log per run and work package. Every message starts with a prefix that names the object (set by the transition
  handler, `get_message_prefix_for_log`).
- **Run jobs** also attach a log to their application job ([Jobs – Run jobs](jobs.md#run-jobs)).
- Logs expire 28 days after they are written. ABAP-PRC does not delete them ([Personal data](#personal-data)).

The apps show the same messages per object and step; use the logs for a whole run or work package.

## Mails

ABAP-PRC sends two mails: the error mail about failed objects and the run mail at the end of a run. Both are processes
of their own: a mail that cannot be sent is a failed object with retry and resume
([Notifications](error-handling.md#notifications)).

- **Mail service:** a default SMTP configuration in transaction `SBCS_MAIL_CONFIGSMTP`; test it with `SBCS_MAIL_TEST`. A
  working SCOT is not enough. ABAP-PRC delivers no other channel.
- **Sender:** the default mail address of the user the mail is sent under. This is the user the job runs under (for a
  run mail the user who started the run), or the user who resumes the mail object. If this user has no address, e.g. a
  technical user, maintain one or set a sender in the SAP BAdI `BCS_SEND_ADDRESSES`.
- **Recipient of the error mail:** the mail address stored at the processed object (`mailAddress`, set when the object
  is created). Objects without one are not reported.
- **Recipient of the run mail:** the user who started the run; for a scheduled run job the user it runs under. If this
  user has no address, maintain one – the BAdI does not help here – or return `abap_false` in `notify_on_completion` of
  the run job.
- **Without a sender or a recipient of the run mail**, the mail fails with `ZPRC_NOTIFICATION/004`, which names the
  user. Maintain the address; the mail is retried, or resume it.
- **Links** in the mails need `ZCL_PRC_SYSTEM_URL` (Standard ABAP part of ABAP-PRC). Without it the mail is sent without
  links, and its step carries the warning `ZPRC_NOTIFICATION/008`.
- **Language:** German if the job or session that prepares the mail runs in German, otherwise English.

## Update and uninstall

[Update](installation.md#4-update) and [uninstall](installation.md#5-uninstall) are in Installation. Uninstalling deletes
all data of ABAP-PRC – processed objects, steps, messages and runs.

## Troubleshooting

### Apps

| Symptom | Cause | Action |
| --- | --- | --- |
| App does not start in a follow-on system: "Service alias cache … outdated" | gateway cache after the import | clear it with `/IWFND/CACHE_CLEANUP` |
| App does not start in a follow-on system: HTTP error | ICF nodes are inactive | activate them – list in [Installation](installation.md#3-follow-on-systems) |
| SU24 does not find an OData service | service binding not activated correctly | activate the binding, then maintain SU24 |
| German users see English field labels | abapGit was too old at the installation | update abapGit and pull once – see [Known issues](installation.md#known-issues) |
| Apps do not refresh during processing | live refresh needs SAP S/4HANA 2025 | refresh the page |
| An app shows no objects or runs | `ZPRC_PROC` 03 or `ZPRC_RUN` 03 is missing for the name | add the process or run name to the user's role |

### Processed objects

| Symptom | Cause | Action |
| --- | --- | --- |
| Objects stay open, nothing happens | retry job not scheduled, process not in its *Process Name*, or its user lacks `ZPRC_PROC` 16 | check the job, its parameter and the role |
| Object stays in `START` without a step | bgPF does not run | check the inbound destination `BGPF` (`SBGRFCCONF`) |
| One object of a queue is not processed | a predecessor in the queue is not FINISHED | process or resume the predecessor first |
| Object is not processed, no new step | locked by another session, or *Process From* in the future | wait for the next retry |
| *Resume Processing* is greyed out | object FINISHED, or *Process From* in the future | nothing to resume, or wait |
| Resume fails: `ZPRC_PROCESS_MESSAGE/009` | a step or another user holds the lock | resume later |
| Resume of a message group: `ZPRC_PROCESS_MESSAGE/020` "… objects not resumed" | `ZPRC_PROC` 16 is missing, or objects are locked or not resumable | check the role; resume the rest later |
| Resume fails with an error of bgPF | bgPF cannot be scheduled | check the inbound destination `BGPF` (`SBGRFCCONF`) |
| `ZPRC_PROCESS_MESSAGE/010` "Lock object … is not available" | lock object `EZPRC_PROC_OBJ` is missing or inactive | check it; repeat the installation run of the kit |
| `ZPRC_PROCESS_MESSAGE/019` "Processing step aborted: …" | `MESSAGE A` or unhandled `MESSAGE E`, no short dump; or a syntax error in the process class | read the original message in the header |
| `ZPRC_PROCESS_MESSAGE/021` "Process class … cannot be loaded" | the message names the reason, e.g. a syntax error or a missing class | fix or transport the class; resume if *Retry Count* is 99999 |
| `ZPRC_PROCESS_MESSAGE/023` or `/024` | program error in the transition: success message of type E, A or X, or findings with another end state | fix the transition – see [Error handling](error-handling.md) |
| `ZPRC_PROCESS_MESSAGE/025` "Runtime error …" | short dump in the step, or a syntax error in the process class | open the dump named by `/013` in ST22 |
| Warning `ZPRC_PROCESS_MESSAGE/036` "COMMIT in the step …" | the transition or a BAPI it calls commits | remove the commit – see [Error handling](error-handling.md#a-commit-in-the-transition) |

### Runs

| Symptom | Cause | Action |
| --- | --- | --- |
| Start from an app fails: `ZPRC_PROCESS_MESSAGE/003` | the user lacks `ZPRC_RUN` 01 for the run name | add it to the role ([Authorizations](authorizations.md)) |
| Start fails: `ZPRC_RUN/001` | a parameter is not defined in the job template | add it to the template or remove it from the call |
| Start from an app fails: `ZPRC_RUN/009` | the job could not be scheduled; no run is created | fix the cause named in the message, start again |
| Start fails: `ZPRC_RUN/010` | job template does not exist, or the user may not schedule it | check the template, and `S_START` of the user for its job catalog entry (`R3TR` `SAJC`) |
| Run job aborted: `ZPRC_RUN/014` | the user the job runs under lacks `ZPRC_RUN` 01 for the run name. With `ZCL_PRC_RUN_INITIATOR` this shows only here, not at the start | add it to the role of that user |
| Run job aborted: `ZPRC_RUN/015`, the run stays *Planned* | the app starts the run with another run name than `get_application_name` returns | use the same name in the app and in the job |
| A run stays *Planned* | the job has not started, or ended before it took over the run (`ZPRC_RUN/001`, `/015`) | check the job in *Application Jobs*; correct it, start a new run, delete the planned one |
| Simulation aborted: `ZPRC_PROCESS_MESSAGE/026` or `/027` | the process does not allow simulation | see [Simulation runs](transactional-model.md#simulation-runs) |

### Mails and clean-up

| Symptom | Cause | Action |
| --- | --- | --- |
| Mail fails: `ZPRC_NOTIFICATION/004` | the user in the message has no mail address: in the first step of a run mail the recipient, in the send step the sender | maintain it, then resume the mail object – see [Mails](#mails) |
| Mail fails: `ZPRC_NOTIFICATION/011` | the reason is in the other error of the step | for `ZPRC_NOTIFICATION/004` see above; otherwise fix the SMTP configuration (`SBCS_MAIL_CONFIGSMTP`). The retry job for the notifications repeats the mail |
| Mail without links, warning `ZPRC_NOTIFICATION/008` | system URL unknown | check that the Standard ABAP part of ABAP-PRC is installed |
| Error notification job can be scheduled without processes | on SAP S/4HANA 2023 the template does not mark *Process Name* as mandatory | always enter the processes |
| Clean-up job leaves runs and their objects: authorization | its user lacks `ZPRC_RUN` 06 for the run name or `ZPRC_PROC` 06 for a process of the objects | add it to the role |
| Clean-up job leaves runs and their objects: open objects | not all objects are FINISHED | process or delete the open objects |
| Clean-up job leaves runs and their objects: run not ended | run still *Planned* or *Started*, its job was cancelled or dumped | delete the run in the app *Run* |
| Clean-up job leaves runs and their objects: too recent | last change within *Retention period (days)* | wait |
