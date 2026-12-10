# Contributing to ABAP-PRC

Thank you for your interest. ABAP-PRC is in beta (0.x); feedback from real use is the most valuable contribution.

Pull requests: please open an issue first and agree on the change there; documentation fixes are welcome directly.

## Issues

Use [GitHub Issues](https://github.com/brandeis-consulting/abap-prc/issues) for

- **bugs** – with release (S/4HANA 2023 or 2025), ABAP-PRC version (tag), steps to reproduce, the messages of the
  failed step (Processed Object app) and, for aborts, the runtime error;
- **installation problems** – with abapGit version, the step of the [quickstart](README.md#quickstart-install-abap-prc) and the
  error text (or the findings of the installation kit);
- **enhancements** – describe the use case, not only the solution;
- **questions** and **documentation** gaps.

Please search existing issues first. Do not post system names, user names, passwords, tokens or business data.

## How the code is changed

The ABAP sources are not edited in GitHub. They are changed in an SAP system and pushed with abapGit:

- abapGit 1.134 or newer, folder logic `FULL` (package names must be identical in every system), ABAP language
  version "Any" in the repository settings – never "Ignore".
- Each repository has an `_AC` tree (ABAP for Cloud Development) and an `_NAC` tree (Standard ABAP, on premise
  only). Standard ABAP code goes into the `_NAC` tree, released (C1) and called dynamically from the ABAP Cloud core.
- Code must run on S/4HANA 2023 and 2025.
- Service groups, SU22/SU24 values, launchpad app descriptors and catalogs are not part of the repositories.
- Changes to Markdown files outside `/src/` (README, `docs/`) can be made directly in GitHub; abapGit reads only
  `/src/`.

## Code rules

- **Names:** public API with parameters `i_`, `e_`, `c_`, `r_` and constants `co_`; internal code Clean ABAP without
  prefixes.
- **Comments and ABAP Doc** in English, describing the current state – no history, no announcements, no TODOs, no
  commented-out code. One ABAP Doc header per class.
- **Make programming errors visible** instead of correcting them silently.
- **Process names:** test processes start with `TEST_`, demo processes with `DEMO_`; only processes of the core use
  `PRC_`.
- **Dynamic calls:** change caller and called class together and cover them by a test.

## Languages

English is the original language, German the only translation. Only texts visible to users are translated
(messages, data elements, domains, CDS labels and metadata extensions, job catalog entries and templates,
application log objects). Technical objects stay English ("keep in main language only" in the repository settings).

## Tests

- **Reproduce a bug with a failing test first**, then fix it.
- Real unit tests (one class on its own) go into the local test classes of their class (core repository); scenario
  and integration tests go into [abap-prc-test](https://github.com/brandeis-consulting/abap-prc-test). A test may
  use the demos (dynamically, skipped if they are missing); demos never use the test repository.
- `RISK LEVEL HARMLESS` on every level of a test class hierarchy, otherwise ABAP Unit silently runs 0 tests. Tests
  that commit or schedule a real job clean up in `teardown`.
- Run test classes one after another, never in parallel: a test lock allows one test run per system ("Another PRC
  test run is active").
- Run the tests before and after a change; do not continue while a test is red.

## Contact

Maintainer: Marcel Hermanns, [Brandeis Consulting](https://www.brandeis.de/en/abap-processing-center/). Questions
and ideas as [issues](https://github.com/brandeis-consulting/abap-prc/issues); security issues as described in
[SECURITY.md](SECURITY.md).
