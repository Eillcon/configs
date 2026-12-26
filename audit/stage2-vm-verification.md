# Stage 2 VM acceptance

2026-12-26. User supplied a terminal screenshot on an Arch host in the configs directory after being asked to run the Stage 2 test suite.

Visible result: `Ran 38 tests in 0.360s` followed by `OK`; no skipped marker. The user reported the tests worked. The screenshot does not show the command, Git revision, package versions, or full output. Based on the requested command and expected count, accept the sandbox integration gate; do not claim assistant-operated VM tests, actual real-home deployment, or a verified full desktop.

Previous host-only test log remains unchanged as historical evidence.
