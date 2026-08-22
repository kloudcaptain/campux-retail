// Campux Retail on Azure App Service — the PaaS deployment.
//
// Self-contained: it stands up everything the app needs inside one resource
// group — a container registry, a Postgres database, a Key Vault for the
// connection string, and a Web App for Containers to run the image. It does NOT
// depend on a landing zone, so you can deploy it on its own. (Landing a workload
// on a Keel landing zone is the optional advanced overlay — see docs/DEPLOY.md.)
//
// Deploy:
//   az group create -n campux-retail-rg -l eastus
//   az deployment group create -g campux-retail-rg \
//     -f deploy/app-service/main.bicep -p @deploy/app-service/main.parameters.json
//
// The image is pulled with the Web App's managed identity; the database
// connection is read from Key Vault, never baked into the app settings as a
// literal. Both are the secure default, and both are the interesting lesson.

@description('Short prefix for resource names, e.g. "campuxretail". Lowercase, no spaces.')
@minLength(3)
@maxLength(20)
param namePrefix string

@description('Region for all resources.')
param location string = resourceGroup().location

@description('Container image the Web App runs, e.g. "<acr>.azurecr.io/campux-retail:latest". After first deploy, build and push, then set this.')
param containerImage string = ''

@description('Postgres administrator login.')
param pgAdminLogin string = 'retailadmin'

@description('Postgres administrator password.')
@secure()
param pgAdminPassword string

@description('Tags applied to every resource. env/owner/costCenter are required if you land on a Keel landing zone — its policy denies untagged resources.')
param tags object = {
  env: 'dev'
  owner: 'cloud-team'
  costCenter: 'training'
}

var acrName = toLower('${namePrefix}acr')
var pgName = toLower('${namePrefix}-pg')
var kvName = toLower('${namePrefix}-kv')
var dbName = 'retail'
var connString = 'postgresql://${pgAdminLogin}:${pgAdminPassword}@${pgName}.postgres.database.azure.com:5432/${dbName}?sslmode=require'

// --- observability --------------------------------------------------------------

resource logs 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: '${namePrefix}-logs'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: '${namePrefix}-ai'
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logs.id
  }
}

// --- container registry ---------------------------------------------------------

resource acr 'Microsoft.ContainerRegistry/registries@2023-11-01-preview' = {
  name: acrName
  location: location
  tags: tags
  sku: { name: 'Basic' }
  properties: {
    adminUserEnabled: false // pull with managed identity, not a shared admin password
  }
}

// --- database -------------------------------------------------------------------

resource postgres 'Microsoft.DBforPostgreSQL/flexibleServers@2023-06-01-preview' = {
  name: pgName
  location: location
  tags: tags
  sku: { name: 'Standard_B1ms', tier: 'Burstable' }
  properties: {
    version: '16'
    administratorLogin: pgAdminLogin
    administratorLoginPassword: pgAdminPassword
    storage: { storageSizeGB: 32 }
    backup: { backupRetentionDays: 7 }
    highAvailability: { mode: 'Disabled' }
  }
}

resource pgDb 'Microsoft.DBforPostgreSQL/flexibleServers/databases@2023-06-01-preview' = {
  parent: postgres
  name: dbName
}

// First-run simplicity: allow other Azure services (the Web App) to reach the
// server. The private-endpoint upgrade — no public access at all — is documented
// in docs/DEPLOY.md, and mirrors Keel's deny-public-network posture.
resource pgAllowAzure 'Microsoft.DBforPostgreSQL/flexibleServers/firewallRules@2023-06-01-preview' = {
  parent: postgres
  name: 'AllowAzureServices'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

// --- secrets --------------------------------------------------------------------

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: kvName
  location: location
  tags: tags
  properties: {
    sku: { family: 'A', name: 'standard' }
    tenantId: subscription().tenantId
    enableRbacAuthorization: true // grant access with roles, not access policies
  }
}

resource dbUrlSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: keyVault
  name: 'database-url'
  properties: {
    value: connString
  }
}

// --- web app --------------------------------------------------------------------

resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: '${namePrefix}-plan'
  location: location
  tags: tags
  sku: { name: 'B1', tier: 'Basic' }
  kind: 'linux'
  properties: { reserved: true }
}

resource web 'Microsoft.Web/sites@2023-12-01' = {
  name: '${namePrefix}-web'
  location: location
  tags: tags
  kind: 'app,linux,container'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: empty(containerImage) ? 'DOCKER|mcr.microsoft.com/appsvc/staticsite:latest' : 'DOCKER|${containerImage}'
      acrUseManagedIdentityCreds: true
      healthCheckPath: '/healthz'
      alwaysOn: true
      appSettings: [
        // The platform sets the port; the image reads it. This is the same
        // PORT the container uses on AKS and on your laptop.
        { name: 'WEBSITES_PORT', value: '8000' }
        { name: 'PORT', value: '8000' }
        // Connection string resolved from Key Vault at runtime, not stored here.
        { name: 'DATABASE_URL', value: '@Microsoft.KeyVault(SecretUri=${dbUrlSecret.properties.secretUri})' }
        { name: 'APPLICATIONINSIGHTS_CONNECTION_STRING', value: appInsights.properties.ConnectionString }
        { name: 'DOCKER_REGISTRY_SERVER_URL', value: 'https://${acr.properties.loginServer}' }
      ]
    }
  }
}

// --- access the app's identity needs --------------------------------------------
// Key Vault Secrets User (read the connection string) and AcrPull (pull the image).

var kvSecretsUser = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')
var acrPull = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d')

resource kvRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: keyVault
  name: guid(keyVault.id, web.id, kvSecretsUser)
  properties: {
    roleDefinitionId: kvSecretsUser
    principalId: web.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource acrRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: acr
  name: guid(acr.id, web.id, acrPull)
  properties: {
    roleDefinitionId: acrPull
    principalId: web.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

output webUrl string = 'https://${web.properties.defaultHostName}'
output acrLoginServer string = acr.properties.loginServer
output keyVaultName string = keyVault.name
