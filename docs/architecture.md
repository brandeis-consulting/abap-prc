# Architecture overview

A short overview for developers who build processes or want to understand what happens at runtime.

## Building blocks

| | For end users and operations | For developers |
| --- | --- | --- |
| **Apps** | Processed Object (monitoring per object, resume) · Processed Message (errors grouped, resume per group) · Run (monitor mass runs) | – |
| **Jobs** | Retry Job · Error Notification · Clean-up Job · run mail (automatically at the end of a run) | your own run job per application (base class `ZCL_PRC_RUN_JOB`) |
| **Business objects** | Processed Object (with steps and messages) · Run | non-transactional projections to embed status, resume and live refresh in your own apps |
| **APIs** | – | **Build:** `ZIF_PRC_PROCESS`, `ZIF_PRC_TRANSITION_HANDLER`, `ZCL_PRC_TRANSITION_HANDLR_BASE`, `ZIF_PRC_MESSAGE_HANDLER` · **Execute:** `ZCL_PRC_PROCESSING_API`, RAP action `createProcessedObject` · **Run:** `ZCL_PRC_RUN_JOB`, `initiateRun` / `ZCL_PRC_RUN_INITIATOR`, simulation · **Test:** `ZCL_PRC_TRANSITION_HANDLR_TEST` · **Extend:** BAdI `ZPRC_NOTIFICATION_CHANNEL`, metadata layer `#CUSTOMER` |

Everything not listed as public API is internal and may change without notice.

## Process model

A process (`ZIF_PRC_PROCESS`) defines a graph of states (`get_transitions`) and returns one transition handler per
start state (`get_transition_handler`). A processed object belongs to one process and moves from `START` to
`FINISHED` step by step. A state may have more than one outgoing transition; the handler decides the end state.
A single-step process is legitimate.

## Engine: three levels

Each level is a chain of layers implementing the same interface; each layer handles exactly one aspect.

| Level | Interface | Layers (outside → inside) |
| --- | --- | --- |
| List | `ZIF_PRC_PROCESSING_LIST` | selection of due objects → parallelization (one work package per queue or object without queue, up to 3 in parallel) → queue (a successor runs only when all predecessors are finished) |
| Object | `ZIF_PRC_PROCESSING_OBJECT` | drives one object step by step with a fresh message handler per step; stops at FINISHED, on error or when nothing happened |
| Step | `ZIF_PRC_PROCESSING_STEP` | see below |

### Step level

| Layer | Task |
| --- | --- |
| Event | raises an event when a step was written (apps refresh) |
| Log | writes the messages of the step to the application log (one log per run and work package) |
| Isolation | runs the step in its **own session**; an abort (short dump, `MESSAGE A/X`) becomes a failed step, the dump is assigned exactly |
| Lock | locks the object via the lock object shared with the business object; locked or already processed → nothing happens |
| Unexpected | unexpected exception → rollback, failed step with retry data |
| Expected | business error → rollback, failed step with retry data |
| Commit | `COMMIT ENTITIES`, then `COMMIT WORK` (classic update tasks), late messages of the save |
| Result | writes step, messages and object; findings keep the start state |
| Simulation | `COMMIT ENTITIES IN SIMULATION MODE` – checks that the changes can be saved |
| Core | instantiates the process, calls `perform_transition`, checks the next state against the graph |

No exception leaves the step level: every error ends as a readable failed step with retry, never as an abort of the
run. A locked object is not an error – nothing happens.

## Where the details are

- **Error kinds, headers and retry:** [Error handling](error-handling.md) – what each kind of error leads to, the
  header of a step and the [retry intervals](error-handling.md#retry).
- **Transactional model:** [Transactional model](transactional-model.md) – one LUW per step, commit, locks, queues,
  parallel work packages; rules for your code: [golden rules](golden-rules.md).
- **Message handler and findings:** [API reference](api-reference.md#zif_prc_message_handler) and
  [Error handling – Findings](error-handling.md#findings).
- **Runs and simulation:** [Jobs – Run jobs](jobs.md#run-jobs) and
  [Transactional model – Simulation runs](transactional-model.md#simulation-runs).
- **Notifications:** [Error handling – Notifications](error-handling.md#notifications); channels via BAdI
  `ZPRC_NOTIFICATION_CHANNEL`.

## ABAP Cloud and Standard ABAP

- The core, the engine and process classes are ABAP for Cloud Development. Process classes are ABAP Cloud or
  released (C1); BAPIs are called via a C1-released wrapper.
- Optional Standard ABAP helpers (packages `*_NAC`, C1-released, created dynamically – without them the core runs
  with reduced function):

  | Interface (ABAP Cloud) | Class (Standard ABAP) | Purpose |
  | --- | --- | --- |
  | `ZIF_PRC_UPDATE_TASK` | `ZCL_PRC_UPDATE_TASK_LOCAL` | `SET UPDATE TASK LOCAL` in the step |
  | `ZIF_PRC_DUMP_FINDER` | `ZCL_PRC_DUMP_FINDER` | find the short dump of a step; without it only a hint |
  | `ZIF_PRC_JOB_SCHEDULER` | `ZCL_PRC_JOB_SCHEDULER_NAC` | check and schedule job templates of both language versions |
  | `ZIF_PRC_SYSTEM_URL` | `ZCL_PRC_SYSTEM_URL` | system URL for links in mails on premise; without it mails have no links |

- Run job classes may be ABAP Cloud or Standard ABAP.

## Packages

```
ZABAP_PROCESSING_CENTER        core   → ZABAP_PRC_AC, ZABAP_PRC_NAC
ZABAP_PROCESSING_CENTER_TEST   tests  → ZABAP_PRC_TEST_AC, ZABAP_PRC_TEST_NAC
ZABAP_PROCESSING_CENTER_DEMO   demos  → ZABAP_PRC_DEMO_AC, ZABAP_PRC_DEMO_NAC
ZABAP_PROCESSING_CENTER_TOOLS  tools  → ZABAP_PRC_TOOLS_AC, ZABAP_PRC_TOOLS_NAC
```

- The `_AC` tree is ABAP Cloud, including the Fiori apps (`ZABAP_PRC_FIORI_APPS`, `ZABAP_PRC_DEMO_FIORI_APPS`).
  The `_NAC` tree is Standard ABAP, on premise only.
- The tools tree comes from the repository `abap-prc-tools`: German texts (`ZPRC_TRANSLATE_DE`) and deletion of test
  and demo data (`ZCL_PRC_DELETE_TEST_DEMO_DATA`).
- `ZABAP_PRC_PROCESS_API` holds the process definition (Build), `ZABAP_PRC_PROCESSING_API` the processing API
  (Execute).
- Package descriptions document the packages; demo packages carry a knowledge transfer document (KTD).
