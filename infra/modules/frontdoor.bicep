@description('Location for regional private link approval')
param location string

@description('Name prefix for resources')
param namePrefix string

@description('Tags to apply to resources')
param tags object = {}

@description('Endpoint names exposed by Azure Front Door')
param endpointNames object

@description('Private App Service backends published through Front Door')
param backendApps object

resource profile 'Microsoft.Cdn/profiles@2021-06-01' = {
  name: '${namePrefix}-afd'
  location: 'global'
  tags: tags
  sku: {
    name: 'Premium_AzureFrontDoor'
  }
}

resource wafPolicy 'Microsoft.Cdn/profiles/webApplicationFirewallPolicies@2021-06-01' = {
  name: '${namePrefix}-afd-waf'
  location: 'global'
  sku: {
    name: 'Premium_AzureFrontDoor'
  }
  properties: {
    policySettings: {
      enabledState: 'Enabled'
      mode: 'Prevention'
    }
    managedRules: {
      managedRuleSets: [
        {
          ruleSetType: 'DefaultRuleSet'
          ruleSetVersion: '1.0'
        }
      ]
    }
  }
}

resource webAppEndpoint 'Microsoft.Cdn/profiles/afdEndpoints@2021-06-01' = {
  name: '${profile.name}/${endpointNames.webApp}'
  location: 'global'
  properties: {
    enabledState: 'Enabled'
  }
}

resource identityEndpoint 'Microsoft.Cdn/profiles/afdEndpoints@2021-06-01' = {
  name: '${profile.name}/${endpointNames.identityApi}'
  location: 'global'
  properties: {
    enabledState: 'Enabled'
  }
}

resource webhookClientEndpoint 'Microsoft.Cdn/profiles/afdEndpoints@2021-06-01' = {
  name: '${profile.name}/${endpointNames.webhookClient}'
  location: 'global'
  properties: {
    enabledState: 'Enabled'
  }
}

resource webAppOriginGroup 'Microsoft.Cdn/profiles/originGroups@2021-06-01' = {
  name: '${profile.name}/webapp-origin-group'
  properties: {
    sessionAffinityState: 'Disabled'
    healthProbeSettings: {
      probeIntervalInSeconds: 120
      probePath: '/'
      probeProtocol: 'Https'
      probeRequestType: 'GET'
    }
    loadBalancingSettings: {
      sampleSize: 4
      successfulSamplesRequired: 3
    }
  }
}

resource identityOriginGroup 'Microsoft.Cdn/profiles/originGroups@2021-06-01' = {
  name: '${profile.name}/identity-origin-group'
  properties: {
    sessionAffinityState: 'Disabled'
    healthProbeSettings: {
      probeIntervalInSeconds: 120
      probePath: '/'
      probeProtocol: 'Https'
      probeRequestType: 'GET'
    }
    loadBalancingSettings: {
      sampleSize: 4
      successfulSamplesRequired: 3
    }
  }
}

resource webhookClientOriginGroup 'Microsoft.Cdn/profiles/originGroups@2021-06-01' = {
  name: '${profile.name}/webhookclient-origin-group'
  properties: {
    sessionAffinityState: 'Disabled'
    healthProbeSettings: {
      probeIntervalInSeconds: 120
      probePath: '/'
      probeProtocol: 'Https'
      probeRequestType: 'GET'
    }
    loadBalancingSettings: {
      sampleSize: 4
      successfulSamplesRequired: 3
    }
  }
}

resource webAppOrigin 'Microsoft.Cdn/profiles/originGroups/origins@2021-06-01' = {
  name: '${profile.name}/webapp-origin-group/webapp-origin'
  properties: {
    hostName: backendApps.webApp.hostName
    originHostHeader: backendApps.webApp.hostName
    httpPort: 80
    httpsPort: 443
    priority: 1
    weight: 1000
    sharedPrivateLinkResource: {
      privateLink: {
        id: backendApps.webApp.id
      }
      groupId: 'sites'
      privateLinkLocation: location
      requestMessage: 'Grant Azure Front Door access to the WebApp origin.'
    }
  }
}

