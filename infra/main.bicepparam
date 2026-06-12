using './main.bicep'

// ─── Required parameters ──────────────────────────────────────────────────────
// This template now deploys the shared private application platform only.
// If you deploy it alone, every App Service stays private and no public ingress resource is created.
// Use infra/main.appgateway.bicep or infra/main.frontdoor.bicep for end-to-end ingress scenarios.
// Set POSTGRES_ADMIN_PASSWORD environment variable before deploying:
//   export POSTGRES_ADMIN_PASSWORD='<YourStrongPassword>'
//   az deployment group create \
//     --resource-group rg-eshop \
//     --template-file infra/main.bicep \
//     --parameters infra/main.bicepparam \
//     --parameters postgresAdminPassword=$POSTGRES_ADMIN_PASSWORD

// ─── Optional overrides ───────────────────────────────────────────────────────

param namePrefix = 'eshopfjg'

param location = 'swedencentral'

param postgresAdminUser = 'eshopadmin'

param postgresAdminPassword = readEnvironmentVariable('POSTGRES_ADMIN_PASSWORD', '')

param publicHostNames = {
  webApp: 'eshop-webapp.example.com'
  identityApi: 'eshop-identity.example.com'
  webhookClient: 'eshop-webhookclient.example.com'
}

param tags = {
  application: 'eShop'
  environment: 'production'
  managedBy: 'bicep'
}
