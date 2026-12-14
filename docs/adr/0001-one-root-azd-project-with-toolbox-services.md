# One root azd project, with Toolboxes as azd services

The whole Lab and every Pattern deploy from a single root `azure.yaml` with `azd up`; new Patterns are added as services and Bicep modules, and a reader can deploy one Pattern with `azd deploy <service>`. Toolboxes are declared as `azure.ai.toolbox` services rather than Bicep because a Toolbox is a Foundry project data-plane object (`{project_endpoint}/toolboxes/...`), not an ARM resource type, so Bicep can't create it; Bicep still owns the account, projects, connections, and AI Gateway. Anything azd can't express (such as wiring a Nested Toolbox to another Toolbox's post-deploy endpoint) goes in a small, clearly marked `postdeploy` Python hook, never a Bicep `deploymentScript` workaround.

**Amendment: Toolboxes in proj-b.** The `azure.ai.toolboxes` extension deploys every `azure.ai.toolbox` service into the default azd environment's `FOUNDRY_PROJECT_ENDPOINT` (proj-a). No azure.yaml field selects another project, and azd allows only one `azure.ai.project` service. Toolboxes that must live in proj-b are therefore YAML definition files under their Variant's `toolboxes/` folder. One project-level `predeploy` Python hook deploys them with the `azure-ai-projects` SDK (`create_version`, then set the default). The hook is safe to re-run and publishes `TOOLBOX_<NAME>_MCP_ENDPOINT` the same way azd does. Rejected: `azd ai toolbox create --project-endpoint` (it can't update an existing Toolbox's tools, so every deploy would recreate it and reset versions and auto-pins) and a second azd environment for proj-b (manual `azd env select` switching and tangled provisioning).

## Considered Options

- **A Lab azd project plus one azd project per Pattern**: more modular, but two layers of azd environments to keep in sync for every reader.
- **Fully standalone Patterns, each with its own Foundry account**: simplest to read, but slow, costly, and P08 needs shared projects anyway.
- **Toolboxes created by Python SDK scripts in hooks**: works, but hides the declarative definition a reader would copy, and azd's built-in support is the native route.
