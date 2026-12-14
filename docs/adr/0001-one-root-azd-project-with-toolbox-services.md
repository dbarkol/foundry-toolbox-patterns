# One root azd project, with Toolboxes as azd services

The whole Lab and every Pattern deploy from a single root `azure.yaml` with `azd up`; new Patterns are added as services and Bicep modules, and a reader can deploy one Pattern with `azd deploy <service>`. Toolboxes are declared as `azure.ai.toolbox` services rather than Bicep because a Toolbox is a Foundry project data-plane object (`{project_endpoint}/toolboxes/...`), not an ARM resource type, so Bicep can't create it; Bicep still owns the account, projects, connections, and AI Gateway. Anything azd can't express (such as wiring a Nested Toolbox to another Toolbox's post-deploy endpoint) goes in a small, clearly marked `postdeploy` Python hook, never a Bicep `deploymentScript` workaround.

## Considered Options

- **A Lab azd project plus one azd project per Pattern**: more modular, but two layers of azd environments to keep in sync for every reader.
- **Fully standalone Patterns, each with its own Foundry account**: simplest to read, but slow, costly, and P08 needs shared projects anyway.
- **Toolboxes created by Python SDK scripts in hooks**: works, but hides the declarative definition a reader would copy, and azd's built-in support is the native route.
