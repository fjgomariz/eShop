@description('Location for all resources. Defaults to the resource group location.')
param location string = resourceGroup().location

@description('Short name prefix used for all resource names (e.g. "eshop")')
@minLength(3)
@maxLength(12)
param namePrefix string = 'eshop'

@description('PostgreSQL administrator username')
param postgresAdminUser string = 'eshopadmin'

@description('PostgreSQL administrator password')
@secure()
param postgresAdminPassword string

@description('Azure Front Door endpoint names')
param frontDoorEndpointNames object = {
  webApp: '${namePrefix}-webapp-fd'
  identityApi: '${namePrefix}-identity-fd'
  webhookClient: '${namePrefix}-webhookclient-fd'
}

@description('Hostname suffix used to build Azure Front Door default domains')
param frontDoorDomainSuffix string = 'azurefd.net'

@description('Tags to apply to all resources')
param tags object = {
  application: 'eShop'
  environment: 'production'
}

var publicHostNames = {
  webApp: '${frontDoorEndpointNames.webApp}.${frontDoorDomainSuffix}'
  identityApi: '${frontDoorEndpointNames.identityApi}.${frontDoorDomainSuffix}'
  webhookClient: '${frontDoorEndpointNames.webhookClient}.${frontDoorDomainSuffix}'
}

var publicBaseUrls = {
  webApp: 'https://${publicHostNames.webApp}'
  identityApi: 'https://${publicHostNames.identityApi}'
  webhookClient: 'https://${publicHostNames.webhookClient}'
}

module platform 'main.bicep' = {
  name: 'platform'
  params: {
    location: location
    namePrefix: namePrefix
    postgresAdminUser: postgresAdminUser
    postgresAdminPassword: postgresAdminPassword
    publicHostNames: publicHostNames
    publicBaseUrls: publicBaseUrls
    tags: tags
  }
}

module frontDoor 'modules/frontdoor.bicep' = {
  name: 'frontDoor'
  params: {
    location: location
    namePrefix: namePrefix
    endpointNames: frontDoorEndpointNames
    backendApps: {
      webApp: {
        id: platform.outputs.webAppId
        hostName: platform.outputs.webAppDefaultHostName
      }
      identityApi: {
        id: platform.outputs.identityApiId
        hostName: platform.outputs.identityApiDefaultHostName
      }
      webhookClient: {
        id: platform.outputs.webhookClientId
        hostName: platform.outputs.webhookClientDefaultHostName
      }
    }
    tags: union(tags, {
      ingress: 'front-door'
    })
  }
}

output frontDoorProfileName string = frontDoor.outputs.profileName
output webAppIngressHost string = frontDoor.outputs.webAppFrontDoorHost
output identityIngressHost string = frontDoor.outputs.identityFrontDoorHost
output webhookClientIngressHost string = frontDoor.outputs.webhookClientFrontDoorHost
