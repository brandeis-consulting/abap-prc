# Operations

For administrators and support teams who run ABAP-PRC in test and production systems. This page covers what to set
up per system, the daily monitoring, what to do with failed objects, retention, logs and mails, updates, and a
troubleshooting table. Installation itself: [Installation](installation.md).

## Set up a system

Do this in every system – development, test and production. Data, jobs and mail settings are not transported.

1. **Follow-on systems:** transport the service publishing, activate the ICF nodes and clear the gateway cache – see
   [Installation – Follow-on systems](installation.md#3-follow-on-systems).
2. **Roles:** give users and job users roles with concrete process and application names, never `*` – see
   [Authorizations](authorizations.md#template-roles).
3. **Jobs:** schedule the jobs under a technical job user – see [Jobs](#jobs).
4. **Mail:** configure SMTP in SCOT – see [Mails](#mails).
5. **bgPF:** resume in the apps and the bgPF methods of the processing API schedule the processing via bgPF. If bgPF
   cannot be scheduled, the resume fails with the error of the framework.
6. **Demos and tests:** do not install the optional repositories `abap-prc-demo` and `abap-prc-test` in productive
   systems.

## Jobs

ABAP-PRC delivers three application jobs; your applications add their run jobs. Which to schedule, how often, with
which parameters and what in development systems: [Jobs](jobs.md#recommended-schedule).

- Without the retry job, failed objects are not retried and objects created with `create` of the processing API are
  never processed.
- Monitor the jobs themselves in the app *Application Jobs*. A run job that cannot continue ends with an error and
  marks its run "Aborted".

## Monitoring routine

1. **Read the error mail.** It lists, per process and mail address, the objects whose latest step failed (up to 50
   rows) and links to them.
2. **Open *Processing Center – Processed Message*.** Errors are grouped by message. Start with the groups with the
   most affected objects.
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
   - Program error: fix the code, transport it, then resume. A syntax error in the process class aborts the step
     (`ZPRC_PROCESS_MESSAGE/025` or `/019`), a missing class fails it with `/005`; after the fix the retry job
     processes the object.
   - The object will never succeed: delete it.
3. **Resume** in *Processed Object* per object, or in *Processed Message* for all objects of a message group – see
   [Error handling – Manual resume](error-handling.md#manual-resume).
4. **Delete** in *Processed Object*. It removes the processed object with its steps and messages, not business data,
   and cannot be undone – see [Fiori apps](apps.md#actions).

Objects of a simulation run are always FINISHED; there is nothing to resume.

## Clean-up and retention

- The [Clean-up Job](jobs.md#clean-up-job) deletes old FINISHED objects and runs after a retention period
  (default 28 days). What it keeps and which parameters it has: [Jobs – Clean-up job](jobs.md#clean-up-job).
- Failed and open objects stay until they are processed or deleted. Check their number regularly.
- Uninstalling ABAP-PRC deletes all its data – see [Uninstall](#uninstall).

## Application logs

- Log object `ZBALI_PRC`, subobject `PRC_RETRY`.
- **External ID:** the run UUID for objects of a run, the process name for objects without a run.
- One log per run and work package. Every message starts with a prefix that names the object (set by the transition
  handler, `get_message_prefix_for_log`).
- **Run jobs** additionally attach a log to their application job: start with the number of objects
  (`ZPRC_RUN/012`), all messages of the objects, end (`ZPRC_RUN/013`) or the reason of an abort. Open it from the app
  *Application Jobs*.
- Logs expire after 28 days.

The apps show the same messages per object and step; use the logs for a whole run or work package.

## Mails

Both mails are processes of ABAP-PRC themselves: a mail that cannot be sent is a failed object with retry and resume
([Notifications](error-handling.md#notifications)).

- **Mail service:** SMTP configured in SCOT. Mails are sent as HTML via the SAP mail service (BCS).
- **Sender:** fixed, `no_reply@abap-processing-center.de`. Make sure your mail server accepts it.
- **Error mail recipient:** the mail address stored at the processed object (`MailAddress`, set when the object is
  created). Objects without mail address are not reported.
- **Run mail recipient:** the user the run job runs under – whoever started the run from an app, or the job user of a scheduled job. Give a technical job user a mail address, or return `abap_false` in
  `notify_on_completion` of the run job. Maintain a default e-mail address in the user's address
  data; without it the mail fails with `ZPRC_NOTIFICATION/004`. Maintain the address, then resume.
- **Links:** on premise the links in the mails need the system URL from `ZCL_PRC_SYSTEM_URL` (Standard ABAP part of
  the core). Without it the mail is sent without links and the step carries the warning `ZPRC_NOTIFICATION/008`.
- **Language:** mail texts are English.
- **Other channels:** implement the BAdI `ZPRC_NOTIFICATION_CHANNEL`; mail is the default channel.

## Authorizations of job users

Every job user needs the authorizations of its job – a job checks like the app that does the same thing. The list
per job: [Authorizations – Who needs what](authorizations.md#who-needs-what).

## Transports and follow-on systems

Objects, process classes, run jobs and roles travel with your requests; ICF nodes, gateway cache, scheduled jobs,
SCOT and all data are per system. Procedure: [Installation – Follow-on systems](installation.md#3-follow-on-systems).

## Update

- Read the [CHANGELOG](../CHANGELOG.md) for every version between your version and the target
  ([compatibility rules](api-reference.md#compatibility)).
- Update in the development system with the installation kit, then transport:
  [Installation – Update](installation.md#4-update).
- From 0.1: [Migration 0.1 → 0.2](migration-0.1-to-0.2.md).

## Uninstall

Uninstalling deletes all data of ABAP-PRC – processed objects, steps, messages and runs. Procedure:
[Installation – Uninstall](installation.md#5-uninstall).

## Troubleshooting

| Symptom | Cause | Action |
| --- | --- | --- |
| App does not start in a follow-on system ("Service alias cache … outdated") | gateway cache after the import | clear it with `/IWFND/CACHE_CLEANUP` |
| App does not start in a follow-on system (HTTP error) | ICF nodes arrive inactive | activate the nodes in SICF – list in [Installation](installation.md#3-follow-on-systems) |
| SU24 does not find an OData service | the service binding was not activated regularly | activate the binding, then maintain SU24 |
| Apps appear in English on S/4HANA 2023 | German texts do not arrive with the pull on 2023 | run `ZPRC_TRANSLATE_DE` of `abap-prc-tools` – see [Installation – Known issues](installation.md#known-issues) |
| Apps do not refresh during processing | live refresh needs S/4HANA 2025 | refresh the page |
| An app shows no objects or runs | missing `ZPRC_PROC` 03 or `ZPRC_RUN` 03 for the process or application | add the names to the user's role |
| Objects stay open, nothing happens | retry job not scheduled, or `S_PROC` does not contain the process, or the job user lacks `ZPRC_PROC` 16 | schedule the retry job, check `S_PROC` and the role of the job user |
| One object of a queue is not processed | a predecessor in its queue is not FINISHED | process or resume the predecessor first |
| Object is not processed, no new step | object locked by another session, or *Do Not Process Before* in the future | wait for the next retry |
| *Resume Processing* is greyed out | object FINISHED, or *Do Not Process Before* in the future | nothing to resume, or wait |
| Resume fails with `ZPRC_PROCESS_MESSAGE/009` | a step or another user holds the lock | retry later |
| Resume of a message group: `ZPRC_PROCESS_MESSAGE/020` "… objects not resumed (no authorization or locked)" | missing `ZPRC_PROC` 16 for some objects, or objects locked or not resumable | check the role; resume the remaining objects later |
| Resume fails with an error of bgPF | bgPF cannot be scheduled in the system | let your basis team check the bgPF setup |
| Step header `ZPRC_PROCESS_MESSAGE/025` "Runtime error …" | short dump in the step | open the dump named by `ZPRC_PROCESS_MESSAGE/013` in ST22 |
| Step header `ZPRC_PROCESS_MESSAGE/019` "Processing step aborted: …" | session ended by `MESSAGE A` or an unhandled `MESSAGE E`, without short dump | read the original message in the header |
| `ZPRC_PROCESS_MESSAGE/010` "Lock object … is not available" | lock object `EZPRC_PROC_OBJ` cannot be used | check that it exists and is active; repeat the installation run of the kit |
| Step header `ZPRC_PROCESS_MESSAGE/005` "Process class … cannot be instantiated" | process class missing in the system | transport or restore the class; the retry job processes the object afterwards |
| `ZPRC_PROCESS_MESSAGE/021` "Process class … cannot be loaded" | syntax error or missing process class, found when objects are created or shown in the apps | fix the class; a syntax error inside a step shows as `/025` or `/019` |
| `ZPRC_PROCESS_MESSAGE/023` or `/024` | program error in the transition (success message of type E, A or X; findings with another end state) | fix the transition – see [Error handling](error-handling.md) |
| Run job aborted with `ZPRC_RUN/014` | job user lacks `ZPRC_RUN` 01 for the application | add it to the role of the job user |
| Starting a run from an app fails with `ZPRC_PROCESS_MESSAGE/003` | the user has no `ZPRC_RUN` 01 for the application | grant it ([Authorizations](authorizations.md)) |
| Starting a run from an app fails with `ZPRC_RUN/009` | the job could not be scheduled; the run is not created | fix the cause named in the message and start again |
| Starting a run fails with `ZPRC_RUN/010` | job template does not exist, or the user may not schedule it | check the template and the `S_APJ_*` authorizations |
| Starting a run fails with `ZPRC_RUN/001` | a parameter is not defined in the job template | add it to the template or remove it from the call |
| Simulation run aborted with `ZPRC_PROCESS_MESSAGE/026` or `/027` | the process does not allow simulation | see [Transactional model – Simulation runs](transactional-model.md#simulation-runs) |
| Run mail fails with `ZPRC_NOTIFICATION/004` | the user of the run job (who started the run, or the job user) has no mail address | maintain it, then resume the notification object |
| Mails without links, warning `ZPRC_NOTIFICATION/008` | system URL unknown | check that the Standard ABAP part of the core is installed |
| Mails fail with `ZPRC_NOTIFICATION/011` | mail service error, e.g. SMTP down | fix SCOT; the retry job for the notifications repeats them |
| Error Notification job on S/4HANA 2023 can be scheduled without processes | `S_PROC` is not marked as mandatory in the template on 2023 | always enter the processes in `S_PROC` |
| Clean-up job leaves runs and their objects | job user lacks `ZPRC_RUN` 06, or not all objects of the run are FINISHED | add the authorization; process or delete the open objects |
