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

@description('Public host names exposed by the selected ingress layer')
param publicHostNames object = {
  webApp: '${namePrefix}-webapp.example.com'
  identityApi: '${namePrefix}-identity.example.com'
  webhookClient: '${namePrefix}-webhookclient.example.com'
}

@description('Public base URLs exposed by the selected ingress layer')
param publicBaseUrls object = {
  webApp: 'https://${publicHostNames.webApp}'
  identityApi: 'https://${publicHostNames.identityApi}'
  webhookClient: 'https://${publicHostNames.webhookClient}'
}

@description('Tags to apply to all resources')
param tags object = {
  application: 'eShop'
  environment: 'production'
}

// ─── Monitoring ───────────────────────────────────────────────────────────────

module appInsights 'modules/appinsights.bicep' = {
  name: 'appInsights'
  params: {
    location: location
    namePrefix: namePrefix
    tags: tags
  }
}

// ─── App Service Plan ─────────────────────────────────────────────────────────

module appServicePlan 'modules/appserviceplan.bicep' = {
  name: 'appServicePlan'
  params: {
    location: location
    namePrefix: namePrefix
    tags: tags
  }
}

// ─── Network Foundation ─────────────────────────────────────────────────────────

module network 'modules/network.bicep' = {
  name: 'network'
  params: {
    location: location
    namePrefix: namePrefix
    tags: tags
  }
}

// ─── Data & Messaging ─────────────────────────────────────────────────────────

module postgres 'modules/postgresql.bicep' = {
  name: 'postgres'
  params: {
    location: location
    namePrefix: namePrefix
    administratorLogin: postgresAdminUser
    administratorLoginPassword: postgresAdminPassword
    privateEndpointSubnetId: network.outputs.privateEndpointsSubnetId
    privateDnsZoneId: network.outputs.postgresPrivateDnsZoneId
    tags: tags
  }
}

module redis 'modules/redis.bicep' = {
  name: 'redis'
  params: {
    location: location
    namePrefix: namePrefix
    privateEndpointSubnetId: network.outputs.privateEndpointsSubnetId
    privateDnsZoneId: network.outputs.redisPrivateDnsZoneId
    tags: tags
  }
}

module serviceBus 'modules/servicebus.bicep' = {
  name: 'serviceBus'
  params: {
    location: location
    namePrefix: namePrefix
    tags: tags
  }
}

// ─── App Services ─────────────────────────────────────────────────────────────

var commonSettings = [
  {
    name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
    value: appInsights.outputs.appInsightsConnectionString
  }
  {
    name: 'ApplicationInsightsAgent_EXTENSION_VERSION'
    value: '~3'
  }
  {
    name: 'ASPNETCORE_ENVIRONMENT'
    value: 'Production'
  }
  {
    name: 'ASPNETCORE_FORWARDEDHEADERS_ENABLED'
    value: 'true'
  }
]

// Identity API
module identityApi 'modules/appservice.bicep' = {
  name: 'identityApi'
  params: {
    location: location
    appName: '${namePrefix}-identity-api'
    appServicePlanId: appServicePlan.outputs.appServicePlanId
    publicNetworkAccess: 'Disabled'
    vnetIntegrationSubnetId: network.outputs.appIntegrationSubnetId
    tags: tags
    appSettings: concat(commonSettings, [
      {
        name: 'ConnectionStrings__identitydb'
        value: postgres.outputs.identityDbConnectionString
      }
      {
        name: 'WebAppClient'
        value: publicBaseUrls.webApp
      }
      {
        name: 'WebhooksWebClient'
        value: publicBaseUrls.webhookClient
      }
      {
        name: 'BasketApiClient'
        value: 'https://${namePrefix}-basket-api.azurewebsites.net'
      }
      {
        name: 'OrderingApiClient'
        value: 'https://${namePrefix}-ordering-api.azurewebsites.net'
      }
      {
        name: 'WebhooksApiClient'
        value: 'https://${namePrefix}-webhooks-api.azurewebsites.net'
      }
    ])
  }
}

// Catalog API
module catalogApi 'modules/appservice.bicep' = {
  name: 'catalogApi'
  params: {
    location: location
    appName: '${namePrefix}-catalog-api'
    appServicePlanId: appServicePlan.outputs.appServicePlanId
    publicNetworkAccess: 'Disabled'
    vnetIntegrationSubnetId: network.outputs.appIntegrationSubnetId
    tags: tags
    appSettings: concat(commonSettings, [
      {
        name: 'ConnectionStrings__catalogdb'
        value: postgres.outputs.catalogDbConnectionString
      }
      {
        name: 'ConnectionStrings__EventBus'
        value: serviceBus.outputs.serviceBusEndpoint
      }
      {
        name: 'EventBus__SubscriptionClientName'
        value: 'Catalog'
      }
    ])
  }
}

