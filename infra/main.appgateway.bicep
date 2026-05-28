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

module platform 'main.bicep' = {
  name: 'platform'
  params: {
    location: location
    namePrefix: namePrefix
    postgresAdminUser: postgresAdminUser
    postgresAdminPassword: postgresAdminPassword
    publicHostNames: publicHostNames
    tags: tags
  }
}

module appGateway 'modules/appgateway.bicep' = {
  name: 'appGateway'
  params: {
    location: location
    namePrefix: namePrefix
    applicationGatewaySubnetId: platform.outputs.applicationGatewaySubnetId
    publicHostNames: publicHostNames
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
output applicationGatewayPublicIp string = appGateway.outputs.publicIpAddress
output webAppIngressHost string = publicHostNames.webApp
output identityIngressHost string = publicHostNames.identityApi
output webhookClientIngressHost string = publicHostNames.webhookClient
