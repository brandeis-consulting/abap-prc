# Fiori apps

For business users, support teams and administrators who monitor processes and act on errors, and for developers
who want to include processed objects in a host app, the app of their own business object. This page covers the three
apps of ABAP-PRC: what they show, their filters and actions, the authorizations they need, and how a host app includes
processed objects.

## Overview

All three apps are in the technical catalog `ZABAP_PROCESSING_CENTER`. For your users, reference the apps they need in a
business catalog of your own ([Example roles](authorizations.md#2-example-1-a-new-process)). The launchpad title
of all three is *Processing Center*, the subtitle is the name of the app.

| App | Use it to |
| --- | --- |
| **Processed Object** | monitor single objects, resume, delete |
| **Processed Message** | see all current errors grouped by message, resume all objects of a message |
| **Run** | monitor runs: progress, errors, abort reason, delete runs |

| App | Intent | BSP | App ID |
| --- | --- | --- | --- |
| Processed Object | `ABAP_PRC_ProcessedObject-show` | `ZUIPRCPROCOBJ` | `abap.processing_center.processed_object` |
| Processed Message | `ABAP_PRC_ProcessedMessage-show` | `ZUIPRCPROCMSG` | `abap.processing_center.processed_message` |
| Run | `ABAP_PRC_Run-show` | `ZUIPRCRUN` | `abap.processing_center.run` |

The names of their services: [Authorizations](authorizations.md#4-su24-values).

### What all three apps have in common

- **Languages:** English and German. Message texts are shown in your logon language – also for objects processed
  before, in another language. If German texts are missing, abapGit was too old at the installation:
  see [Installation – Known issues](installation.md#known-issues).
- **Texts of names:** process, state and run name are shown as a text with the technical name in brackets, e.g.
  *Finished (FINISHED)*. Filters and sorting use the technical name. If only the technical name is shown, the process
  class or run job returns no text: [Texts for the apps](building-an-application.md#texts-for-the-apps).
- **What you see:** only processes for which you have `ZPRC_PROC` 03 and runs whose run name you have `ZPRC_RUN` 03
  for.
- **Live refresh:** on SAP S/4HANA 2025 the apps refresh themselves while objects are processed. On SAP S/4HANA 2023,
  refresh the page.
- **Colors:** a message, step or object is red when its message is an error.
- **Navigation by key:** an intent with the parameter `UUID` opens the object page directly, e.g.
  `#ABAP_PRC_ProcessedObject-show?UUID=<UUID of the processed object>` or `#ABAP_PRC_Run-show?UUID=<UUID of the run>`.
  The links in the mails work this way.

## Processing Center – Processed Object

One row per processed object: one business object that runs through one process.

### List

- *Processed Object* is a link to your business object if the process class returns one (`get_url_for_processed_object`).
- *Message* is the header of the latest step.
- *Retry Count* and *Next Retry* show the automatic retries so far and the time of the next one ([Retry](error-handling.md#retry)).
- *Process From*: the object is not processed before this time.
- The list does not show the process name; you can add it in the table settings.

Filters: *Processed Object*, *Process Name*, *Process State*, *Message Severity*, the time of the last change (as an
interval) and its user. *Adapt Filters* offers more, e.g. *Created At* and *Created By*. The search field searches the
object ID, the process state and the message text – in the language the object was processed in. Enter an object ID
completely. The search in message texts tolerates small differences, so it can also find objects whose message contains
a similar ID. For exactly one object, or for a part of an ID, use the filter *Processed Object*.

### Object page

*Processed Steps* lists every step with its header message, *Additional Messages* all other messages of all steps and
warnings of the object itself, both newest first. *Payload*: see [below](#payload).

The *Simulation* flag of an object is not shown here; see the Run app. Every step of a simulation carries the message
"Running in simulation mode: nothing was saved".

### Payload

The section *Payload* shows the input data stored for the object: given at its creation, and changed by its steps since
then. After a failed step you see the values the step started with. Data that a step reads itself is not shown.

> **Everybody who may display an object (`ZPRC_PROC`, `ACTVT` 03 for its process) sees its payload, which can hold
> personal data.** There is no separate authorization for the payload, and nothing is masked. Before you grant
> `ZPRC_PROC` 03, check whether the payload of the process holds personal data. See
> [Personal data](operations.md#personal-data).

<img src="images/processed-object-payload.png" alt="Section Payload with invented sample data as a tree: fields, a closed structure and a table with two entries" width="520">

*Invented sample data. In your own process, [store only keys](building-an-application.md#a-chain-of-two-steps).*

- **Structure** shows the data as a tree.
- **Original Text** shows the data as it is stored.

How to read the values:

- The field names come from the stored data, e.g. *Order ID* from `order_id`. They are not translated.
- Empty values are shown as –. An ABAP flag stored as text shows `X` when it is set and – when it is not. An empty ABAP
  date can appear as `0000-00-00`.
- An entry of a table is named by its first field that has a value, e.g. *Item Number: 000010*, otherwise by its number,
  e.g. *Entry 3*.
- Data that is not a JSON object or array has no tree; you see only the text.

**If the values are wrong:** you cannot change the payload in the app.

- If the step reads the data itself, correct it in the business application and resume the object.
- If the payload itself is wrong, a new object is needed. **Look at *Processed Steps* first:** the new object starts
  from the beginning and repeats what earlier steps already did, e.g. it creates a second document. Deleting the old
  object does not undo these changes and removes the record of them. If a step was successful or you are unsure, ask the
  developer of the process.

**If the section is missing:** the object has no payload, or the name of its process starts with `PRC_`. ABAP-PRC uses
these names for its own processes, e.g. for the mails. The section is only hidden: everybody
with `ZPRC_PROC` 03 for a mail process can read its payload through the OData service of the app
([Personal data](operations.md#personal-data)).

### Actions

| Action | What it does | Not available when | Authorization |
| --- | --- | --- | --- |
| **Resume Processing** (row, selected rows and object page) | resets the retry data and schedules the processing of each object via bgPF right away | the object is FINISHED, or *Process From* lies in the future | `ZPRC_PROC` 16 |
| **Delete** | deletes the processed object with all its steps and messages; business data is not changed; cannot be undone | – | `ZPRC_PROC` 06 |

With several objects selected, each one is resumed on its own: an object that cannot be resumed is left out and
reported, the others are resumed.

If a step is processing the object, both actions fail with "Processed object is locked by another user or process"
(`ZPRC_PROCESS_MESSAGE/009`).

## Processing Center – Processed Message

One row per message and process: **every current error** of the objects, and the header of the latest step if it is not
an error. Current means: a message of the latest step. Older errors that are solved do not count.

An object whose step reported several errors is in several rows. If the process class returns a failure message, it is
one of them: the failure message says what did not work, the other errors say why. Use the app when many objects fail
for the same cause – fix the cause once, resume all of them at once. An object with a second error fails again and
stays in the row of that error.

### List

*Affected Object Count* is the number of objects with this message in their **latest** step; an object counts once per row.
The list starts with the highest number.

Filters: *Process Name*, *Message Severity* (default: errors; remove the filter to see all messages), *Has Affected
Objects* (default: yes – groups whose objects all moved on are hidden). The search field searches the message text in
the language it was written in.

Objects of simulation runs do not appear in this app.

### Object page

*Affected Objects* has one row per object. Choose the object to open it in *Processing Center – Processed Object*.

### Actions

| Action | What it does | Not available when | Authorization |
| --- | --- | --- | --- |
| **Resume Processing** (row, selected rows and object page) | resumes every affected object that is not FINISHED, each with its own authorization check | the message is not an error, or all affected objects are FINISHED | `ZPRC_PROC` 16 |

With several messages selected, an object that has more than one of them is resumed once. The selection is one step: if
no object of one of the messages can be resumed, nothing is resumed.

Affected objects that are FINISHED [ended with this error](error-handling.md#end-with-an-error); they are left out.
Without the authorization to execute the process, the action is refused. Objects that cannot be resumed – locked, or
*Process From* in the future – are skipped. The app reports "&lt;n&gt; of &lt;m&gt; objects not resumed (no
authorization or locked)" (`ZPRC_PROCESS_MESSAGE/020`): as a warning if some were resumed, as an error if none was.

## Processing Center – Run

One row per run: one execution of a run job that creates and processes many objects of one process. The app
monitors runs; it does not start them. Runs are started by run jobs and by your own apps – see
[Jobs – Run jobs](jobs.md#run-jobs).

### List

- *Run Name* groups all runs of one run job.
- *Number of Errors* counts the objects whose latest header is an error, *Number of Successes* all other processed objects.
  Objects without a step yet are in neither number.
- *Created By* is the user the run job runs under: who started the run from an app, or the job user of a scheduled job.

Filters: *Run Name*, *Execution Status*, *Simulation*, *Run Start* and *Run End* (both
as intervals), *Created By*. The search field searches the job name. The newest runs come first.

### Object page

The objects are in two lists, with errors and with success, divided like the two numbers above. *Run Parameter* shows the
selection the run was started with. The two lists do not show the process name; you can add it in the table settings.

The *Abort Reason* is empty unless the run was aborted. The usual reasons and what to do: [Operations –
Troubleshooting](operations.md#runs).

### Actions

| Action | What it does | Authorization |
| --- | --- | --- |
| **Delete** | deletes the run with its parameters and its processed objects (steps and messages); rejected if the user lacks `ZPRC_PROC` 06 for a process of its objects, or if one of its objects is being processed at that moment (`ZPRC_PROCESS_MESSAGE/009`); cannot be undone | `ZPRC_RUN` 06, `ZPRC_PROC` 06 |

To resume failed objects of a run, open them from the object page or use the Processed Object or Processed Message
app.

## Authorizations

The apps check `ZPRC_PROC` per process and `ZPRC_RUN` per run name; the activity of each action is in its
*Actions* table. SU24 values and complete roles: [Authorizations](authorizations.md).

## Include processed objects in a host app

A **host app** is the app of your business object. It can include the processed objects of ABAP-PRC: show their status,
steps and messages, and resume them. You do this in CDS and in your behavior definition, without code in the Fiori app.
ABAP-PRC releases these CDS views for use in ABAP Cloud (C1):

| View | Use |
| --- | --- |
| `ZR_PRC_ProcessedObjectTP` | business object: association target in your `R` view, EML for `resumeProcessing` |
| `ZC_PRC_ProcessedObject` | non-transactional projection for host apps: fields, action `resumeProcessing`, side effects |
| `ZC_PRC_ProcessedStep`, `ZC_PRC_ProcessedMessage` | steps and messages of an object |

1. **Associate:** in the `R` view of your business object, add an association to `ZR_PRC_ProcessedObjectTP` on the
   ID or UUID you passed when you created the object (`ExternalProcessedObjectID` or `ExternalProcessedObjectUUID`)
   and the process name. In the demo *Inbound Equipment* (`ZR_PRC_DEMO_InboundEquipment`):

   ```abap
   association [0..*] to ZR_PRC_ProcessedObjectTP as _ProcessedObject
     on  $projection.InboundUUID      = _ProcessedObject.ExternalProcessedObjectUUID
     and _ProcessedObject.ProcessName = 'DEMO_EQUI_TRANSITION'
   ```

2. **Redirect:** in your projection, redirect the association to `ZC_PRC_ProcessedObject`.
3. **Expose:** add `ZC_PRC_ProcessedObject`, `ZC_PRC_ProcessedStep` and `ZC_PRC_ProcessedMessage` to your service
   definition.
4. **Show:** add a facet of type `#LINEITEM_REFERENCE` for the association to your object page. The table needs nothing
   else. Optional: to show the steps and messages as well, add an object page for the association in the *Page Map* of
   SAP Fiori tools. A click on a row then opens the processed object, in the flexible column layout in the next column.
   The demo app `ZPRCDEMOINBEQUI` has such a page.
5. **Resume:** by default the host app shows no resume button. Add one of these two:
   - **An action of your own** at the top of your page, which calls `resumeProcessing`. Choose this if users work with
     your object, or if you have a rule of your own. Example: no resume while the record is a draft, because the steps
     read the saved record. See [Resume with your own action](#resume-with-your-own-action).
   - **The button of ABAP-PRC** in the table or on the page of the processed object (step 4). Choose this if users work
     with the processed objects. See [Add the button of ABAP-PRC](#add-the-button-of-abap-prc).

   For both, the user needs `ZPRC_PROC` 03 and 16 for the process; add them to the SU24 values of your service. With 03
   the user can also read the payload through your service.
6. **Refresh:** if you have an action of your own, declare side effects in your projection behavior definition so that
   your page reads the process data again after it. The processing runs in the background: the page shows the new status
   after a refresh.

   ```abap
   side effects { action resumeProcess affects entity _ProcessedObject, permissions ( action resumeProcess ); }
   ```

Full examples in the [demo repository](https://github.com/brandeis-consulting/abap-prc-demo): the app *Demo: Inbound
Equipment* (service definition `ZUI_PRC_DEMO_INBOUNDEQUI_O4`), where a user also corrects the record, and the scenario
"Post-processing with ABAP-PRC" of the demo "BAPIs in RAP" (`ZUI_PRC_DEMO_BR_PPPRC_O4`). The API itself: [API
reference](api-reference.md).

Change the UI annotations of the ABAP-PRC views with metadata extensions in layer `#CUSTOMER`; ABAP-PRC delivers
its own in layer `#PARTNER`. The table does not show the process name, because the association of step 1 contains only
one process. If your table shows several processes, add `@UI.lineItem` to `ProcessName` of `ZC_PRC_ProcessedObject` in
such an extension. An extension applies to all host apps in the system.

The table shows the message in the logon language, with the calculated field `MessageTextTranslated`. `MessageText` is
stored in the language of the user who processed the object: use it only for search and filter. If each of your records
has exactly one processed object, you can show the message in the header or a field group of your own page as well,
without ABAP. Add a to-one association to your projection view, expose it, and use it in the annotation:

```abap
association [0..1] to ZC_PRC_ProcessedObject as _OneProcessedObject
  on  $projection.InboundUUID         = _OneProcessedObject.ExternalProcessedObjectUUID
  and _OneProcessedObject.ProcessName = 'DEMO_EQUI_TRANSITION'

@UI.fieldGroup: [ { qualifier: 'Processing', value: '_OneProcessedObject.MessageTextTranslated' } ]
```

### Add the button of ABAP-PRC

Create a metadata extension for `ZC_PRC_ProcessedObject`. `@UI.lineItem` adds the button to each row of the table,
`@UI.identification` to the page of the processed object; leave out what you do not need. ABAP-PRC enables the button
only if the object can be resumed.

```abap
@Metadata.layer: #CUSTOMER
annotate entity ZC_PRC_ProcessedObject with
{
  @UI.lineItem:       [ { type: #FOR_ACTION, dataAction: 'resumeProcessing', label: 'Resume Processing', inline: true } ]
  @UI.identification: [ { type: #FOR_ACTION, dataAction: 'resumeProcessing', label: 'Resume Processing' } ]
  UUID;
}
```

### Resume with your own action

Do not repeat the rules of ABAP-PRC: ask for them with `GET PERMISSIONS`, and execute `resumeProcessing` without
`PRIVILEGED`. Declare `authorization master ( global, instance )` and `action ( features : instance )` in your
behavior definition.

[`GET PERMISSIONS`](https://help.sap.com/docs/ABAP_PLATFORM_NEW/fc4c71aa50014fd1b43721701471913d/bde6a8b362b5475f864afd794ac464c8.html)
returns only restrictions:

| Processed object | Entry in `RESULT` | `FAILED` |
| --- | --- | --- |
| can be resumed | none | – |
| finished, or *Process From* is in the future | `perm-o-disabled` | – |
| user without `ZPRC_PROC` 16 | `perm-o-unauthorized` | – |
| does not exist | none | yes |

So "no entry" means allowed, but only if the object exists and is not in `FAILED`:

- Always read the objects with a `SELECT` from `ZR_PRC_ProcessedObjectTP`. It finds only what the user may see
  (`ZPRC_PROC` 03); the resume itself checks only 16.
- If there is no processed object, return *disabled* and *unauthorized* yourself: in a RAP handler, an initial value
  means enabled and allowed.

From the class `ZBP_R_PRC_DEMO_INBOUNDEQUI` of the demo, simplified:

```abap
SELECT FROM zr_prc_processedobjecttp
  FIELDS UUID, ExternalProcessedObjectUUID
  FOR ALL ENTRIES IN @keys
  WHERE ExternalProcessedObjectUUID = @keys-InboundUUID
    AND ProcessName                 = @zcl_prc_demo_create_equi_proc=>co_process_name
  INTO TABLE @DATA(objects).

GET PERMISSIONS ENTITY zr_prc_processedobjecttp
    FROM VALUE #( FOR o IN objects ( %key-uuid = o-UUID ) )
    REQUEST VALUE #( %action-resumeProcessing = if_abap_behv=>mk-on )
    RESULT DATA(permissions)
    FAILED DATA(prc_failed)
    REPORTED DATA(prc_reported).

LOOP AT objects INTO DATA(object).
  DATA(checked)    = xsdbool( NOT line_exists( prc_failed-processedobject[ uuid = object-UUID ] ) ).
  DATA(permission) = VALUE #( permissions-instances[ uuid = object-UUID ]-%action-resumeProcessing OPTIONAL ).
  " For the feature control of your action
  DATA(resumable)  = xsdbool( checked = abap_true AND permission = if_abap_behv=>perm-o-enabled ).
  " For the instance authorization of your action
  DATA(authorized) = xsdbool( checked = abap_true AND NOT permission O if_abap_behv=>perm-o-unauthorized ).
ENDLOOP.
```

- **Several processed objects for one record:** decide which one counts. For example every one that
  can be resumed, or only the latest one as in the demo "BAPIs in RAP".
- **Messages:** map `FAILED` and `REPORTED` of `resumeProcessing` to the `%tky` of your record. `REPORTED` has a message
  only if the object is locked; in all other cases add your own.
- **Avoid `PRIVILEGED`:** it switches off the check of `ZPRC_PROC` 16. Whoever may execute your action can then resume
  every object you pass, whatever the roles contain. Use it only if users should resume without 16, and replace
  `authorized` of the example with an authorization check of your own.
- **Your rules apply only to your action:** `resumeProcessing` stays part of your service and can be called directly.
  ABAP-PRC then checks `ZPRC_PROC` 16 and whether the object can be resumed, but not your own rules, e.g. no resume
  while the record is a draft. The same applies to the app *Processed Object* and to the retry job. Check a rule that
  must always hold in the step itself.
- **You need the action:** an annotation alone cannot put the action of ABAP-PRC at the top of your page. Fiori elements
  calls it for your entity, not for the processed object.

Complete example: the app *Demo: Inbound Equipment* in the demo repository – the behavior class
`ZBP_R_PRC_DEMO_INBOUNDEQUI` with its unit tests for each of these cases.

## More

- [Operations](operations.md) – monitoring routine, failed objects, troubleshooting
- [Error handling](error-handling.md) – how to read the messages of a step
- [Transactional model](transactional-model.md) – what a step saves, locks, queues, simulation
- [Authorizations](authorizations.md) – objects, roles, SU24
