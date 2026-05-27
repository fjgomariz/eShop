@description('Name of the Redis cache to assign the access policy on')
param redisCacheName string

@description('Principal ID of the managed identity to grant data access')
param principalId string

@description('Alias for the principal in Redis access policy assignments')
param objectIdAlias string

@description('Redis built-in access policy to assign')
@allowed([
  'Data Owner'
  'Data Contributor'
  'Data Reader'
])
param accessPolicyName string = 'Data Contributor'

resource existingRedisCache 'Microsoft.Cache/redis@2023-08-01' existing = {
  name: redisCacheName
}

resource accessPolicyAssignment 'Microsoft.Cache/redis/accessPolicyAssignments@2023-08-01' = {
  name: guid(redisCacheName, principalId, accessPolicyName)
  parent: existingRedisCache
  properties: {
    accessPolicyName: accessPolicyName
    objectId: principalId
    objectIdAlias: objectIdAlias
  }
}
