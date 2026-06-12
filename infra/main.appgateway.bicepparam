using './main.appgateway.bicep'

// Set POSTGRES_ADMIN_PASSWORD before deploying:
//   export POSTGRES_ADMIN_PASSWORD='<YourStrongPassword>'
// Optional HTTPS certificate support:
//   export APPGW_CERT_PFX_BASE64=$(base64 -w0 <path-to-certificate.pfx>)
//   export APPGW_CERT_PASSWORD='<PfxPassword>'
// Deploy:
//   az deployment group create \
//     --resource-group rg-eshop \
//     --template-file infra/main.appgateway.bicep \
//     --parameters infra/main.appgateway.bicepparam \
//     --parameters postgresAdminPassword=$POSTGRES_ADMIN_PASSWORD
// Add the certificate parameters above if you want HTTPS listeners on Application Gateway.

param namePrefix = 'eshopfjg'

param location = 'swedencentral'

param postgresAdminUser = 'eshopadmin'

param postgresAdminPassword = readEnvironmentVariable('POSTGRES_ADMIN_PASSWORD', '')

param publicHostNames = {
  webApp: 'eshop-webapp.contoso.com'
  identityApi: 'eshop-identity.contoso.com'
  webhookClient: 'eshop-webhookclient.contoso.com'
}

param frontendCertificateData = ''

param frontendCertificatePassword = ''

param tags = {
  application: 'eShop'
  environment: 'production'
  managedBy: 'bicep'
  ingress: 'application-gateway'
}
