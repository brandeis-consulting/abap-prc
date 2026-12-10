# ABAP-PRC — ABAP Processing Center

**Build. Execute. Monitor. Retry. – Automated processes and mass processing in ABAP, with error handling,
notifications and restart.**

ABAP-PRC makes your processes transparent, controllable and resilient: you write the business logic, ABAP-PRC runs
it, shows every object and step in Fiori apps, and turns every error into a readable failed step that is retried or
resumed.

**Use cases:** mass processing with select options · event handlers (RAP, business events) · backends of web APIs
(IDoc, RFC, OData, SOAP) · user exits · your Excel upload.

ABAP-PRC pays off when nobody waits for the result, or when a process needs several commits. Not for a single BAPI
from the UI – call it in the late save of the RAP business object. Details: [When to use](docs/when-to-use.md).

**Platforms:** SAP S/4HANA 2023 and 2025, on premise and private cloud. SAP S/4HANA Cloud, Public Edition and SAP BTP,
ABAP Environment are not supported and not planned for now. ABAP Cloud and clean core where possible.

**Status:** 0.2.0 beta – **1.0 is planned for 2026-12-31**, then the topics of 2027: [Roadmap](ROADMAP.md).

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
| | Robustness | Business errors, exceptions, short dumps, `MESSAGE A/X` and syntax errors each end as a readable failed step – never as an aborted run. |
| **Monitor** | Fiori apps | *Processed Object*, *Processed Message* (errors grouped by cause) and *Run* – for developers, operations and business users. |
| | Detailed logs | Every step with its messages, per object; one application log per run. |
| | Notifications | A mail when a run is finished and a daily mail for unresolved errors, both with links – and both ABAP-PRC processes with retry. |
| **Retry** | Automatic retry | The retry job heals locks and race conditions on its own. |
| | Resume | A user restarts a failed object at the failed step – per object or per error group. |
| | Consistency | No duplicate and no missing records. |
| **Operations and quality** | Authorizations and life cycle | Authorizations per process and per run application; a clean-up job with a retention period. |
| | Installation kit | Install, update, repair and uninstall with the [ABAP Installation Kit](https://github.com/brandeis-consulting/abapgit-installation-kit). |
| | Demos | Mass runs, events, remote APIs – each runnable in your system. |
| | Tests | More than 300 integration and unit tests, about 90 % test coverage of the core, and a test base for the transitions of your processes. |
| | Open source | MIT license, English and German texts, ABAP Cloud and clean core where possible. |


## Quickstart: install ABAP-PRC

Requirements: SAP S/4HANA 2023 or 2025 (on premise, private cloud), the
[abapGit developer version](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/abapgit-developer-version.md)
(`ZABAPGIT`) and the [ABAP Installation Kit](https://github.com/brandeis-consulting/abapgit-installation-kit) 0.2 or
newer. You work in the SAP GUI and in [ADT](https://tools.hana.ondemand.com/#abap) (Eclipse).

System prerequisites – check them first, most are set up on SAP trial systems:

- **SSL to GitHub** (STRUST, SSL client *Anonymous*): the system reaches `github.com` over HTTPS – see the kit's
  [abapGit page](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/abapgit-developer-version.md).
- **SAP Fiori launchpad and OData V4** (SAP Gateway, `/IWFND/V4_ADMIN`): the apps are OData V4 services.
- **bgRFC for bgPF** (SBGRFCCONF: supervisor destination and an inbound destination for bgPF): processing in the
  background and *Resume* run via bgPF. Without it, new objects stay in `START` without a step.
- **Application jobs** (app *Application Jobs*): run jobs, retry, error mail and clean-up are application jobs.

Plan about one hour for a first installation on a trial: prerequisites, kit, ABAP-PRC with demos, the demo tour.

1. **Install the kit** once per system: see its
   [quickstart](https://github.com/brandeis-consulting/abapgit-installation-kit#quickstart-install-a-project)
   (report `ZAIK_INSTALL_AND_REPAIR` as a local object in `$TMP`).
2. **Create the root package** in ADT (*New → ABAP Package*), e.g. `ZABAP_PROCESSING_CENTER_ALL`, without
   superpackage, with ABAP language version *ABAP for Cloud Development*, in the software component and transport
   layer you want for ABAP-PRC – on a sandbox: software component `HOME` and the proposed transport layer. Create a
   workbench request first (SE09 or ADT); the kit records everything into it. The kit creates all packages below
   the root.
3. **Start `ZAIK_INSTALL_AND_REPAIR`:** entry repository `https://github.com/brandeis-consulting/abap-prc`,
   **Load**, check *Demos* if you want to try it, your root package, your workbench request. *Fiori apps – deploy up
   to step*: **My user** on a sandbox or trial (it also creates the role `ZABAP_PROCESSING_CENTER` and assigns it to
   you), otherwise **Developer**. F8: the test run changes nothing and lists every step.
4. **Run it:** choose **Run all steps – including critical ones** (the test run shows which steps are critical and
   why), F8 again. It takes about 7 to 12 minutes on a trial system – do not cancel it. A system with a short dialog
   time limit may stop it; then start it again with the same entries – it continues where it stopped. Green =
   installed: packages, repositories, launchpad catalog `ZABAP_PROCESSING_CENTER` with the apps, SU24 values.
   Open the launchpad with `/sap/bc/ui2/flp?sap-client=<client>`; the App Finder shows the apps.

Every field and step of the kit: [Install a project](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/install-a-project.md).
Then try the demos: [Getting started](docs/getting-started.md). For your users – role, jobs, follow-on systems:
[Installation](docs/installation.md).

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
| **Due** | A processed object that may be processed now: not `FINISHED`, its last step not failed or its next retry time reached, and its *Do Not Process Before* time passed. |
| **Retry job** | The application job that processes all due objects – failed ones whose retry time has come, and new ones created without immediate processing (`create` of the processing API). Without it these objects are never processed. |
| **Work package** | The objects one session of the engine processes one after the other: one per queue, one per object without queue; up to three run in parallel. |
| **Run** | Many processed objects started together by a run job, monitored as a whole in the Run app. |
| **Application** | The name of a kind of run (e.g. `DEMO_RATE_ADJUSTMENT`); the authorization for runs (`ZPRC_RUN`) is per application, the one for objects (`ZPRC_PROC`) per process. |

## Repositories

| Repository | Content | Installed |
| --- | --- | --- |
| [abap-prc](https://github.com/brandeis-consulting/abap-prc) | core: engine, APIs, apps, jobs | always |
| [abap-prc-tools](https://github.com/brandeis-consulting/abap-prc-tools) | test and demo data clean-up, German texts | always |
| [abap-prc-demo](https://github.com/brandeis-consulting/abap-prc-demo) | examples – not for productive systems | optional |
| [abap-prc-test](https://github.com/brandeis-consulting/abap-prc-test) | scenario and integration tests | optional |

Each repository has an ABAP Cloud tree and a Standard ABAP tree (`*_NAC`, on premise only). The core is written in
ABAP Cloud and calls its Standard ABAP parts dynamically.

## Limitations

- The public API is not stable before 1.0; see [Versioning](#versioning).
- Side-effect events for the live refresh of the apps need S/4HANA 2025.

## Documentation

Use it:

- [Getting started](docs/getting-started.md) – the demos in about 30 minutes: run a process, see an error, resume,
  start a mass run
- [Apps](docs/apps.md) – Processed Object, Processed Message, Run
- [Installation](docs/installation.md) – after the kit: role, jobs, follow-on systems, update, uninstall
- [Operations](docs/operations.md) – monitoring, failed objects, troubleshooting
- [Authorizations](docs/authorizations.md) · [Jobs](docs/jobs.md) · [When to use](docs/when-to-use.md)

Build on it:

- [Building an application](docs/building-an-application.md) – your first process, step by step
- [API reference](docs/api-reference.md) – interfaces, classes and RAP actions you use
- [Error handling](docs/error-handling.md) – what happens with every kind of error in a step
- [Transactional model](docs/transactional-model.md) – sessions, LUWs, commits, locks, simulation
- [Golden rules](docs/golden-rules.md) · [Architecture](docs/architecture.md)

Project: [Roadmap](ROADMAP.md) · [Changelog](CHANGELOG.md) · [Upgrading from 0.1](docs/migration-0.1-to-0.2.md) ·
[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md)

## Versioning

[Semantic Versioning](https://semver.org/spec/v2.0.0.html), tags `vX.Y.Z`. Before 1.0 a minor release may break your
code; every breaking change is listed in the [CHANGELOG](CHANGELOG.md) with what to do. Patch releases only fix. The
API is frozen with 1.0.

## License

[MIT](LICENSE). Landing page: [brandeis.de/en/abap-processing-center](https://www.brandeis.de/en/abap-processing-center/).
