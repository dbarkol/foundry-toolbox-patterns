@description('Lab resource group region, or another supported Container Apps region.')
param location string = resourceGroup().location

var suffix = take(uniqueString(resourceGroup().id), 10)
var tags = { pattern: 'p05-delegation' }

resource registry 'Microsoft.ContainerRegistry/registries@2025-04-01' = {
  name: 'crp05${suffix}'
  location: location
  tags: tags
  sku: { name: 'Basic' }
  properties: {
    adminUserEnabled: false
  }
}

resource apps 'Microsoft.App/managedEnvironments@2024-03-01' = {
  name: 'cae-p05-${suffix}'
  location: location
  tags: tags
  properties: {}
}

output registryName string = registry.name
output appsEnvironmentName string = apps.name
