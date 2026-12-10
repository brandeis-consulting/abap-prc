# When to use ABAP-PRC

ABAP-PRC pays off wherever work runs without a user watching it, or in several steps that each need a commit of their own. It does not pay off for a single call that a user starts and waits for.

## Use it

### 1. Automated processes – one step or many

**Examples:** inbound communication (IDoc, RFC, an OData or SOAP service called by another system), a local RAP event or business event that triggers follow-up work, a user exit or BAdI that has to start something in another application.

**Why:** Nobody is waiting for the result. Without ABAP-PRC, an error ends up in a log that nobody reads – the application log, the update monitor, the bgRFC monitor. Or every team starts to build its own monitoring: a Z table with a status, a report for the retry, a mail when something fails. ABAP-PRC is that monitoring, once for all processes: a status and the messages per object, a resume after the cause is fixed, notifications, and a retention period for old data.

### 2. Mass runs – one step or many

**Examples:** a period-end adjustment of contracts, a mass change, a data migration, a consistency check of all open documents.

**Why:** Every object is processed on its own. One failing object does not stop the run, and only the failed objects are processed again. The run is visible as a whole, with a mail at the end, and each object has its own messages instead of one large log for the whole run. A check that expects errors reports them as *findings*: it does not stop at the first one, the object keeps all of them and stays red until they are fixed. Before the real run, a *simulation* processes the same objects and shows every result, but saves nothing – for processes that allow it.

### 3. From a user interaction – only with several steps

**Example:** A RAP action creates a document with BAPI A, and BAPI B creates a follow-up document for it.

**Why:** BAPI B only finds the document of BAPI A after it has been committed – but in the save of a RAP business object there is exactly one commit. Calling both BAPIs in the same save fails. ABAP-PRC registers the process in the save and runs each step afterwards with its own commit. The user sees the status of the process in the app they are working in and can resume it after an error.

## Do not use it

**On SAP S/4HANA Cloud, Public Edition or SAP BTP, ABAP Environment.** ABAP-PRC is not supported there and not planned
for now; it runs on S/4HANA 2023 and 2025, on premise and private cloud.

**From the UI, for a single BAPI or function module.** Call it in the save of the RAP business object (late save). The user gets the result and every error message immediately, in the same request. ABAP-PRC would only make it asynchronous, without any benefit.

## Rule of thumb

| Situation | One step | Several steps |
|---|---|---|
| Automated (no user waiting) | ABAP-PRC | ABAP-PRC |
| Mass run | ABAP-PRC | ABAP-PRC |
| User interaction | RAP save, without ABAP-PRC | ABAP-PRC |

## Examples in the demo repository

The [demo repository](https://github.com/brandeis-consulting/abap-prc-demo) shows both sides:

- *BAPIs in RAP*, scenarios 1 to 3: a single BAPI in the save of a RAP business object – no ABAP-PRC.
- *BAPIs in RAP*, scenario 4: a chain of two BAPIs started from the UI – with ABAP-PRC.
- *BAPIs in application jobs*: the same chain in a mass run, without and with ABAP-PRC side by side.
- Rate adjustment run of the service contracts (mass run, also as a simulation), equipment created via RFC (inbound), equipment assigned via a local RAP event (automated).
- Service contract consistency check: expected errors as findings, a run over all unreleased contracts, check and release from the app.
