# Getting started

For developers who installed ABAP-PRC with the demos and want to see it work in about 30 minutes. You create demo
data, start a mass run, look at an error and resume it, then see an event start a process.

You need ABAP-PRC installed with the repository *Demos* checked
([quickstart](../README.md#quickstart-install-abap-prc)), [ADT](https://tools.hana.ondemand.com/#abap) (Eclipse)
with a project on the system, and the SAP Fiori launchpad (`/sap/bc/ui2/flp?sap-client=<client>`; find the apps with
the App Finder).

## 1 Check your authorizations

Finished the role in the [quickstart](../README.md#quickstart-install-abap-prc)? Then go on with step 2.

Otherwise you need a role ([Example roles](authorizations.md#2-example-1-a-new-process)) with these menu entries, which bring
`S_START`:

- the apps *Processed Object*, *Processed Message*, *Run*, *Demo: Equipment* and *Demo: Service Contracts*;
- the job catalog entry `ZAJC_PRC_DEMO_ADJUST_RUN`, to start the mass run.

and these authorizations:

| Object | Field value | Activities | For |
| --- | --- | --- | --- |
| `ZPRC_PROC` | `ZPRCNAME` = `DEMO_EQUI_ASSIGN_CONTRACT`, `DEMO_SRV_CTR_ADJ_RUN` | 03, 16 | see and resume the objects |
| `ZPRC_RUN` | `ZPRCRUNAPP` = `DEMO_RATE_ADJUSTMENT` | 01, 03 | start and see the mass run |

To start the mass run as a job (step 3), you also need the SAP app *Application Jobs*.

## 2 Create the demo data

1. In ADT open class `ZCL_PRC_DEMO_ALL_INIT` (package `ZABAP_PRC_DEMO_AC`).
2. Run it as ABAP application (F9). The console shows what was created and at the end "All demos initialized", or
   "Failed: …" with the parts that failed.

**The class deletes the content of the demo tables without asking, also your own changes. Do not run it in a productive
system.**

Among the new data are 50 service contracts and the equipments `0000000001` to `0000010000`.

## 3 Start a mass run

The example is the **rate adjustment run**: it adjusts the rates of many service contracts. The job class
`ZCL_PRC_DEMO_ADJUST_RUN_JOB` selects the contracts. Two names belong to it:

- `DEMO_RATE_ADJUSTMENT` is the **run name**: you find the run with it in the app *Run*.
- `DEMO_SRV_CTR_ADJ_RUN` is the **process** (class `ZCL_PRC_DEMO_ADJ_RUN_PROC`): each contract is one processed object
  of this process.

To show errors, the demo fails on purpose for about one contract in five.

Start the run in one of two ways:

- **From a Fiori app:** open *Demo: Service Contracts* (`#ABAP_PRC_Demo_ServiceContract-show`), press **Adjust via Filter
  Values** and confirm the dialog.
  Leave *Simulation* unchecked: a simulation leaves nothing to resume. The app then opens the run in
  **Processing Center – Run**.
- **As a job:** in the app *Application Jobs* create a job from the template *ABAP-PRC Demo: Service Contract Adjustment
  Run* (`ZAJT_PRC_DEMO_ADJUST_RUN`). Leave the selection empty to take all contracts. When the job has started, open
  **Processing Center – Run**.

In the app *Run*:

1. The status changes to *Started* and then to *Finished*. A run started from the Fiori app is *Planned* until its job
   starts, which is not immediately.
2. The run shows the total number of objects, the successes and the errors.
3. Navigate from the run to its processed objects, and from an object to its steps and messages.

The log of the job in *Application Jobs* also contains all messages of the objects.

At the end the run sends you a mail (process `PRC_RUN_COMPLETED`). Without a [mail service](operations.md#mails) or
without a mail address in your user, the processed object of this mail is red in *Processed Object*. On a trial system you
can ignore it.

## 4 Look at an error

In **Processing Center – Processed Object**, filter by process `DEMO_SRV_CTR_ADJ_RUN` and open a red contract:

1. The header says what failed, e.g. "Contract …: Locked by another user."; the details follow below it.
2. Section *Error Handling* shows the retry count and the next retry.
3. In **Processing Center – Processed Message** all current errors appear grouped by message.

## 5 Resume

1. In *Processed Object* select the red contract and press **Resume Processing**.
2. Refresh: the object is `FINISHED`. If the demo failed it again on purpose, resume once more. If the action itself fails,
   check bgPF ([prerequisites](../README.md#quickstart-install-abap-prc)).

In *Processed Message* you resume all objects with the same message at once. The retry job does it automatically, once
you schedule it: [Set up the jobs](authorizations.md#5-set-up-the-jobs).

## 6 See an event start a process

The example is the **equipment assignment**: when an equipment is created, the local RAP event handler
`ZCL_PRC_DEMO_EQUI_EVT_HDL` creates a processed object. The process `DEMO_EQUI_ASSIGN_CONTRACT` (class
`ZCL_PRC_DEMO_EQUI_ASSIGN_PROC`) assigns the equipment in the background (bgPF) to the first free item of an open or
in-process service contract, in one step from `START` to `FINISHED`.

1. Open the app **Demo: Equipment** and create an equipment: an identifier that does not exist yet and an equipment
   category. Save.
2. In **Processing Center – Processed Object**, filter by process `DEMO_EQUI_ASSIGN_CONTRACT`. The row of your equipment
   shows state `FINISHED` and the header "Equipment … assigned to service contract …, item …".
3. Open it. Section *Processed Steps* lists the step with start state, end state and its messages. The link of the
   object leads to the equipment.
4. In the app **Demo: Service Contracts** the contract now has the equipment in the item.

No object, or it stays in `START` without a step? Then bgPF could not run: check its setup
([prerequisites](../README.md#quickstart-install-abap-prc)).

## Next steps

- Build your own process: [Building an application](building-an-application.md).
- Rules for the code of a step: [Golden rules](golden-rules.md).
- Correct a wrong record and resume it: the app *Demo: Inbound Equipment*, step 3 of the tour in the
  [demo repository](https://github.com/brandeis-consulting/abap-prc-demo#getting-started). The other scenarios are there,
  too.
- Schedule the jobs for retry, error mails and clean-up: [Set up the jobs](authorizations.md#5-set-up-the-jobs).
- The apps in detail: [Apps](apps.md).

## Reset

Run `ZCL_PRC_DEMO_ALL_INIT` again. The runs and processed objects of this page stay. To remove them, delete them in the
apps *Run* and *Processed Object* (needs `ZPRC_RUN` and `ZPRC_PROC` 06).
