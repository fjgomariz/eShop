@description('Location for all resources')
param location string

@description('Name prefix for resources')
param namePrefix string

@description('Tags to apply to resources')
param tags object = {}

@description('Subnet ID dedicated to Application Gateway')
param applicationGatewaySubnetId string

@description('Public IP resource ID associated with the gateway')
param publicIpAddressId string

@description('How Application Gateway publishes the frontend endpoints')
@allowed([
  'ports'
  'hostnames'
])
param publicEndpointMode string = 'ports'

@description('Public host names exposed by the gateway')
param publicHostNames object

@description('Frontend ports used when publicEndpointMode is "ports"')
param frontendPorts object = {
  webApp: 80
  identityApi: 8081
  webhookClient: 8082
}

@description('Backend default host names for private App Services')
param backendHostNames object

@description('Base64-encoded PFX certificate for HTTPS listeners. Leave empty to deploy HTTP listeners for demo use.')
@secure()
param frontendCertificateData string = ''

@description('Password for the frontend PFX certificate')
@secure()
param frontendCertificatePassword string = ''

var listenerProtocol = empty(frontendCertificateData) ? 'Http' : 'Https'
var frontendPort = empty(frontendCertificateData) ? 80 : 443
var frontendPortName = empty(frontendCertificateData) ? 'frontend-http' : 'frontend-https'