// Basket API
module basketApi 'modules/appservice.bicep' = {
  name: 'basketApi'
  params: {
    location: location
    appName: '${namePrefix}-basket-api'
    appServicePlanId: appServicePlan.outputs.appServicePlanId
    publicNetworkAccess: 'Disabled'
    vnetIntegrationSubnetId: network.outputs.appIntegrationSubnetId
    tags: tags
    appSettings: concat(commonSettings, [
      {
        name: 'ConnectionStrings__Redis'
        value: redis.outputs.redisConnectionString
      }
      {
        name: 'ConnectionStrings__EventBus'
        value: serviceBus.outputs.serviceBusEndpoint
      }
      {
        name: 'EventBus__SubscriptionClientName'
        value: 'Basket'
      }
      {
        name: 'Identity__Url'
        value: identityApi.outputs.appServiceUrl
      }
    ])
  }
}

// Ordering API
module orderingApi 'modules/appservice.bicep' = {
  name: 'orderingApi'
  params: {
    location: location
    appName: '${namePrefix}-ordering-api'
    appServicePlanId: appServicePlan.outputs.appServicePlanId
    publicNetworkAccess: 'Disabled'
    vnetIntegrationSubnetId: network.outputs.appIntegrationSubnetId
    tags: tags
    appSettings: concat(commonSettings, [
      {
        name: 'ConnectionStrings__orderingdb'
        value: postgres.outputs.orderingDbConnectionString
      }
      {
        name: 'ConnectionStrings__EventBus'
        value: serviceBus.outputs.serviceBusEndpoint
      }
      {
        name: 'EventBus__SubscriptionClientName'
        value: 'Ordering'
      }
      {
        name: 'Identity__Url'
        value: identityApi.outputs.appServiceUrl
      }
    ])
  }
}

// Webhooks API
module webhooksApi 'modules/appservice.bicep' = {
  name: 'webhooksApi'
  params: {
    location: location
    appName: '${namePrefix}-webhooks-api'
    appServicePlanId: appServicePlan.outputs.appServicePlanId
    publicNetworkAccess: 'Disabled'
    vnetIntegrationSubnetId: network.outputs.appIntegrationSubnetId
    tags: tags
    appSettings: concat(commonSettings, [
      {
        name: 'ConnectionStrings__webhooksdb'
        value: postgres.outputs.webhooksDbConnectionString
      }
      {
        name: 'ConnectionStrings__EventBus'
        value: serviceBus.outputs.serviceBusEndpoint
      }
      {
        name: 'EventBus__SubscriptionClientName'
        value: 'Webhooks'
      }
      {
        name: 'Identity__Url'
        value: identityApi.outputs.appServiceUrl
      }
    ])
  }
}

// WebApp (Blazor Frontend)
module webApp 'modules/appservice.bicep' = {
  name: 'webApp'
  params: {
    location: location
    appName: '${namePrefix}-webapp'
    appServicePlanId: appServicePlan.outputs.appServicePlanId
    publicNetworkAccess: 'Disabled'
    vnetIntegrationSubnetId: network.outputs.appIntegrationSubnetId
    tags: tags
    appSettings: concat(commonSettings, [
      {
        name: 'ConnectionStrings__EventBus'
        value: serviceBus.outputs.serviceBusEndpoint
      }
      {
        name: 'EventBus__SubscriptionClientName'
        value: 'Ordering.webapp'
      }
      {
        name: 'Services__Basket'
        value: basketApi.outputs.appServiceUrl
      }
      {
        name: 'Services__Catalog'
        value: catalogApi.outputs.appServiceUrl
      }
      {
        name: 'Services__Ordering'
        value: orderingApi.outputs.appServiceUrl
      }
      {
        name: 'IdentityUrl'
        value: publicBaseUrls.identityApi
      }
      {
        name: 'CallBackUrl'
        value: publicBaseUrls.webApp
      }
    ])
  }
}

