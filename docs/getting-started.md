# Getting started

For developers who installed ABAP-PRC with the demos and want to see it work in about 30 minutes. You create demo
data, run a process, watch it in the apps, start a mass run, look at an error and resume it.

You need ABAP-PRC installed with the repository *Demos* checked ([quickstart](../README.md#quickstart-install-abap-prc)),
[ADT](https://tools.hana.ondemand.com/#abap) (Eclipse) with a project on the system, and the SAP Fiori launchpad
(`/sap/bc/ui2/flp?sap-client=<client>`; find the apps with the App Finder).

## 1 Check your authorizations

Installed with *Fiori apps – deploy up to step* **My user**? The role `ZABAP_PROCESSING_CENTER` is assigned to you
and covers the apps, including starting the mass run from *Demo: Service Contracts* – go on with step 2.

Otherwise your user needs:

| Object | Field value | Activities | For |
| --- | --- | --- | --- |
| `ZPRC_PROC` | `ZPRCNAME` = `DEMO_EQUI_ASSIGN_CONTRACT`, `DEMO_SRV_CTR_ADJ_RUN` | 03, 16 | see and resume the objects |
| `ZPRC_RUN` | `ZPRCRUNAPP` = `DEMO_RATE_ADJUSTMENT` | 01, 03 | start and see the mass run |

and the launchpad catalog `ZABAP_PROCESSING_CENTER` in a role ([Role maintenance](authorizations.md#role-maintenance)): the three apps *Processing Center – Processed Object*,
*Processed Message* and *Run*, and the demo apps. Starting the mass run as a job (step 5) needs the SAP app
*Application Jobs* and its authorizations. Details: [Authorizations](authorizations.md).

## 2 Create the demo data

1. In ADT open class `ZCL_PRC_DEMO_COMMON_INIT` (package `ZABAP_PRC_DEMO_COMMON`).
2. Run it as ABAP application (F9). The console shows "Demo data initialized".

The class deletes and recreates all demo master data: 15 business partners, 5 materials, 3 equipment categories,
10,000 equipments and 50 service contracts with 9 items each. Run it again whenever you want to start from scratch.

## 3 Run a process

The standard example is the **equipment assignment**: when an equipment is created, it is assigned to the next free
item of a service contract. A local RAP event handler (`ZCL_PRC_DEMO_EQUI_EVT_HDL`) creates one processed object per
new equipment; the process `DEMO_EQUI_ASSIGN_CONTRACT` (`ZCL_PRC_DEMO_EQUI_ASSIGN_PROC`) does the assignment in one
step, decoupled via bgPF:

| State | Its transition handler | Next state on success |
| --- | --- | --- |
| `START` | `lcl_assign_to_srv_ctr`: assigns the equipment to the first free item of an open or in-process contract | `FINISHED` |

1. Open the app **Demo: Equipment** and create an equipment: an identifier of your choice and an equipment category.
2. Save. The equipment is created; its assignment runs right after in the background.

## 4 Watch it in the apps

Open the app **Processing Center – Processed Object**.

1. Filter by process `DEMO_EQUI_ASSIGN_CONTRACT`.
2. The row of your equipment shows state `FINISHED` and the header "Equipment … assigned to service contract …, item
   …".
3. Open it. Section *Processed Steps* lists the step with start state, end state and its messages. The link of the
   object leads to the equipment.
4. In the app **Demo: Service Contracts** the contract now has the equipment in the item.

No object, or it stays in `START` without a step? Then bgPF could not run: check the bgRFC setup (SBGRFCCONF,
supervisor destination and inbound destination) with your basis team – see the system prerequisites in the
[quickstart](../README.md#quickstart-install-abap-prc).

## 5 Start a mass run

The standard example for mass runs is the **rate adjustment run**: it adjusts the rates of service contracts as one
run – one run, one log, one row in the Run app. Two names belong to it: the **application** `DEMO_RATE_ADJUSTMENT`
names the run (Run app, authorization object `ZPRC_RUN`); the **process** `DEMO_SRV_CTR_ADJ_RUN`
(`ZCL_PRC_DEMO_ADJ_RUN_PROC`) processes each contract as a processed object (authorization object `ZPRC_PROC`). The
run job `ZCL_PRC_DEMO_ADJUST_RUN_JOB` selects the contracts. To show errors, the demo fails on purpose – about one
contract in five.

Start it in one of two ways:

- **From a Fiori app:** open *Demo: Service Contracts*, press **Adjust via Filter Values** and confirm the dialog.
  Leave *Simulation* unchecked for this tour.
- **As a job:** in the app *Application Jobs* create a job from template *ABAP-PRC Demo: Service Contract Adjustment
  Run* (`ZAJT_PRC_DEMO_ADJUST_RUN`). Leave the selection empty to take all contracts. The job starts in the cycle of
  the job scheduler, not immediately.

Then open **Processing Center – Run**:

1. The run moves to Started and then to Finished. A run started from the Fiori app is Planned until its job starts.
2. It shows the total number of objects, the successes and the errors.
3. Navigate from the run to its processed objects, and from an object to its steps and messages.

The log of the application job contains the start, all messages of the objects and the end of the run.

At the end the run sends you a mail (process `PRC_RUN_COMPLETED`). Without mail sending set up (SCOT) or without a
mail address in your user, that object is red in *Processed Object* – expected on a trial system.

A *Simulation* run processes the contracts without saving any change – only the steps are written; its objects end
`FINISHED`, so there is nothing to resume.

## 6 Look at an error

In **Processing Center – Processed Object**, filter by process `DEMO_SRV_CTR_ADJ_RUN` and open a red contract:

1. The header says what failed, e.g. "Contract …: Locked by another user."; the details follow below it.
2. *Error Handling* shows the retry count and the next retry. The object keeps its state; nothing of the failed step
   is saved.
3. In **Processing Center – Processed Message** the same errors appear grouped by cause.

## 7 Resume

1. In *Processed Object* select the red contract and press **Resume Processing**.
2. Refresh: the object is `FINISHED`. If the demo failed it again on purpose, resume once more.

In *Processed Message* you resume all objects of one error group at once. In a real system the **Retry Job**
processes failed objects again without anybody pressing a button – see [Jobs](jobs.md).

## 8 Optional: a lock error of the equipment assignment

A real lock instead of a simulated error, for those who want to see the retry of the equipment assignment. The
assignment changes the service contract and needs its lock. Hold the lock and create an equipment meanwhile. The
assignment takes the first open or in-process contract with a free item: after a fresh step 2 and exactly one
equipment from step 3, that is contract `3000000004`.

You need: an **external breakpoint** in ADT (not a session breakpoint), the **same user** in ADT and in the
launchpad, and debug authorization.

1. In ADT set an external breakpoint in method `save_modified` of the local saver class of
   `ZBP_PRC_DEMO_SERVICECONTRACT`.
2. In **Demo: Service Contracts** open contract `3000000004`, change it and save. The debugger stops: the contract
   is locked.
3. In a second browser tab create another equipment in **Demo: Equipment**.
4. In **Processing Center – Processed Object** its object is red: header "Equipment … could not be assigned to a
   service contract", detail "Service contract … is locked – the assignment will be retried".
5. Let the debugger continue, so the lock is released, then resume the object as in step 7.

## What you have seen

- Every object and every step runs in its own session and LUW. One failing object does not stop the others.
- A failed step is a readable error with header and details, not a lost object.
- Resume continues at the failed step – no duplicates, no gaps.
- A run groups many objects and is monitored as a whole.

## Next steps

- Build your own process: [Building an application](building-an-application.md).
- Rules for the code of a step: [Golden rules](golden-rules.md).
- More demo scenarios – BAPIs in RAP and in jobs, RFC inbound with several steps and a fork, a consistency check with
  findings: each demo package has a knowledge transfer document (KTD, opened in ADT with the package) with "Try it"
  steps. Start with the package `ZABAP_PROCESSING_CENTER_DEMO`.
- Schedule the jobs for retry, error mails and clean-up: [Jobs](jobs.md).
- The apps in detail: [Apps](apps.md).

## Reset

Run `ZCL_PRC_DEMO_COMMON_INIT` again.
