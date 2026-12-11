#### Connect with company account
```pwsh
Connect-Graph -Scopes DeviceManagementConfiguration.Read.All, DeviceManagementConfiguration.ReadWrite.All, DeviceManagementScripts.ReadWrite.All, DeviceManagementApps.ReadWrite.All
```
### Authenticate to Microsoft Graph PowerShell using secret - Invoke-RestMethod
```pwsh
$appid = $env:mg_x_root_01_id
$tenantid = $env:x_tenant
$secret = $env:mg_x_root_01_secret
$body =  @{
    Grant_Type    = "client_credentials"
    Scope         =  "https://graph.microsoft.com/.default"
    Client_Id     = $appid
    Client_Secret = $secret
}
$connection = Invoke-RestMethod `
    -Uri "https://login.microsoftonline.com/$tenantid/oauth2/v2.0/token" `
    -Method POST `
    -Body $body
$token = $connection.access_token
$secureToken = ConvertTo-SecureString $token -AsPlainText -Force
Connect-MgGraph -AccessToken $secureToken
Get-MgContext
```
### Filter
```powershell
$baseUri = "/beta/deviceManagement/configurationPolicies?`$filter=templateReference/templateFamily ne 'endpointSecurityApplicationControl'" 
$Policies = (Invoke-MgGraphRequest -Method GET -Uri $baseUri).value
$Policies | Select-Object name, id
(Invoke-MgGraphRequest -Method GET -Uri "/beta/deviceManagement/configurationPolicies/aa097174-2316-4883-9ee0-4d3e07e86a19?`$expand=settings" ) | ConvertTo-Json -Depth 100
```
### Pagination
```powershell
$baseUri = "https://graph.microsoft.com/beta/deviceManagement/configurationPolicies"
$allPolicies = @()
$uri = $baseUri
do {
    $response = Invoke-MgGraphRequest -Method GET -Uri $uri

    $allPolicies += $response.value
    $uri = $response.'@odata.nextLink'

} while ($uri)
$allPolicies | Select-Object name, id, @{Name="template"; Expression = {$_.templateReference.templateFamily}}
$allPolicies.Count
```
