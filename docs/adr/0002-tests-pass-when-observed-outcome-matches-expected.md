# Tests pass when the observed Outcome matches the expected Outcome

Each test declares an expected Outcome and records the observed one. The test passes when the two match, so a green test can mean `UNSUPPORTED` or `FAIL` was confirmed. The Lab's findings are the observed Outcomes, not the test results, and this lets CI catch platform changes in either direction: a supported path that breaks, or an unsupported one that starts working. `BLOCKED` and `NOT_RUN` map to pytest skip, so a missing prerequisite, such as a second identity or quota, doesn't fail a run. The report still lists any that weren't expected.

## Considered Options

- **Green means PASS**: the intuitive choice, but known `UNSUPPORTED` findings would leave CI permanently red, or sit in xfail markers where the evidence gets lost.
- **No pass/fail, report only**: loses the CI signal when the platform changes.
