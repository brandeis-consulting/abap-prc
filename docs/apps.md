# Fiori apps

For business users, support teams and administrators who monitor processes and act on errors, and for developers
who want to show processed objects in their own apps. This page covers the three apps of ABAP-PRC: what they show,
their filters and actions, the authorizations they need, and how to embed processed objects in your own app.

## Overview

All three apps are SAP Fiori elements apps on OData V4 services. The installation kit puts them into the launchpad
catalog `ZABAP_PROCESSING_CENTER`.

| App (launchpad title / subtitle) | Use it to | App ID | BSP | Intent | Service binding |
| --- | --- | --- | --- | --- | --- |
| Processing Center / **Processed Object** | monitor single objects, resume, delete | `abap.processing_center.processed_object` | `ZUIPRCPROCOBJ` | `ABAP_PRC_ProcessedObject-show` | `ZUI_PRC_PROCESSED_OBJECT_O4` |
| Processing Center / **Processed Message** | see errors grouped by message, resume a whole group | `abap.processing_center.processed_message` | `ZUIPRCPROCMSG` | `ABAP_PRC_ProcessedMessage-show` | `ZUI_PRC_PROCESSED_MESSAGES_O4` |
| Processing Center / **Run** | monitor runs: progress, errors, abort reason, delete runs | `abap.processing_center.run` | `ZUIPRCRUN` | `ABAP_PRC_Run-show` | `ZUI_PRC_RUN_O4` |

Open an app directly, e.g. `/sap/bc/ui2/flp#ABAP_PRC_Run-show`.

### What all three apps have in common