// WebhookClient
module webhookClient 'modules/appservice.bicep' = {
  name: 'webhookClient'
  params: {
    location: location
    appName: '${namePrefix}-webhookclient'
    appServicePlanId: appServicePlan.outputs.appServicePlanId
    publicNetworkAccess: 'Disabled'
    vnetIntegrationSubnetId: network.outputs.appIntegrationSubnetId
    tags: tags
    appSettings: concat(commonSettings, [
      {
        name: 'IdentityUrl'
        value: publicBaseUrls.identityApi
      }
      {
        name: 'CallBackUrl'
        value: publicBaseUrls.webhookClient
      }
      {
        name: 'WebhooksApiUrl'
        value: webhooksApi.outputs.appServiceUrl
      }
    ])
  }
}

// OrderProcessor (Worker)
module orderProcessor 'modules/appservice.bicep' = {
  name: 'orderProcessor'
  params: {
    location: location
    appName: '${namePrefix}-orderprocessor'
    appServicePlanId: appServicePlan.outputs.appServicePlanId
    publicNetworkAccess: 'Disabled'
    vnetIntegrationSubnetId: network.outputs.appIntegrationSubnetId
    tags: tags
    appSettings: concat(commonSettings, [
      {
        name: 'ConnectionStrings__orderingdb'
        value: postgres.outputs.orderingDbConnectionString
      }
      {
        name: 'ConnectionStrings__EventBus'
        value: serviceBus.outputs.serviceBusEndpoint
      }
      {
        name: 'EventBus__SubscriptionClientName'
        value: 'OrderProcessor'
      }
    ])
  }
}

// PaymentProcessor (Worker)
module paymentProcessor 'modules/appservice.bicep' = {
  name: 'paymentProcessor'
  params: {
    location: location
    appName: '${namePrefix}-paymentprocessor'
    appServicePlanId: appServicePlan.outputs.appServicePlanId
    publicNetworkAccess: 'Disabled'
    vnetIntegrationSubnetId: network.outputs.appIntegrationSubnetId
    tags: tags
    appSettings: concat(commonSettings, [
      {
        name: 'ConnectionStrings__EventBus'
        value: serviceBus.outputs.serviceBusEndpoint
      }
      {
        name: 'EventBus__SubscriptionClientName'
        value: 'PaymentProcessor'
      }
    ])
  }
}

// ─── Internal App Services Private Endpoints ───────────────────────────────────

module peIdentityApi 'modules/appservice-private-endpoint.bicep' = {
  name: 'pe-identity-api'
  params: {
    location: location
    appName: identityApi.outputs.appServiceName
    appServiceId: identityApi.outputs.appServiceId
    privateEndpointSubnetId: network.outputs.privateEndpointsSubnetId
    privateDnsZoneId: network.outputs.webAppsPrivateDnsZoneId
    tags: tags
  }
}

module peCatalogApi 'modules/appservice-private-endpoint.bicep' = {
  name: 'pe-catalog-api'
  params: {
    location: location
    appName: catalogApi.outputs.appServiceName
    appServiceId: catalogApi.outputs.appServiceId
    privateEndpointSubnetId: network.outputs.privateEndpointsSubnetId
    privateDnsZoneId: network.outputs.webAppsPrivateDnsZoneId
    tags: tags
  }
}

module peBasketApi 'modules/appservice-private-endpoint.bicep' = {
  name: 'pe-basket-api'
  params: {
    location: location
    appName: basketApi.outputs.appServiceName
    appServiceId: basketApi.outputs.appServiceId
    privateEndpointSubnetId: network.outputs.privateEndpointsSubnetId
    privateDnsZoneId: network.outputs.webAppsPrivateDnsZoneId
    tags: tags
  }
}

module peOrderingApi 'modules/appservice-private-endpoint.bicep' = {
  name: 'pe-ordering-api'
  params: {
    location: location
    appName: orderingApi.outputs.appServiceName
    appServiceId: orderingApi.outputs.appServiceId
    privateEndpointSubnetId: network.outputs.privateEndpointsSubnetId
    privateDnsZoneId: network.outputs.webAppsPrivateDnsZoneId
    tags: tags
  }
}

module peWebhooksApi 'modules/appservice-private-endpoint.bicep' = {
  name: 'pe-webhooks-api'
  params: {
    location: location
    appName: webhooksApi.outputs.appServiceName
    appServiceId: webhooksApi.outputs.appServiceId
    privateEndpointSubnetId: network.outputs.privateEndpointsSubnetId
    privateDnsZoneId: network.outputs.webAppsPrivateDnsZoneId
    tags: tags
  }
}

module peWebhookClient 'modules/appservice-private-endpoint.bicep' = {
  name: 'pe-webhook-client'
  params: {
    location: location
    appName: webhookClient.outputs.appServiceName
    appServiceId: webhookClient.outputs.appServiceId
    privateEndpointSubnetId: network.outputs.privateEndpointsSubnetId
    privateDnsZoneId: network.outputs.webAppsPrivateDnsZoneId
    tags: tags
  }
}