resource identityOrigin 'Microsoft.Cdn/profiles/originGroups/origins@2021-06-01' = {
  name: '${profile.name}/identity-origin-group/identity-origin'
  properties: {
    hostName: backendApps.identityApi.hostName
    originHostHeader: backendApps.identityApi.hostName
    httpPort: 80
    httpsPort: 443
    priority: 1
    weight: 1000
    sharedPrivateLinkResource: {
      privateLink: {
        id: backendApps.identityApi.id
      }
      groupId: 'sites'
      privateLinkLocation: location
      requestMessage: 'Grant Azure Front Door access to the Identity origin.'
    }
  }
}

resource webhookClientOrigin 'Microsoft.Cdn/profiles/originGroups/origins@2021-06-01' = {
  name: '${profile.name}/webhookclient-origin-group/webhookclient-origin'
  properties: {
    hostName: backendApps.webhookClient.hostName
    originHostHeader: backendApps.webhookClient.hostName
    httpPort: 80
    httpsPort: 443
    priority: 1
    weight: 1000
    sharedPrivateLinkResource: {
      privateLink: {
        id: backendApps.webhookClient.id
      }
      groupId: 'sites'
      privateLinkLocation: location
      requestMessage: 'Grant Azure Front Door access to the Webhook Client origin.'
    }
  }
}

resource webAppRoute 'Microsoft.Cdn/profiles/afdEndpoints/routes@2021-06-01' = {
  name: '${profile.name}/${endpointNames.webApp}/webapp-route'
  properties: {
    originGroup: {
      id: webAppOriginGroup.id
    }
    supportedProtocols: [
      'Https'
    ]
    patternsToMatch: [
      '/*'
    ]
    forwardingProtocol: 'HttpsOnly'
    httpsRedirect: 'Enabled'
    linkToDefaultDomain: 'Enabled'
    enabledState: 'Enabled'
  }
}

resource identityRoute 'Microsoft.Cdn/profiles/afdEndpoints/routes@2021-06-01' = {
  name: '${profile.name}/${endpointNames.identityApi}/identity-route'
  properties: {
    originGroup: {
      id: identityOriginGroup.id
    }
    supportedProtocols: [
      'Https'
    ]
    patternsToMatch: [
      '/*'
    ]
    forwardingProtocol: 'HttpsOnly'
    httpsRedirect: 'Enabled'
    linkToDefaultDomain: 'Enabled'
    enabledState: 'Enabled'
  }
}

resource webhookClientRoute 'Microsoft.Cdn/profiles/afdEndpoints/routes@2021-06-01' = {
  name: '${profile.name}/${endpointNames.webhookClient}/webhookclient-route'
  properties: {
    originGroup: {
      id: webhookClientOriginGroup.id
    }
    supportedProtocols: [
      'Https'
    ]
    patternsToMatch: [
      '/*'
    ]
    forwardingProtocol: 'HttpsOnly'
    httpsRedirect: 'Enabled'
    linkToDefaultDomain: 'Enabled'
    enabledState: 'Enabled'
  }
}

resource securityPolicy 'Microsoft.Cdn/profiles/securityPolicies@2021-06-01' = {
  name: '${profile.name}/default-waf-security-policy'
  properties: {
    parameters: {
      type: 'WebApplicationFirewall'
      wafPolicy: {
        id: wafPolicy.id
      }
      associations: [
        {
          domains: [
            {
              id: webAppEndpoint.id
            }
            {
              id: identityEndpoint.id
            }
            {
              id: webhookClientEndpoint.id
            }
          ]
          patternsToMatch: [
            '/*'
          ]
        }
      ]
    }
  }
}

output profileName string = profile.name
output webAppFrontDoorHost string = '${endpointNames.webApp}.azurefd.net'
output identityFrontDoorHost string = '${endpointNames.identityApi}.azurefd.net'
output webhookClientFrontDoorHost string = '${endpointNames.webhookClient}.azurefd.net'