- **Languages:** English and German. Message texts are shown in your logon language – also for objects processed
  before, in another language. On S/4HANA 2023 the German texts may be missing after the installation:
  see [Installation – Known issues](installation.md#known-issues).
- **What you see:** only processes for which you have `ZPRC_PROC` 03 and run applications for which you have
  `ZPRC_RUN` 03.
- **Live refresh:** on S/4HANA 2025 the apps refresh themselves while objects are processed. On S/4HANA 2023,
  refresh the page.
- **Colors:** a message, step or object is red when its message is an error.
- **Navigation by key:** an intent with the parameter `UUID` opens the object page directly, e.g.
  `#ABAP_PRC_ProcessedObject-show?UUID=<UUID of the processed object>` or `#ABAP_PRC_Run-show?UUID=<UUID of the run>`.
  The links in the mails work this way.

## Processing Center – Processed Object

One row per processed object: one business object that runs through one process.

### List

| Column | Meaning |
| --- | --- |
| Processed Object | ID of the business object; a link to it if the process class returns one (`get_url_for_processed_object`) |
| Message | header message of the latest step, colored by severity |
| Resume Processing | button in the row (see Actions) |
| Processed Steps | progress: steps done against the total of the process |
| State | current state of the object; FINISHED when it is done |
| Retry Count, Next Retry | automatic retries so far and the time of the next one |
| Do Not Process Before | the object is not processed before this time |
| last change, last changed by | time and user of the last processing |

Filters: *Processed Object*, *Process Name*, *State*, *Message Severity*, *Created At* and the time of the last
change (both as intervals), *Created By* and the user of the last change. The search field searches the object ID,
the state and the message text – in the language the object was processed in.

### Object page

| Section | Content |
| --- | --- |
| Current Status | message and state |
| Queue and Delay | *Queue ID*, *Queue Position*, *Do Not Process Before* |
| Execution Information | creation and last change: time and user |
| Processed Object IDs | *Processed Object*, *Processed Object UUID* |
| Error Handling | *Mail Address for error reporting*, *Next Retry*, *Retry Count* |
| Processed Steps | every step with its header message, start state, end state and time – newest first |
| Additional Messages | all other messages of all steps – newest first |

The *Simulation* flag of an object is not shown here; see the Run app. Every step of a simulation carries the message
"Running in simulation mode: nothing was saved".

### Actions

| Action | What it does | Not available when | Authorization |
| --- | --- | --- | --- |
| **Resume Processing** (row and object page) | resets the retry data and schedules the processing of the object via bgPF right away | the object is FINISHED, or *Do Not Process Before* lies in the future | `ZPRC_PROC` 16 |
| **Delete** | deletes the processed object with all its steps and messages; business data is not changed; cannot be undone | – | `ZPRC_PROC` 06 |

If a step is processing the object, both actions fail with "Processed object is locked by another user or process"
(`ZPRC_PROCESS_MESSAGE/009`). If bgPF cannot be scheduled, the resume fails and shows the error of the framework.

## Processing Center – Processed Message

One row per header message and process. The *Affected Object Count* shows how many objects have this message as the
header of their latest step. Use the app when many objects fail for the same cause – fix the cause once, resume all
of them at once.

### List

| Column | Meaning |
| --- | --- |
| Process Name | process of the objects |
| Message Text | the header message, colored by severity |
| Resume Processing | button in the row (see Actions) |
| Affected Object Count | number of objects whose **current** header is this message |

Filters: *Process Name*, *Message Severity*, *Has Affected Objects* (default: yes – groups whose objects all moved on
are hidden). The search field searches the message text in the language it was written in.

Objects of simulation runs do not appear in this app.

### Object page

- **Message Information:** severity, message class, message number and the four message variables.
- **Affected Objects:** one row per object with *Processed Object*, *Created By*, *Created At*, *Start State* and
  *End State* of the step. Choose the object to open it in *Processing Center – Processed Object*.

### Actions

| Action | What it does | Not available when | Authorization |
| --- | --- | --- | --- |
| **Resume Processing** (row and object page) | resumes every affected object, each with its own authorization check | the message is not an error | `ZPRC_PROC` 16 |

Objects that cannot be resumed – missing authorization, locked, FINISHED, or *Do Not Process Before* in the future –
are skipped. The app reports "&lt;n&gt; of &lt;m&gt; objects not resumed (no authorization or locked)"
(`ZPRC_PROCESS_MESSAGE/020`): as a warning if some were resumed, as an error if none was.

## Processing Center – Run

One row per run: one execution of a run job that creates and processes many objects of one application. The app
monitors runs; it does not start them. Runs are started by run jobs and by your own apps – see
[Jobs – Run jobs](jobs.md#run-jobs).

### List

| Column | Meaning |
| --- | --- |
| Job Name | name of the application job of the run |
| Execution Status | *Planned*, *Started*, *Finished* or *Aborted* |
| Simulation | the run is a simulation: objects processed, business changes not saved |
| Processed | progress: processed objects against the total number |
| Number of Errors, Number of Successes | objects whose latest header is an error, and all others |
| Run Start | start of the job |
| Created By | user the run job runs under: who started the run from an app, or the job user of a scheduled job |

Filters: *App Name* (the application of the run), *Execution Status*, *Simulation*, *Run Start* and *Run End* (both
as intervals), *Created By*. The newest runs come first.

### Object page

| Section | Content |
| --- | --- |
| Header | status, simulation flag, progress, number of errors, number of successes |
| Processed Objects with Errors | objects of the run whose message is an error; choose one to see its steps and messages |
| Processed Objects with Success | all other objects of the run |
| Run Details | *Execution Details* with status, simulation and **Abort Reason**; *User and Execution Time* with *Run Start*, *Run End*, *Created By*; *Application Job* with *Job ID* and *Job Count* |
| Run Parameter | the selection the run was started with |

The *Abort Reason* is empty unless the run was aborted. A run is aborted when the run job cannot continue, e.g. the
job user lacks `ZPRC_RUN` 01 (`ZPRC_RUN/014`) or the process does not allow a simulation
(`ZPRC_PROCESS_MESSAGE/026`, `/027`).

### Actions

| Action | What it does | Authorization |
| --- | --- | --- |
| **Delete** | deletes the run and its parameters; its processed objects stay and remain visible in *Processed Object* | `ZPRC_RUN` 06 |

To resume failed objects of a run, open them from the object page or use the Processed Object or Processed Message
app.

## Authorizations

The apps check `ZPRC_PROC` per process and `ZPRC_RUN` per application; the activity of each action is in its
*Actions* table. Roles, SU24 values and the full list: [Authorizations](authorizations.md#who-needs-what).

## Show processed objects in your own app

You can show the status, steps and messages of processed objects in the app of your business object and resume
them from there. ABAP-PRC releases these CDS views for use in ABAP Cloud (C1):

| View | Use |
| --- | --- |
| `ZR_PRC_ProcessedObjectTP` | business object: association target in your `R` view, EML for `resumeProcessing` |
| `ZC_PRC_ProcessedObject` | non-transactional projection for your app: fields, action `resumeProcessing`, side effects |
| `ZC_PRC_ProcessedStep`, `ZC_PRC_ProcessedMessage` | steps and messages of an object |

1. **Associate:** in the `R` view of your business object, add an association to `ZR_PRC_ProcessedObjectTP` on the
   ID or UUID you passed when you created the object (`ExternalProcessedObjectID` or `ExternalProcessedObjectUUID`)
   and the process name.
2. **Redirect:** in your projection, redirect the association to `ZC_PRC_ProcessedObject`.
3. **Expose:** add `ZC_PRC_ProcessedObject`, `ZC_PRC_ProcessedStep` and `ZC_PRC_ProcessedMessage` to your service
   definition.
4. **Show:** add a facet of type `#LINEITEM_REFERENCE` for the association to your object page.
5. **Resume:** either expose `resumeProcessing` of `ZC_PRC_ProcessedObject` (the user needs `ZPRC_PROC` 16), or
   create an action in your own business object that checks your own authorization and calls
   `MODIFY ENTITIES OF zr_prc_processedobjecttp PRIVILEGED … EXECUTE resumeProcessing`.
6. **Refresh:** declare side effects in your projection behavior definition so that your page reads the process
   data again after your action.

Full example: scenario "Post-processing with ABAP-PRC" of the demo "BAPIs in RAP" – the demo that shows processed
objects in its own app – in the
[demo repository](https://github.com/brandeis-consulting/abap-prc-demo) (service definition
`ZUI_PRC_DEMO_BR_PPPRC_O4`). The API itself: [API reference](api-reference.md).

Change the UI annotations of the ABAP-PRC views with metadata extensions in layer `#CUSTOMER`; ABAP-PRC delivers
its own in layer `#PARTNER`.

## More

- [Operations](operations.md) – monitoring routine, failed objects, troubleshooting
- [Error handling](error-handling.md) – how to read the messages of a step
- [Transactional model](transactional-model.md) – what a step saves, locks, queues, simulation
- [Authorizations](authorizations.md) – objects, roles, SU24
