targetScope = 'subscription'

@minLength(1)
@maxLength(64)
@description('azd environment name; feeds the deterministic resource suffix.')
param environmentName string

@description('Region for every Lab resource. Sweden Central by default; East US 2 is the fallback.')
@allowed([
  'swedencentral'
  'eastus2'
])
param location string = 'swedencentral'

@description('Object ID of the deploying user; granted Foundry data-plane access. Set by azd.')
param principalId string = ''

@description('Principal type for principalId.')
@allowed([
  'User'
  'ServicePrincipal'
])
param principalType string = 'User'

var workload = 'toolboxpatterns'
var suffix = take(uniqueString(subscription().id, environmentName), 5)
var tags = {
  project: 'foundry-toolbox-patterns'
  environment: environmentName
  pattern: 'lab'
  'azd-env-name': environmentName
}

resource rg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: 'rg-${workload}-${suffix}'
  location: location
  tags: tags
}

module lab 'lab.bicep' = {
  name: 'lab'
  scope: rg
  params: {
    location: location
    workload: workload
    suffix: suffix
    tags: tags
    principalId: principalId
    principalType: principalType
  }
}

output AZURE_LOCATION string = location
output AZURE_RESOURCE_GROUP string = rg.name
output AZURE_AI_ACCOUNT_NAME string = lab.outputs.accountName
output AZURE_AI_ACCOUNT_ENDPOINT string = lab.outputs.accountEndpoint
output AZURE_AI_PROJECT_A_NAME string = lab.outputs.projectAName
output AZURE_AI_PROJECT_A_ENDPOINT string = lab.outputs.projectAEndpoint
output AZURE_AI_PROJECT_A_ID string = lab.outputs.projectAId
output AZURE_AI_PROJECT_B_NAME string = lab.outputs.projectBName
output AZURE_AI_PROJECT_B_ENDPOINT string = lab.outputs.projectBEndpoint
output AZURE_AI_PROJECT_B_ID string = lab.outputs.projectBId
// azure.ai.toolbox services deploy into this one project (proj-a) per azd environment.
output FOUNDRY_PROJECT_ENDPOINT string = lab.outputs.projectAEndpoint
output AZURE_LOG_ANALYTICS_WORKSPACE_ID string = lab.outputs.logAnalyticsId
output APPLICATIONINSIGHTS_CONNECTION_STRING string = lab.outputs.appInsightsConnectionString