module peWebApp 'modules/appservice-private-endpoint.bicep' = {
  name: 'pe-webapp'
  params: {
    location: location
    appName: webApp.outputs.appServiceName
    appServiceId: webApp.outputs.appServiceId
    privateEndpointSubnetId: network.outputs.privateEndpointsSubnetId
    privateDnsZoneId: network.outputs.webAppsPrivateDnsZoneId
    tags: tags
  }
}

// ─── Service Bus Role Assignments (Managed Identity) ─────────────────────────
// Each app service that uses the event bus gets the Azure Service Bus Data Owner
// role on the namespace so it can publish and consume messages via Managed Identity.

module sbRoleCatalog 'modules/servicebus-roleassignment.bicep' = {
  name: 'sbRole-catalog'
  params: {
    serviceBusNamespaceName: serviceBus.outputs.serviceBusNamespaceName
    principalId: catalogApi.outputs.principalId
  }
}

module sbRoleBasket 'modules/servicebus-roleassignment.bicep' = {
  name: 'sbRole-basket'
  params: {
    serviceBusNamespaceName: serviceBus.outputs.serviceBusNamespaceName
    principalId: basketApi.outputs.principalId
  }
}

module sbRoleOrdering 'modules/servicebus-roleassignment.bicep' = {
  name: 'sbRole-ordering'
  params: {
    serviceBusNamespaceName: serviceBus.outputs.serviceBusNamespaceName
    principalId: orderingApi.outputs.principalId
  }
}

module sbRoleWebhooks 'modules/servicebus-roleassignment.bicep' = {
  name: 'sbRole-webhooks'
  params: {
    serviceBusNamespaceName: serviceBus.outputs.serviceBusNamespaceName
    principalId: webhooksApi.outputs.principalId
  }
}

module sbRoleWebApp 'modules/servicebus-roleassignment.bicep' = {
  name: 'sbRole-webapp'
  params: {
    serviceBusNamespaceName: serviceBus.outputs.serviceBusNamespaceName
    principalId: webApp.outputs.principalId
  }
}

module sbRoleOrderProcessor 'modules/servicebus-roleassignment.bicep' = {
  name: 'sbRole-orderprocessor'
  params: {
    serviceBusNamespaceName: serviceBus.outputs.serviceBusNamespaceName
    principalId: orderProcessor.outputs.principalId
  }
}

module sbRolePaymentProcessor 'modules/servicebus-roleassignment.bicep' = {
  name: 'sbRole-paymentprocessor'
  params: {
    serviceBusNamespaceName: serviceBus.outputs.serviceBusNamespaceName
    principalId: paymentProcessor.outputs.principalId
  }
}

// ─── Redis Access Policy Assignments (Managed Identity) ───────────────────────
// Each app service that uses Redis gets the Data Contributor access policy
// so it can read and write basket data via Managed Identity.

module redisRoleBasket 'modules/redis-accesspolicy-assignment.bicep' = {
  name: 'redisRole-basket'
  params: {
    redisCacheName: redis.outputs.redisCacheName
    principalId: basketApi.outputs.principalId
    objectIdAlias: '${namePrefix}-basket-api'
    accessPolicyName: 'Data Contributor'
  }
}

// ─── Outputs ──────────────────────────────────────────────────────────────────

output identityApiUrl string = identityApi.outputs.appServiceUrl
output catalogApiUrl string = catalogApi.outputs.appServiceUrl
output basketApiUrl string = basketApi.outputs.appServiceUrl
output orderingApiUrl string = orderingApi.outputs.appServiceUrl
output webhooksApiUrl string = webhooksApi.outputs.appServiceUrl
output webAppUrl string = webApp.outputs.appServiceUrl
output identityApiId string = identityApi.outputs.appServiceId
output webAppId string = webApp.outputs.appServiceId
output webhookClientId string = webhookClient.outputs.appServiceId
output identityApiDefaultHostName string = identityApi.outputs.defaultHostName
output webAppDefaultHostName string = webApp.outputs.defaultHostName
output webhookClientDefaultHostName string = webhookClient.outputs.defaultHostName
output applicationGatewaySubnetId string = network.outputs.applicationGatewaySubnetId
output appInsightsConnectionString string = appInsights.outputs.appInsightsConnectionString
output postgresServerFqdn string = postgres.outputs.serverFqdn
output redisHostName string = redis.outputs.redisHostName