resource appGateway 'Microsoft.Network/applicationGateways@2024-05-01' = {
  name: '${namePrefix}-appgw'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'WAF_v2'
      tier: 'WAF_v2'
      capacity: 1
    }
    gatewayIPConfigurations: [
      {
        name: 'appGatewayIpConfig'
        properties: {
          subnet: {
            id: applicationGatewaySubnetId
          }
        }
      }
    ]
    frontendIPConfigurations: [
      {
        name: 'publicFrontendIp'
        properties: {
          publicIPAddress: {
            id: publicIpAddressId
          }
        }
      }
    ]
    frontendPorts: publicEndpointMode == 'hostnames'
      ? [
          {
            name: frontendPortName
            properties: {
              port: frontendPort
            }
          }
        ]
      : [
          {
            name: 'webapp-frontend-port'
            properties: {
              port: frontendPorts.webApp
            }
          }
          {
            name: 'identity-frontend-port'
            properties: {
              port: frontendPorts.identityApi
            }
          }
          {
            name: 'webhookclient-frontend-port'
            properties: {
              port: frontendPorts.webhookClient
            }
          }
        ]
    sslCertificates: empty(frontendCertificateData) ? [] : [
      {
        name: 'frontend-certificate'
        properties: {
          data: frontendCertificateData
          password: frontendCertificatePassword
        }
      }
    ]
    backendAddressPools: [
      {
        name: 'webapp-pool'
        properties: {
          backendAddresses: [
            {
              fqdn: backendHostNames.webApp
            }
          ]
        }
      }
      {
        name: 'identity-pool'
        properties: {
          backendAddresses: [
            {
              fqdn: backendHostNames.identityApi
            }
          ]
        }
      }
      {
        name: 'webhookclient-pool'
        properties: {
          backendAddresses: [
            {
              fqdn: backendHostNames.webhookClient
            }
          ]
        }
      }
    ]
    probes: [
      {
        name: 'webapp-probe'
        properties: {
          protocol: 'Https'
          host: backendHostNames.webApp
          path: '/'
          interval: 30
          timeout: 30
          unhealthyThreshold: 3
          match: {
            statusCodes: [
              '200-399'
            ]
          }
        }
      }
      {
        name: 'identity-probe'
        properties: {
          protocol: 'Https'
          host: backendHostNames.identityApi
          path: '/'
          interval: 30
          timeout: 30
          unhealthyThreshold: 3
          match: {
            statusCodes: [
              '200-399'
            ]
          }
        }
      }
      {
        name: 'webhookclient-probe'
        properties: {
          protocol: 'Https'
          host: backendHostNames.webhookClient
          path: '/'
          interval: 30
          timeout: 30
          unhealthyThreshold: 3
          match: {
            statusCodes: [
              '200-399'
            ]
          }
        }
      }
    ]
    backendHttpSettingsCollection: [
      {
        name: 'webapp-setting'
        properties: {
          port: 443
          protocol: 'Https'
          cookieBasedAffinity: 'Disabled'
          pickHostNameFromBackendAddress: true
          requestTimeout: 30
          probe: {
            id: resourceId('Microsoft.Network/applicationGateways/probes', '${namePrefix}-appgw', 'webapp-probe')
          }
        }
      }
      {
        name: 'identity-setting'
        properties: {
          port: 443
          protocol: 'Https'
          cookieBasedAffinity: 'Disabled'
          pickHostNameFromBackendAddress: true
          requestTimeout: 30
          probe: {
            id: resourceId('Microsoft.Network/applicationGateways/probes', '${namePrefix}-appgw', 'identity-probe')
          }
        }
      }
      {
        name: 'webhookclient-setting'
        properties: {
          port: 443
          protocol: 'Https'
          cookieBasedAffinity: 'Disabled'
          pickHostNameFromBackendAddress: true
          requestTimeout: 30
          probe: {
            id: resourceId('Microsoft.Network/applicationGateways/probes', '${namePrefix}-appgw', 'webhookclient-probe')
          }
        }
      }
    ]
    httpListeners: publicEndpointMode == 'hostnames'
      ? [
          {
            name: 'webapp-listener'
            properties: union({
              frontendIPConfiguration: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendIPConfigurations', '${namePrefix}-appgw', 'publicFrontendIp')
              }
              frontendPort: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', '${namePrefix}-appgw', frontendPortName)
              }
              protocol: listenerProtocol
              hostName: publicHostNames.webApp
            }, empty(frontendCertificateData) ? {} : {
              sslCertificate: {
                id: resourceId('Microsoft.Network/applicationGateways/sslCertificates', '${namePrefix}-appgw', 'frontend-certificate')
              }
            })
          }
          {
            name: 'identity-listener'
            properties: union({
              frontendIPConfiguration: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendIPConfigurations', '${namePrefix}-appgw', 'publicFrontendIp')
              }
              frontendPort: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', '${namePrefix}-appgw', frontendPortName)
              }
              protocol: listenerProtocol
              hostName: publicHostNames.identityApi
            }, empty(frontendCertificateData) ? {} : {
              sslCertificate: {
                id: resourceId('Microsoft.Network/applicationGateways/sslCertificates', '${namePrefix}-appgw', 'frontend-certificate')
              }
            })
          }
          {
            name: 'webhookclient-listener'
            properties: union({
              frontendIPConfiguration: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendIPConfigurations', '${namePrefix}-appgw', 'publicFrontendIp')
              }
              frontendPort: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', '${namePrefix}-appgw', frontendPortName)
              }
              protocol: listenerProtocol
              hostName: publicHostNames.webhookClient
            }, empty(frontendCertificateData) ? {} : {
              sslCertificate: {
                id: resourceId('Microsoft.Network/applicationGateways/sslCertificates', '${namePrefix}-appgw', 'frontend-certificate')
              }
            })
          }
        ]
      : [
          {
            name: 'webapp-listener'
            properties: union({
              frontendIPConfiguration: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendIPConfigurations', '${namePrefix}-appgw', 'publicFrontendIp')
              }
              frontendPort: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', '${namePrefix}-appgw', 'webapp-frontend-port')
              }
              protocol: listenerProtocol
            }, empty(frontendCertificateData) ? {} : {
              sslCertificate: {
                id: resourceId('Microsoft.Network/applicationGateways/sslCertificates', '${namePrefix}-appgw', 'frontend-certificate')
              }
            })
          }
          {
            name: 'identity-listener'
            properties: union({
              frontendIPConfiguration: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendIPConfigurations', '${namePrefix}-appgw', 'publicFrontendIp')
              }
              frontendPort: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', '${namePrefix}-appgw', 'identity-frontend-port')
              }
              protocol: listenerProtocol
            }, empty(frontendCertificateData) ? {} : {
              sslCertificate: {
                id: resourceId('Microsoft.Network/applicationGateways/sslCertificates', '${namePrefix}-appgw', 'frontend-certificate')
              }
            })
          }
          {
            name: 'webhookclient-listener'
            properties: union({
              frontendIPConfiguration: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendIPConfigurations', '${namePrefix}-appgw', 'publicFrontendIp')
              }
              frontendPort: {
                id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', '${namePrefix}-appgw', 'webhookclient-frontend-port')
              }
              protocol: listenerProtocol
            }, empty(frontendCertificateData) ? {} : {
              sslCertificate: {
                id: resourceId('Microsoft.Network/applicationGateways/sslCertificates', '${namePrefix}-appgw', 'frontend-certificate')
              }
            })
          }
        ]
    requestRoutingRules: [
      {
        name: 'webapp-rule'
        properties: {
          ruleType: 'Basic'
          priority: 100
          httpListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', '${namePrefix}-appgw', 'webapp-listener')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', '${namePrefix}-appgw', 'webapp-pool')
          }
          backendHttpSettings: {
            id: resourceId('Microsoft.Network/applicationGateways/backendHttpSettingsCollection', '${namePrefix}-appgw', 'webapp-setting')
          }
        }
      }
      {
        name: 'identity-rule'
        properties: {
          ruleType: 'Basic'
          priority: 110
          httpListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', '${namePrefix}-appgw', 'identity-listener')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', '${namePrefix}-appgw', 'identity-pool')
          }
          backendHttpSettings: {
            id: resourceId('Microsoft.Network/applicationGateways/backendHttpSettingsCollection', '${namePrefix}-appgw', 'identity-setting')
          }
        }
      }
      {
        name: 'webhookclient-rule'
        properties: {
          ruleType: 'Basic'
          priority: 120
          httpListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', '${namePrefix}-appgw', 'webhookclient-listener')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', '${namePrefix}-appgw', 'webhookclient-pool')
          }
          backendHttpSettings: {
            id: resourceId('Microsoft.Network/applicationGateways/backendHttpSettingsCollection', '${namePrefix}-appgw', 'webhookclient-setting')
          }
        }
      }
    ]
    webApplicationFirewallConfiguration: {
      enabled: true
      firewallMode: 'Prevention'
      ruleSetType: 'OWASP'
      ruleSetVersion: '3.3'
    }
  }
}

output applicationGatewayName string = appGateway.name
