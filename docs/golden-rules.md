# Golden rules for process developers

These rules apply to the code of a transition (`perform_transition`). ABAP-PRC owns the transaction of every step;
the rules keep your code inside that transaction.

## Reading data
- *Do:* Read the data you change in the step that changes it, after locking it: steps run in parallel.
- *Do:* Pass only keys from one step to the next via the payload, e.g. the number of a document created by the
  previous step.
- *Don't:* Read data in one step and use it in the next. If the next step fails and runs again much later, the data
  might be outdated.
- *Don't:* Rely on read buffers of BAPIs within the step that changed the data. Re-read in the next step: each step
  runs in a fresh session with fresh buffers.

## Writing data
- *Do:* Make all changes of a step one logical unit of work – one BAPI or function module, one or several RAP BOs
  via EML, or a combination, as long as no change depends on a commit of another change in the same step.
- *Don't:* Chain changes that need a commit in between (e.g. BAPI 2 needs the committed result of BAPI 1). Use two
  steps in a row. Only you as the developer know whether a BAPI needs a commit or relies on read caches.

## COMMIT WORK / COMMIT ENTITIES
- *Do:* Leave the commit to ABAP-PRC. It saves your changes together with the step result, or rolls everything back.
- *Don't:* Never use `COMMIT WORK`, `COMMIT ENTITIES`, `BAPI_TRANSACTION_COMMIT`, `ROLLBACK WORK` or
  `ROLLBACK ENTITIES`. A commit of your own saves half a step, and the retry creates duplicates; a rollback of your own
  loses your changes although the step is successful.
- *Do:* Give a BAPI that commits itself a step of its own.

Details: [Error handling – A commit in the transition](error-handling.md#a-commit-in-the-transition).

## Error handling
- *Do:* Report every result to the message handler you are given: `add_bapi_result`, `add_eml_modify_result`,
  `add_message_from_sy` (after `MESSAGE … INTO`), `add_exception`. A step only fails if the handler knows about the
  error. Every E, A or X fails the step – also an E in REPORTED of EML without FAILED. Merge several BAPI results
  before you pass them.
- *Do:* Report expected errors – e.g. of a consistency check – as findings (`i_fail_step = abap_false`) and return
  the start state. How findings work: [Error handling – Findings](error-handling.md#findings). For an error that no
  retry can solve: [End with an error](error-handling.md#end-with-an-error).
- *Do:* Return a success message of type S, I or W. Type E, A or X fails the step.
- *Don't:* Swallow errors.

## New sessions and background processing
- *Do:* Leave decoupling and parallel processing to ABAP-PRC: every step runs in its own session, work packages run in
  parallel. For asynchronous follow-up work, create a processed object via the Processing API (see below).
- *Don't:* Open a new session or LUW in a step: `DESTINATION 'NONE'`, `STARTING NEW TASK`, `IN BACKGROUND TASK`,
  `CL_ABAP_PARALLEL`, bgPF, `SUBMIT`, scheduling jobs. Work in another session survives a failed step; its dumps are not
  found and its locks collide with those of the step session. bgPF and `IN BACKGROUND TASK` start only with the commit,
  but the step does not notice if they fail.

## Follow-up work via the Processing API
- *Do:* In a transition use `create`, `create_and_schedule_bgpf` or `create_and_schedule_job` of
  `ZCL_PRC_PROCESSING_API`. They do not commit; the commit of the step saves the new objects.
- *Do:* Catch `CX_BGMC` / `CX_APJ_RT` when you schedule and report the error to the message handler.
- *Don't:* Never call `create_and_process` in a transition – it commits.

Methods and exceptions: [API reference – ZCL_PRC_PROCESSING_API](api-reference.md#zcl_prc_processing_api).

## Testing your transitions
- *Do:* Test a transition with the test base `ZCL_PRC_TRANSITION_HANDLR_TEST`: it runs one step like the engine
  (core and save simulation), without persistence. Check the header with `header` / `assert_header`. How to set up
  the test class: [API reference](api-reference.md#zcl_prc_transition_handlr_test).

## Remote calls
- *Do:* Give a synchronous remote call (RFC, HTTP) a step of its own, without other changes. It is not rolled back, and a
  retry repeats it: the receiver must tolerate the repetition.
