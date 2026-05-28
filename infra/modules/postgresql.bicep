@description('Location for all resources')
param location string

@description('Name prefix for resources')
param namePrefix string

@description('PostgreSQL admin username')
param administratorLogin string

@description('PostgreSQL admin password')
@secure()
param administratorLoginPassword string

@description('Tags to apply to resources')
param tags object = {}

@description('Subnet ID used for private endpoints')
param privateEndpointSubnetId string

@description('Private DNS zone ID for PostgreSQL private endpoint')
param privateDnsZoneId string

resource postgresServer 'Microsoft.DBforPostgreSQL/flexibleServers@2025-08-01' = {
  name: '${namePrefix}-postgres'
  location: location
  tags: tags
  sku: {
    name: 'Standard_B2s'
    tier: 'Burstable'
  }
  properties: {
    administratorLogin: administratorLogin
    administratorLoginPassword: administratorLoginPassword
    version: '18'
    storage: {
      storageSizeGB: 32
    }
    backup: {
      backupRetentionDays: 7
      geoRedundantBackup: 'Disabled'
    }
    highAvailability: {
      mode: 'Disabled'
    }
    network: {
      publicNetworkAccess: 'Disabled'
    }
  }
}

resource postgresPrivateEndpoint 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: '${namePrefix}-postgres-pe'
  location: location
  tags: tags
  properties: {
    subnet: {
      id: privateEndpointSubnetId
    }
    privateLinkServiceConnections: [
      {
        name: '${namePrefix}-postgres-connection'
        properties: {
          privateLinkServiceId: postgresServer.id
          groupIds: [
            'postgresqlServer'
          ]
        }
      }
    ]
  }
}

resource postgresPrivateEndpointDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = {
  parent: postgresPrivateEndpoint
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'postgres-dns'
        properties: {
          privateDnsZoneId: privateDnsZoneId
        }
      }
    ]
  }
}

resource catalogDb 'Microsoft.DBforPostgreSQL/flexibleServers/databases@2025-08-01' = {
  parent: postgresServer
  name: 'CatalogDB'
}

resource orderingDb 'Microsoft.DBforPostgreSQL/flexibleServers/databases@2025-08-01' = {
  parent: postgresServer
  name: 'OrderingDB'
}

resource identityDb 'Microsoft.DBforPostgreSQL/flexibleServers/databases@2025-08-01' = {
  parent: postgresServer
  name: 'IdentityDB'
}

resource webhooksDb 'Microsoft.DBforPostgreSQL/flexibleServers/databases@2025-08-01' = {
  parent: postgresServer
  name: 'WebhooksDB'
}

var connectionStringBase = 'Host=${postgresServer.properties.fullyQualifiedDomainName};Username=${administratorLogin};Password=${administratorLoginPassword};SSL Mode=Require;Trust Server Certificate=true'

output serverFqdn string = postgresServer.properties.fullyQualifiedDomainName
output catalogDbConnectionString string = '${connectionStringBase};Database=CatalogDB'
output orderingDbConnectionString string = '${connectionStringBase};Database=OrderingDB'
output identityDbConnectionString string = '${connectionStringBase};Database=IdentityDB'
output webhooksDbConnectionString string = '${connectionStringBase};Database=WebhooksDB'
