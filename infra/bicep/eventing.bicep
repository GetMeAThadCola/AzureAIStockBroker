@description('Resource name prefix, e.g. aibroker-dev') param namePrefix string
@description('Location') param location string = 'westus3'
@description('Tags') param tags object = {}

var ehnsName = '${namePrefix}-ehns'
var wpsName  = '${namePrefix}-wps'

resource ehns 'Microsoft.EventHub/namespaces@2024-01-01-preview' = {
  name: ehnsName
  location: location
  tags: tags
  sku: { name: 'Standard', tier: 'Standard', capacity: 1 }
  properties: { isAutoInflateEnabled: true, maximumThroughputUnits: 2 }
}

resource ticks 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01-preview' = {
  name: '${ehns.name}/ticks'
  properties: { partitionCount: 4, messageRetentionInDays: 1 }
}

resource orders 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01-preview' = {
  name: '${ehns.name}/orders'
  properties: { partitionCount: 2, messageRetentionInDays: 1 }
}

resource fills 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01-preview' = {
  name: '${ehns.name}/fills'
  properties: { partitionCount: 2, messageRetentionInDays: 1 }
}

resource wps 'Microsoft.SignalRService/WebPubSub@2024-03-01' = {
  name: wpsName
  location: location
  tags: tags
  sku: { name: 'Standard_S1', capacity: 1 }
  properties: {
    liveTraceConfiguration: { enabled: false }
    tls: { clientCertEnabled: false }
    networkACLs: {
      defaultAction: 'Deny'
      publicNetwork: { allow: ['ServerConnection','ClientConnection','RESTAPI'] }
    }
  }
}
