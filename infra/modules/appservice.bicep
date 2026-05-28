@description('Location for all resources')
param location string

@description('Name for the app service')
param appName string

@description('App Service Plan ID')
param appServicePlanId string

@description('App settings (environment variables)')
param appSettings array = []

@description('Public network access for the app')
@allowed([
  'Enabled'
  'Disabled'
])
param publicNetworkAccess string = 'Enabled'

@description('Subnet ID for App Service VNet integration')
param vnetIntegrationSubnetId string = ''

@description('Tags to apply to resources')
param tags object = {}

resource appService 'Microsoft.Web/sites@2025-03-01' = {
  name: appName
  location: location
  tags: tags
  kind: 'app,linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: union({
    serverFarmId: appServicePlanId
    httpsOnly: true
    publicNetworkAccess: publicNetworkAccess
    siteConfig: union({
      linuxFxVersion: 'DOTNETCORE|10.0'
      alwaysOn: false
      http20Enabled: true
      minTlsVersion: '1.2'
      appSettings: appSettings
    }, empty(vnetIntegrationSubnetId) ? {} : {
      vnetRouteAllEnabled: true
    })
  }, empty(vnetIntegrationSubnetId) ? {} : {
    virtualNetworkSubnetId: vnetIntegrationSubnetId
  })
}

output appServiceName string = appService.name
output appServiceUrl string = 'https://${appService.properties.defaultHostName}'
output appServiceId string = appService.id
output defaultHostName string = appService.properties.defaultHostName
output principalId string = appService.identity.principalId
