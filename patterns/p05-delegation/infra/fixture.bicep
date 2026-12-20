param registryName string
param appsEnvironmentName string
@description('Must match the Container Apps environment region.')
param location string = resourceGroup().location
@description('ACR repository and immutable digest, in repository@sha256:digest form.')
param imageReference string
@description('Application (client) ID of the single-tenant Entra fixture API.')
param fixtureApiClientId string
@description('Application (client) ID of the Entra OAuth client used by the Toolbox connection.')
param fixtureOAuthClientId string

var suffix = take(uniqueString(resourceGroup().id), 10)
var appName = 'ca-p05-${suffix}'
var tags = { pattern: 'p05-delegation' }
var acrPullRole = '7f951dda-4ed3-4680-a7ca-43fe172d538d'

resource registry 'Microsoft.ContainerRegistry/registries@2025-04-01' existing = {
  name: registryName
}

resource apps 'Microsoft.App/managedEnvironments@2024-03-01' existing = {
  name: appsEnvironmentName
}

var fixtureUrl = 'https://${appName}.${apps.properties.defaultDomain}/mcp'

resource pullIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-p05-${suffix}'
  location: location
  tags: tags
}

resource pullRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(registry.id, pullIdentity.id, acrPullRole)
  scope: registry
  properties: {
    principalId: pullIdentity.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', acrPullRole)
  }
}

resource fixture 'Microsoft.App/containerApps@2024-03-01' = {
  name: appName
  location: location
  tags: tags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: { '${pullIdentity.id}': {} }
  }
  properties: {
    managedEnvironmentId: apps.id
    configuration: {
      ingress: {
        external: true
        allowInsecure: false
        targetPort: 8000
        transport: 'auto'
      }
      registries: [
        {
          server: registry.properties.loginServer
          identity: pullIdentity.id
        }
      ]
    }
    template: {
      containers: [
        {
          name: 'fixture'
          image: '${registry.properties.loginServer}/${imageReference}'
          resources: { cpu: json('0.25'), memory: '0.5Gi' }
          env: [
            { name: 'ENTRA_TENANT_ID', value: tenant().tenantId }
            { name: 'FIXTURE_API_CLIENT_ID', value: fixtureApiClientId }
            { name: 'FIXTURE_OAUTH_CLIENT_ID', value: fixtureOAuthClientId }
            { name: 'FIXTURE_MCP_URL', value: fixtureUrl }
          ]
        }
      ]
      scale: { minReplicas: 0, maxReplicas: 1 }
    }
  }
  dependsOn: [pullRole]
}

output fixtureAppName string = fixture.name
output fixtureMcpUrl string = fixtureUrl
