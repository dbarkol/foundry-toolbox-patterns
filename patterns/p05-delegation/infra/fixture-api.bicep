extension microsoftGraphV1

@description('Unique name of the fixture API app registration.')
param name string

@description('Application ID URI that prefixes the delegated scope.')
param identifierUri string

param scopeId string
param readerRoleId string
param visitorRoleId string
param auditorRoleId string

@description('OAuth client app IDs pre-authorized for Fixture.Access. Entra rejects pre-authorizing a scope in the update that creates it, so main.bicep applies this module twice.')
param preAuthorizedClientIds array = []

resource api 'Microsoft.Graph/applications@v1.0' = {
  uniqueName: name
  displayName: name
  signInAudience: 'AzureADMyOrg'
  identifierUris: [identifierUri]
  api: {
    requestedAccessTokenVersion: 2
    oauth2PermissionScopes: [
      {
        id: scopeId
        value: 'Fixture.Access'
        type: 'User'
        isEnabled: true
        adminConsentDisplayName: 'Access the P05 MCP fixture as the user'
        adminConsentDescription: 'Lets the Toolbox OAuth client call the P05 MCP fixture as the signed-in user.'
        userConsentDisplayName: 'Access the P05 MCP fixture as you'
        userConsentDescription: 'Lets the Toolbox OAuth client call the P05 MCP fixture as you.'
      }
    ]
    preAuthorizedApplications: [
      for clientId in preAuthorizedClientIds: {
        appId: clientId
        delegatedPermissionIds: [scopeId]
      }
    ]
  }
  appRoles: [
    {
      id: readerRoleId
      value: 'Fixture.Reader'
      displayName: 'Fixture reader'
      description: 'Read the synthetic release notes.'
      allowedMemberTypes: ['User']
      isEnabled: true
    }
    {
      id: visitorRoleId
      value: 'Fixture.Visitor'
      displayName: 'Fixture visitor'
      description: 'Sign in to the fixture without access to any synthetic resource.'
      allowedMemberTypes: ['User']
      isEnabled: true
    }
    {
      id: auditorRoleId
      value: 'Fixture.Auditor'
      displayName: 'Fixture auditor'
      description: 'Read the synthetic audit report.'
      allowedMemberTypes: ['User']
      isEnabled: true
    }
  ]
}

output appId string = api.appId
