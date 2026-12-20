extension microsoftGraphV1

@description('Region for the container registry. Defaults to the Lab region.')
param location string = resourceGroup().location

@description('Optional Container Apps region, for when the Lab region has no Container Apps capacity.')
param hostLocation string = ''

var appsLocation = empty(hostLocation) ? location : hostLocation

@description('Object ID of the deploying user (user A); assigned Fixture.Reader. Set by azd.')
param principalId string

@description('Optional object ID of approved test user B; assigned Fixture.Visitor.')
param visitorPrincipalId string = ''

@description('Image deployed by azd; empty on first provision, before azd has built the fixture.')
param fixtureImage string = ''

@description('Redirect URI Foundry generated for the OAuth connection; recorded by the postdeploy hook.')
param oauthRedirectUri string = ''

var suffix = take(uniqueString(resourceGroup().id, 'p05'), 6)
var tags = {
  project: 'foundry-toolbox-patterns'
  pattern: 'p05-delegation'
}
var identifierUri = 'api://${tenant().tenantId}/p05-fixture-${suffix}'
var scopeId = guid(resourceGroup().id, 'p05', 'Fixture.Access')
var readerRoleId = guid(resourceGroup().id, 'p05', 'Fixture.Reader')
var visitorRoleId = guid(resourceGroup().id, 'p05', 'Fixture.Visitor')
var auditorRoleId = guid(resourceGroup().id, 'p05', 'Fixture.Auditor')
var acrPullRoleId = '7f951dda-4ed3-4680-a7ca-43fe172d538d'
var appName = 'ca-p05-fixture-${suffix}'

// Entra registrations: the fixture API (resource) and the confidential client the Toolbox connection uses.
module apiApp 'fixture-api.bicep' = {
  name: 'p05-fixture-api'
  params: {
    name: 'app-p05-fixture-api-${suffix}'
    identifierUri: identifierUri
    scopeId: scopeId
    readerRoleId: readerRoleId
    visitorRoleId: visitorRoleId
    auditorRoleId: auditorRoleId
  }
}

resource oauthClient 'Microsoft.Graph/applications@v1.0' = {
  uniqueName: 'app-p05-toolbox-oauth-${suffix}'
  displayName: 'app-p05-toolbox-oauth-${suffix}'
  signInAudience: 'AzureADMyOrg'
  web: {
    redirectUris: empty(oauthRedirectUri) ? [] : [oauthRedirectUri]
  }
  requiredResourceAccess: [
    {
      resourceAppId: apiApp.outputs.appId
      resourceAccess: [
        {
          id: scopeId
          type: 'Scope'
        }
      ]
    }
  ]
}

resource oauthClientSp 'Microsoft.Graph/servicePrincipals@v1.0' = {
  appId: oauthClient.appId
}

module apiAppPreAuthorized 'fixture-api.bicep' = {
  name: 'p05-fixture-api-preauthorize'
  params: {
    name: 'app-p05-fixture-api-${suffix}'
    identifierUri: identifierUri
    scopeId: scopeId
    readerRoleId: readerRoleId
    visitorRoleId: visitorRoleId
    auditorRoleId: auditorRoleId
    preAuthorizedClientIds: [oauthClient.appId]
  }
}

resource apiSp 'Microsoft.Graph/servicePrincipals@v1.0' = {
  appId: apiAppPreAuthorized.outputs.appId
  appRoleAssignmentRequired: true
}

resource readerAssignment 'Microsoft.Graph/appRoleAssignedTo@v1.0' = {
  appRoleId: readerRoleId
  principalId: principalId
  resourceId: apiSp.id
}

resource visitorAssignment 'Microsoft.Graph/appRoleAssignedTo@v1.0' = if (!empty(visitorPrincipalId)) {
  appRoleId: visitorRoleId
  principalId: visitorPrincipalId
  resourceId: apiSp.id
}

// Fixture host. Container Apps managed identity is used only to pull the image.
resource registry 'Microsoft.ContainerRegistry/registries@2025-04-01' = {
  name: 'crp05${suffix}${take(uniqueString(subscription().id), 4)}'
  location: location
  tags: tags
  sku: { name: 'Basic' }
  properties: { adminUserEnabled: false }
}

resource pullIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-p05-fixture-${suffix}'
  location: location
  tags: tags
}

resource pullRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(registry.id, pullIdentity.id, acrPullRoleId)
  scope: registry
  properties: {
    principalId: pullIdentity.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', acrPullRoleId)
  }
}

resource apps 'Microsoft.App/managedEnvironments@2024-03-01' = {
  name: 'cae-p05-${suffix}'
  location: appsLocation
  tags: tags
  properties: {}
}

var fixtureUrl = 'https://${appName}.${apps.properties.defaultDomain}/mcp'

resource fixture 'Microsoft.App/containerApps@2024-03-01' = {
  name: appName
  location: appsLocation
  tags: union(tags, { 'azd-service-name': 'p05-fixture' })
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
        targetPort: 8080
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
          // Until azd builds the fixture, a public sample that also listens on 8080 holds the slot.
          image: empty(fixtureImage) ? 'mcr.microsoft.com/dotnet/samples:aspnetapp' : fixtureImage
          resources: { cpu: json('0.25'), memory: '0.5Gi' }
          env: [
            { name: 'ENTRA_TENANT_ID', value: tenant().tenantId }
            { name: 'FIXTURE_API_CLIENT_ID', value: apiAppPreAuthorized.outputs.appId }
            { name: 'FIXTURE_OAUTH_CLIENT_ID', value: oauthClient.appId }
            { name: 'FIXTURE_MCP_URL', value: fixtureUrl }
          ]
        }
      ]
      scale: { minReplicas: 0, maxReplicas: 1 }
    }
  }
  dependsOn: [pullRole]
}

output AZURE_CONTAINER_REGISTRY_ENDPOINT string = registry.properties.loginServer
output P05_TENANT_ID string = tenant().tenantId
output P05_FIXTURE_MCP_URL string = fixtureUrl
output P05_FIXTURE_APP_NAME string = fixture.name
output P05_FIXTURE_SCOPE string = '${identifierUri}/Fixture.Access'
output P05_FIXTURE_API_CLIENT_ID string = apiAppPreAuthorized.outputs.appId
output P05_FIXTURE_OAUTH_CLIENT_ID string = oauthClient.appId
