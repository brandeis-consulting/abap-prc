# ABAP-PRC — ABAP Processing Center

**Build. Execute. Monitor. Retry. – Automated processes and mass processing in ABAP, with error handling,
notifications and restart.**

ABAP-PRC makes your processes transparent, controllable and resilient: you write the business logic, ABAP-PRC runs
it, shows every object and step in SAP Fiori apps, and turns every error into a readable failed step that is
retried or resumed.

**Use cases:** mass processing with select options · event handlers (RAP, business events) · backends of web APIs
(IDoc, RFC, OData, SOAP) · user exits · your Excel upload.

ABAP-PRC pays off when nobody waits for the result, or when a process needs several commits. Not for a single BAPI
from the UI – call it in the late save of the RAP business object. Details: [When to use](docs/when-to-use.md).

**Platforms:** SAP S/4HANA 2023 and 2025, on premise or as SAP S/4HANA Cloud Private Edition. SAP S/4HANA Cloud Public
Edition and SAP BTP, ABAP Environment are not supported and not planned for now. ABAP Cloud and clean core where possible.

**Status:** 1.0.0. What comes next: [Roadmap](ROADMAP.md).

[Getting started](docs/getting-started.md) · [Documentation](#documentation) · [Roadmap](ROADMAP.md) ·
[Changelog](CHANGELOG.md)

## What it does

| Area | Feature | What you get |
| --- | --- | --- |
| **Build** | Process engine | A process is a class with states and transitions; you write the steps, ABAP-PRC does error handling, commits, locks and parallel processing. |
| | Transactional model | Built on what RAP taught: every step runs in its own session and LUW, with a lock per object. |
| **Execute** | Single objects | Start a process from your code, a RAP event or a RAP save – at once, decoupled via bgPF, or in a job. |
| | Mass runs | A run job selects the objects; schedule it or start it from your Fiori app. |
| | Simulation | Test a run without saving: steps and messages are written, business data is not changed. |
| | Robustness | Business errors, exceptions, short dumps and `MESSAGE A/X` in a step end as a readable failed step; the other objects of the run go on. |
| **Monitor** | Fiori apps | *Processed Object*, *Processed Message* (all current errors grouped by message) and *Run* – for developers, operations and business users. |
| | Detailed logs | Every step with its messages, per object; one application log per run. |
| | Notifications | A mail when a run is finished and a mail for unresolved errors, both with links – and both ABAP-PRC processes with retry. |
| **Retry** | Automatic retry | The retry job heals locks and race conditions on its own. |
| | Resume | A user restarts a failed object at the failed step – per object or per error group. |
| | Consistency | The changes and the result of a step are saved together or not at all, as long as your code does not commit itself. |
| **Operations and quality** | Authorizations and life cycle | Authorizations per process and per run name; a clean-up job with a retention period. |
| | Installation kit | Install, update, repair and uninstall with the [abapGit Installation Kit](https://github.com/brandeis-consulting/abapgit-installation-kit). |
| | Demos | Mass runs, events, remote APIs – each runnable in your system. |
| | Tests | More than 300 integration and unit tests, and a test base for the transitions of your processes. |
| | Open source | MIT license, English and German texts, ABAP Cloud and clean core where possible. |


## Quickstart: install ABAP-PRC

Requirements: SAP S/4HANA 2023 or 2025, the [abapGit developer version](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/abapgit-developer-version.md)
(`ZABAPGIT`) and the [abapGit Installation Kit](https://github.com/brandeis-consulting/abapgit-installation-kit) 0.4.0 or
newer.
You work in the SAP GUI and in [ADT](https://tools.hana.ondemand.com/#abap) (Eclipse).

Check these prerequisites first, most are set up on SAP trial systems:

- **SSL to GitHub:** the system reaches `github.com` over HTTPS – see the kit's
  [abapGit page](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/abapgit-developer-version.md).
- **SAP Fiori launchpad, OData V4 and application jobs** work.
- **bgPF** (background processing framework) is set up, with the inbound destination `BGPF` in `SBGRFCCONF`
  ([SAP documentation](https://help.sap.com/docs/abap-cloud/abap-concepts/creating-default-destination-bgpf)). Without it,
  mass runs work, but objects started in the background stay in `START` until the retry job processes them, and *Resume*
  fails.

Plan about one hour on a trial if abapGit is already there: kit, ABAP-PRC with demos, the demo tour.

1. **Install the kit** once per system: do only step 1 of its
   [quickstart](https://github.com/brandeis-consulting/abapgit-installation-kit#quickstart-install-a-project) (local
   package `$ZAIK`). If an older kit is already there, update it first. The kit installs the [ABAP Fiori
   Deployer](https://github.com/brandeis-consulting/abap-fiori-deployer) (0.3.0 or newer) itself.
2. **Create the root package**, e.g. `ZABAP_PROCESSING_CENTER_ALL`, without superpackage, with ABAP language version *ABAP
   for Cloud Development*, in the software component and transport layer you want for ABAP-PRC – on a sandbox: software
   component `HOME` and the proposed transport layer. The kit creates all packages below it and records the objects in one
   workbench request of yours; what it does not record: [Follow-on
   systems](docs/installation.md#3-follow-on-systems).
3. **Start `ZAIK_INSTALL_AND_REPAIR`:** entry repository `https://github.com/brandeis-consulting/abap-prc`,
   **Load**, check *Demos* if you want to try it, your root package, your workbench request. *Fiori apps: deploy up
   to level*: **My user** on a sandbox or trial (it also creates the role `ZABAP_PROCESSING_CENTER` and assigns it to
   you), otherwise **Developer**. F8: the test run changes nothing except the kit's run log and lists every step.
4. **Run it:** choose **Run all steps – including critical ones** (the test run shows which steps are critical and
   why), F8 again. It takes about 7 to 12 minutes on a trial system – do not cancel it. A system with a short dialog
   time limit may stop it; then start it again with the same entries – it continues where it stopped. Green = installed.
5. **Finish the role**, on a sandbox or trial: in PFCG, enter `*` in the open fields `ZPRCNAME` and `ZPRCRUNAPP` of the
   role `ZABAP_PROCESSING_CENTER` and generate it. Elsewhere build roles for your users: [Example
   roles](docs/authorizations.md#2-example-1-a-new-process).
6. **Take the 30-minute tour** through the demos: [Getting started](docs/getting-started.md).

Every field and step of the kit: [Install a project](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/install-a-project.md).
Jobs, follow-on systems, update: [Installation](docs/installation.md).

## Concepts

| Term | Meaning |
| --- | --- |
| **Process** | Your business process as a class implementing `ZIF_PRC_PROCESS`, with a name (e.g. `DEMO_EQUI_ASSIGN_CONTRACT`). It defines states and transitions. |
| **Processed object** | One business object that runs through a process, e.g. one equipment. It always has a current state. |
| **State** | Where a processed object waits: `START`, your own states, `FINISHED`. |
| **Transition** | An allowed move from one state to the next, declared by the process (`get_transitions`). |
| **Transition handler** | The code – a local class of the process class – that runs in one state and moves the object to the next state, e.g. by calling a BAPI. |
| **Payload** | Optional JSON data of a processed object, given at creation and changed by its steps – keys, not data you read. |
| **Step** | One run of a transition handler for one object, in its own session and LUW. It succeeds (next state) or fails (state unchanged, retry). |
| **Header** | The one message that sums up a step – success or the reason of the failure; details follow as further messages. |
| **Due** | A processed object that may be processed now: not `FINISHED`, its last step not failed or its next retry time reached, and its *Process From* time passed. |
| **Retry job** | The application job that processes all due objects – failed ones whose retry time has come, and new ones created without immediate processing (`create` of the processing API). Without it these objects are never processed. |
| **Work package** | The objects one session of the engine processes one after the other: one per queue, one per object without queue; up to three run in parallel. |
| **Run** | Many processed objects started together by a run job, monitored as a whole in the Run app. |
| **Run name** | The name of a kind of run (e.g. `DEMO_RATE_ADJUSTMENT`), returned by the method `get_application_name` of the run job; the authorization for runs (`ZPRC_RUN`, field `ZPRCRUNAPP`) is per run name, the one for objects (`ZPRC_PROC`) per process. |

## Repositories

The kit installs `abap-prc` (core) and [abap-prc-tools](https://github.com/brandeis-consulting/abap-prc-tools), optionally
[abap-prc-demo](https://github.com/brandeis-consulting/abap-prc-demo) and
[abap-prc-test](https://github.com/brandeis-consulting/abap-prc-test). Packages and content:
[Installation](docs/installation.md#1-install-with-the-kit).

## Limitations

- The live refresh of the apps (event-driven side effects in RAP) needs SAP S/4HANA 2025.
- At most three [work packages](docs/transactional-model.md#parallel-processing) run in parallel, and the
  [retry intervals](docs/error-handling.md#retry) are fixed.
- A run has one process. [Simulation](docs/transactional-model.md#simulation-runs) and [end with an
  error](docs/error-handling.md#end-with-an-error) need a process with one step.

## Documentation

Use it:

- [Getting started](docs/getting-started.md) – the demos in about 30 minutes: run a process, see an error, resume,
  start a mass run
- [Apps](docs/apps.md) – Processed Object, Processed Message, Run
- [Installation](docs/installation.md) – after the kit: role, jobs, follow-on systems, update, uninstall
- [Operations](docs/operations.md) – monitoring, failed objects, troubleshooting
- [Authorizations and job setup](docs/authorizations.md) · [Jobs](docs/jobs.md) · [When to use](docs/when-to-use.md)

Build on it:

- [Building an application](docs/building-an-application.md) – your first process, step by step
- [API reference](docs/api-reference.md) – interfaces, classes and RAP actions you use
- [Error handling](docs/error-handling.md) – what happens with every kind of error in a step
- [Transactional model](docs/transactional-model.md) – sessions, LUWs, commits, locks, simulation
- [Golden rules](docs/golden-rules.md) · [Architecture](docs/architecture.md)

Project: [Roadmap](ROADMAP.md) · [Changelog](CHANGELOG.md) · [Upgrading from 0.1](docs/migration-0.1-to-0.2.md) ·
[Feedback](CONTRIBUTING.md) · [Security](SECURITY.md)

## Versioning

Semantic Versioning, tags `vX.Y.Z`. What is stable since 1.0: [Compatibility](docs/api-reference.md#compatibility).

## License

[MIT](LICENSE). Landing page: [brandeis.de/en/abap-processing-center](https://www.brandeis.de/en/abap-processing-center/).

The documentation is written to the best of our knowledge, without warranty or liability as set out in the MIT
License. SAP, ABAP, SAP S/4HANA, SAP Fiori and other SAP products and services mentioned are trademarks or
registered trademarks of SAP SE (or an SAP affiliate company) in Germany and other countries. Other product and
company names mentioned may be trademarks of their respective owners. ABAP-PRC is not an SAP product and is not
affiliated with, sponsored or endorsed by SAP SE.
