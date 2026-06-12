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

@description('Public host names exposed by Application Gateway')
param publicHostNames object = {
  webApp: '${namePrefix}-webapp.example.com'
  identityApi: '${namePrefix}-identity.example.com'
  webhookClient: '${namePrefix}-webhookclient.example.com'
}

@description('How Application Gateway publishes the frontend. "ports" exposes each public app on a dedicated port of the gateway public IP so DNS is optional. "hostnames" keeps multi-site listeners and requires DNS records for publicHostNames.')
@allowed([
  'ports'
  'hostnames'
])
param publicEndpointMode string = 'ports'

@description('Frontend ports used when publicEndpointMode is "ports". WebApp remains on the standard port; Identity API and Webhook Client use dedicated ports on the same public IP.')
param frontendPorts object = {
  webApp: 80
  identityApi: 8081
  webhookClient: 8082
}

@description('Base64-encoded PFX certificate for HTTPS listeners. Leave empty to deploy HTTP listeners for demo use.')
@secure()
param frontendCertificateData string = ''

@description('Password for the frontend PFX certificate')
@secure()
param frontendCertificatePassword string = ''

@description('Tags to apply to all resources')
param tags object = {
  application: 'eShop'
  environment: 'production'
}

var publicScheme = empty(frontendCertificateData) ? 'http' : 'https'
var defaultFrontendPort = empty(frontendCertificateData) ? 80 : 443
var webAppPortSuffix = frontendPorts.webApp == defaultFrontendPort ? '' : ':${frontendPorts.webApp}'
var identityApiPortSuffix = frontendPorts.identityApi == defaultFrontendPort ? '' : ':${frontendPorts.identityApi}'
var webhookClientPortSuffix = frontendPorts.webhookClient == defaultFrontendPort ? '' : ':${frontendPorts.webhookClient}'

resource publicIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: '${namePrefix}-appgw-pip'
  location: location
  tags: union(tags, {
    ingress: 'application-gateway'
  })
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

var publicBaseUrls = publicEndpointMode == 'hostnames'
  ? {
      webApp: '${publicScheme}://${publicHostNames.webApp}'
      identityApi: '${publicScheme}://${publicHostNames.identityApi}'
      webhookClient: '${publicScheme}://${publicHostNames.webhookClient}'
    }
  : {
      webApp: '${publicScheme}://${publicIp.properties.ipAddress}${webAppPortSuffix}'
      identityApi: '${publicScheme}://${publicIp.properties.ipAddress}${identityApiPortSuffix}'
      webhookClient: '${publicScheme}://${publicIp.properties.ipAddress}${webhookClientPortSuffix}'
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

module appGateway 'modules/appgateway.bicep' = {
  name: 'appGateway'
  params: {
    location: location
    namePrefix: namePrefix
    applicationGatewaySubnetId: platform.outputs.applicationGatewaySubnetId
    publicIpAddressId: publicIp.id
    publicEndpointMode: publicEndpointMode
    publicHostNames: publicHostNames
    frontendPorts: frontendPorts
    backendHostNames: {
      webApp: platform.outputs.webAppDefaultHostName
      identityApi: platform.outputs.identityApiDefaultHostName
      webhookClient: platform.outputs.webhookClientDefaultHostName
    }
    frontendCertificateData: frontendCertificateData
    frontendCertificatePassword: frontendCertificatePassword
    tags: union(tags, {
      ingress: 'application-gateway'
    })
  }
}

output applicationGatewayName string = appGateway.outputs.applicationGatewayName
output applicationGatewayPublicIp string = publicIp.properties.ipAddress
output webAppIngressHost string = publicEndpointMode == 'hostnames' ? publicHostNames.webApp : publicIp.properties.ipAddress
output identityIngressHost string = publicEndpointMode == 'hostnames' ? publicHostNames.identityApi : publicIp.properties.ipAddress
output webhookClientIngressHost string = publicEndpointMode == 'hostnames' ? publicHostNames.webhookClient : publicIp.properties.ipAddress
output webAppIngressUrl string = publicBaseUrls.webApp
output identityIngressUrl string = publicBaseUrls.identityApi
output webhookClientIngressUrl string = publicBaseUrls.webhookClient
