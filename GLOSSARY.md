# Foundry Toolbox Patterns

A validation lab that tests enterprise design patterns for Microsoft Foundry Toolbox and records, with evidence, which ones actually work.

## Structure

**Pattern**:
One of the eight enterprise architectures under test, identified P01 through P08.
_Avoid_: Scenario, use case

**Variant**:
A separately testable case within a Pattern, such as P08a through P08g or P02a through P02c.
_Avoid_: Sub-pattern, flavor

**Sample**:
The runnable content that exercises one Pattern or Variant end to end; it lives in that Pattern's folder (or a Variant subfolder).
_Avoid_: Demo, example

**Lab**:
The shared deployed environment (Foundry account, projects A and B, observability, the MCP fixture, and the AI Gateway) that every Sample deploys into and tests against. Anything only one Pattern uses belongs to that Pattern, not the Lab.
_Avoid_: Sandbox, test environment

**MCP fixture**:
The Lab's own MCP server with known, deterministic tools, used as the downstream tool source so an Outcome reflects the Pattern under test rather than a third-party server.
_Avoid_: Mock server, echo server, test MCP

## Topologies

**Nested Toolbox**:
A Toolbox (the parent) that registers another Toolbox's MCP endpoint (the child) as one of its MCP tools.
_Avoid_: Toolbox federation, chained Toolbox

**Gateway federation**:
The standalone Azure AI Gateway publishing or aggregating MCP tools from one or more sources behind its own endpoint.
_Avoid_: Nesting, APIM federation

**AI Gateway**:
The standalone Azure AI Gateway product, never Azure API Management service or its legacy AI gateway SKU.
_Avoid_: APIM, API Management

## Results

**Outcome**:
The recorded result of a test, one of PASS, FAIL, BLOCKED, UNSUPPORTED, or NOT_RUN, always backed by evidence.
_Avoid_: Status, verdict

**First failing layer**:
The earliest layer in the call path (provisioning through telemetry) where a run breaks.
_Avoid_: Root cause, error point

**Evidence**:
The sanitized record of what a run actually sent and received, which backs an Outcome.
_Avoid_: Logs, proof

**Drift**:
An observed Outcome that differs from the Outcome a test expected.
_Avoid_: Regression, flake

**Hop**:
One caller-to-callee leg of the call path, such as client to AI Gateway or Toolbox to Toolbox.
_Avoid_: Link, segment

**Denial shape**:
How a refusal arrives: an HTTP 401, an HTTP 403, or an MCP result with `isError` set.
_Avoid_: Error format

**Positive control**:
The authorized twin of a denial test, which must succeed in the same run for the denial to count.
_Avoid_: Happy path, baseline
