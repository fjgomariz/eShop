@description('Location for all resources')
param location string

@description('Name prefix for resources')
param namePrefix string

@description('Tags to apply to resources')
param tags object = {}

@description('Subnet ID used for private endpoints')
param privateEndpointSubnetId string

@description('Private DNS zone ID for Service Bus private endpoint')
param privateDnsZoneId string

// Standard SKU: required for topics (pub/sub pattern)
resource serviceBusNamespace 'Microsoft.ServiceBus/namespaces@2024-01-01' = {
  name: '${namePrefix}-servicebus'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Standard'
  }
  properties: {
    publicNetworkAccess: 'Disabled'
    // Disable SAS authentication; require Managed Identity for all clients
    disableLocalAuth: true
  }
}

resource serviceBusPrivateEndpoint 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: '${namePrefix}-servicebus-pe'
  location: location
  tags: tags
  properties: {
    subnet: {
      id: privateEndpointSubnetId
    }
    privateLinkServiceConnections: [
      {
        name: '${namePrefix}-servicebus-connection'
        properties: {
          privateLinkServiceId: serviceBusNamespace.id
          groupIds: [
            'namespace'
          ]
        }
      }
    ]
  }
}

resource serviceBusPrivateEndpointDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = {
  parent: serviceBusPrivateEndpoint
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'servicebus-dns'
        properties: {
          privateDnsZoneId: privateDnsZoneId
        }
      }
    ]
  }
}

// Topics for each integration event
var topics = [
  'OrderStartedIntegrationEvent'
  'OrderStatusChangedToAwaitingValidationIntegrationEvent'
  'OrderStatusChangedToPaidIntegrationEvent'
  'OrderStatusChangedToPaidIntegrationEvent1'
  'OrderStatusChangedToStockConfirmedIntegrationEvent'
  'OrderStatusChangedToCancelledIntegrationEvent'
  'OrderStatusChangedToShippedIntegrationEvent'
  'OrderStatusChangedToSubmittedIntegrationEvent'
  'ProductPriceChangedIntegrationEvent'
  'UserCheckoutAcceptedIntegrationEvent'
  'OrderPaymentFailedIntegrationEvent'
  'OrderPaymentSucceededIntegrationEvent'
  'GracePeriodConfirmedIntegrationEvent'
  'OrderStockConfirmedIntegrationEvent'
  'OrderStockRejectedIntegrationEvent'
]

resource serviceBusTopics 'Microsoft.ServiceBus/namespaces/topics@2024-01-01' = [for topic in topics: {
  parent: serviceBusNamespace
  name: topic
  properties: {
    defaultMessageTimeToLive: 'P14D'
    maxSizeInMegabytes: 1024
    requiresDuplicateDetection: false
    enableBatchedOperations: true
  }
}]

// Subscriptions for each service
var subscriptions = [
  { topic: 'OrderStartedIntegrationEvent', name: 'Basket' }
  { topic: 'OrderStatusChangedToAwaitingValidationIntegrationEvent', name: 'Ordering' }
  { topic: 'OrderStatusChangedToPaidIntegrationEvent', name: 'Ordering' }
  { topic: 'OrderStatusChangedToStockConfirmedIntegrationEvent', name: 'Ordering' }
  { topic: 'OrderStatusChangedToCancelledIntegrationEvent', name: 'Ordering' }
  { topic: 'OrderStatusChangedToShippedIntegrationEvent', name: 'Ordering' }
  { topic: 'ProductPriceChangedIntegrationEvent', name: 'Basket' }
  { topic: 'UserCheckoutAcceptedIntegrationEvent', name: 'Ordering' }
  { topic: 'OrderPaymentFailedIntegrationEvent', name: 'OrderProcessor' }
  { topic: 'OrderPaymentSucceededIntegrationEvent', name: 'OrderProcessor' }
  { topic: 'OrderPaymentFailedIntegrationEvent', name: 'Ordering' }
  { topic: 'OrderPaymentSucceededIntegrationEvent', name: 'Ordering' }
  { topic: 'GracePeriodConfirmedIntegrationEvent', name: 'Ordering' }
  { topic: 'OrderStockConfirmedIntegrationEvent', name: 'Ordering' }
  { topic: 'OrderStockRejectedIntegrationEvent', name: 'Ordering' }
  { topic: 'OrderStatusChangedToPaidIntegrationEvent', name: 'Catalog' }
  { topic: 'OrderStatusChangedToPaidIntegrationEvent', name: 'Webhooks' }
  { topic: 'OrderStatusChangedToPaidIntegrationEvent1', name: 'Webhooks' }
  { topic: 'OrderStatusChangedToStockConfirmedIntegrationEvent', name: 'PaymentProcessor' }
  { topic: 'OrderStatusChangedToAwaitingValidationIntegrationEvent', name: 'Catalog' }
  { topic: 'ProductPriceChangedIntegrationEvent', name: 'Webhooks' }
  { topic: 'OrderStatusChangedToCancelledIntegrationEvent', name: 'Webhooks' }
  { topic: 'OrderStatusChangedToShippedIntegrationEvent', name: 'Webhooks' }
  { topic: 'OrderStatusChangedToAwaitingValidationIntegrationEvent', name: 'Ordering.webapp' }
  { topic: 'OrderStatusChangedToPaidIntegrationEvent', name: 'Ordering.webapp' }
  { topic: 'OrderStatusChangedToStockConfirmedIntegrationEvent', name: 'Ordering.webapp' }
  { topic: 'OrderStatusChangedToShippedIntegrationEvent', name: 'Ordering.webapp' }
  { topic: 'OrderStatusChangedToCancelledIntegrationEvent', name: 'Ordering.webapp' }
  { topic: 'OrderStatusChangedToSubmittedIntegrationEvent', name: 'Ordering.webapp' }
]

resource serviceBusSubscriptions 'Microsoft.ServiceBus/namespaces/topics/subscriptions@2024-01-01' = [for sub in subscriptions: {
  name: '${serviceBusNamespace.name}/${sub.topic}/${sub.name}'
  properties: {
    defaultMessageTimeToLive: 'P14D'
    lockDuration: 'PT1M'
    maxDeliveryCount: 10
    enableBatchedOperations: true
    deadLetteringOnMessageExpiration: true
  }
  dependsOn: [
    serviceBusTopics
  ]
}]

output serviceBusNamespaceName string = serviceBusNamespace.name
output serviceBusEndpoint string = 'Endpoint=sb://${serviceBusNamespace.name}.servicebus.windows.net/'
