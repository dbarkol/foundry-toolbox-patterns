# Foundry Toolbox Patterns

A validation lab that tests enterprise design patterns for Microsoft Foundry Toolbox and records, with evidence, which ones actually work.

## Structure

**Pattern**:
One of the eight enterprise architectures under test, identified P01 through P08.
_Avoid_: Scenario, use case

**Variant**:
A separately testable case within a Pattern, such as P08a through P08h.
_Avoid_: Sub-pattern, flavor

**Sample**:
The runnable content that exercises one Pattern or Variant end to end; it lives in that Pattern's folder (or a Variant subfolder).
_Avoid_: Demo, example

**Lab**:
The shared deployed environment (Foundry account, projects A and B, observability, and optionally the AI Gateway) that every Sample deploys into and tests against.
_Avoid_: Sandbox, test environment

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
