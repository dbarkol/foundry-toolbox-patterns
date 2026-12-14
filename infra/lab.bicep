@description('Region for every Lab resource.')
param location string

@description('Workload token used in resource names.')
param workload string

@description('Deterministic 5-character suffix.')
param suffix string

param tags object

@description('Object ID granted Foundry data-plane access; skipped when empty.')
param principalId string = ''

param principalType string = 'User'

var projectNames = [
  'proj-a'
  'proj-b'
]

// Built-in "Azure AI User" (Foundry User): Microsoft.CognitiveServices/* data actions.
var foundryUserRoleId = '53ca6127-db72-4b80-b1b0-d745d6d5456d'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-${workload}-${suffix}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-${workload}-${suffix}'
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

resource account 'Microsoft.CognitiveServices/accounts@2025-06-01' = {
  name: 'aif-${workload}-${suffix}'
  location: location
  tags: tags
  kind: 'AIServices'
  sku: {
    name: 'S0'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    customSubDomainName: 'aif-${workload}-${suffix}'
    allowProjectManagement: true
    publicNetworkAccess: 'Enabled'
    disableLocalAuth: true
  }
}

resource appInsightsConnection 'Microsoft.CognitiveServices/accounts/connections@2025-06-01' = {
  parent: account
  name: appInsights.name
  properties: {
    category: 'AppInsights'
    target: appInsights.id
    authType: 'ApiKey'
    isSharedToAll: true
    credentials: {
      key: appInsights.properties.ConnectionString
    }
    metadata: {
      ApiType: 'Azure'
      ResourceId: appInsights.id
    }
  }
}

@batchSize(1)
resource projects 'Microsoft.CognitiveServices/accounts/projects@2025-06-01' = [
  for name in projectNames: {
    parent: account
    name: name
    location: location
    tags: tags
    identity: {
      type: 'SystemAssigned'
    }
    properties: {
      displayName: name
      description: 'Foundry Toolbox patterns Lab project ${name}.'
    }
  }
]

resource foundryUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(principalId)) {
  name: guid(account.id, principalId, foundryUserRoleId)
  scope: account
  properties: {
    principalId: principalId
    principalType: principalType
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', foundryUserRoleId)
  }
}

output accountName string = account.name
output accountEndpoint string = 'https://${account.properties.customSubDomainName}.services.ai.azure.com/'
output projectAName string = projects[0].name
output projectAId string = projects[0].id
output projectAEndpoint string = projects[0].properties.endpoints['AI Foundry API']
output projectBName string = projects[1].name
output projectBId string = projects[1].id
output projectBEndpoint string = projects[1].properties.endpoints['AI Foundry API']
output logAnalyticsId string = logAnalytics.id
output appInsightsConnectionString string = appInsights.properties.ConnectionString
