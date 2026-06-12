using './main.frontdoor.bicep'

// Set POSTGRES_ADMIN_PASSWORD before deploying:
//   export POSTGRES_ADMIN_PASSWORD='<YourStrongPassword>'
// Deploy:
//   az deployment group create \
//     --resource-group rg-eshop \
//     --template-file infra/main.frontdoor.bicep \
//     --parameters infra/main.frontdoor.bicepparam \
//     --parameters postgresAdminPassword=$POSTGRES_ADMIN_PASSWORD
//
// After deployment, approve the pending Azure Front Door private link requests on the
// WebApp, Identity API, and Webhook Client App Services if Azure leaves them in Pending state.

param namePrefix = 'eshopfjg'

param location = 'swedencentral'

param postgresAdminUser = 'eshopadmin'

param postgresAdminPassword = readEnvironmentVariable('POSTGRES_ADMIN_PASSWORD', '')

param frontDoorEndpointNames = {
  webApp: 'eshopfjg-webapp-fd'
  identityApi: 'eshopfjg-identity-fd'
  webhookClient: 'eshopfjg-webhookclient-fd'
}

param frontDoorDomainSuffix = 'azurefd.net'

param tags = {
  application: 'eShop'
  environment: 'production'
  managedBy: 'bicep'
  ingress: 'front-door'
}
