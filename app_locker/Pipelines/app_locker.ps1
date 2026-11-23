param (
    [Parameter(Mandatory)]
    [String]
    $Environment
)

if ($Environment -eq "prod") {
    $policyName = "Windows 11 AppLocker"
}
elseif ($Environment -eq "test") {
    $policyName = "Windows 11 AppLocker Test"
}

$groupIdsTest = @(
    @{
        "target" = @{
            "@odata.type" = "#microsoft.graph.exclusionGroupAssignmentTarget"
            "groupId"     = "f7972140-fe00-4e32-8346-dda0513c4767"
        }
    }
    @{
        "target" = @{
            "@odata.type" = "#microsoft.graph.groupAssignmentTarget"
            "groupId"     = "6c85374c-5df1-47fc-88e1-926f5bb4f47e"
        }
    }
)
$groupIdsProd = @(
    @{
        "target" = @{
            "@odata.type" = "#microsoft.graph.exclusionGroupAssignmentTarget"
            "groupId"     = "948d002e-7f62-4ff1-a332-b8515e4d27a0"
        }
    }
    @{
        "target" = @{
            "@odata.type" = "#microsoft.graph.groupAssignmentTarget"
            "groupId"     = "c85815c6-9f2b-4f61-adc6-732535f0a87d"
        }
    }
)

$token = az account get-access-token --resource https://graph.microsoft.com/ --query accessToken -o tsv
$headers = @{Authorization = "Bearer $token"; "Content-type" = "application/json" }
$policy = (Invoke-RestMethod -Method GET -Uri "https://graph.microsoft.com/beta/deviceManagement/deviceConfigurations?`$filter=displayName eq '$policyName'" -Headers $headers).value

$body = ConvertTo-Json -Depth 100 @{
    "displayName"                                = "$policyName"
    "description"                                = "Updated by pipeline on $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    "roleScopeTagIds"                            = @(
        "0"
    )
    "@odata.type"                                = "#microsoft.graph.windows10CustomConfiguration"
    "deviceManagementApplicabilityRuleOsVersion" = $null
    "omaSettings"                                = @(
        @{
            "displayName" = "Applocker - Appx"
            "omaUri"      = "./Vendor/MSFT/AppLocker/ApplicationLaunchRestrictions/apps/StoreApps/Policy"
            "@odata.type" = "#microsoft.graph.omaSettingString"
            "value"       = "$(Get-Content -Path ".\app_locker\policies\AppLockerRules-Appx.xml")"
        },
        @{
            "displayName" = "Applocker - DLL"
            "omaUri"      = "./Vendor/MSFT/AppLocker/ApplicationLaunchRestrictions/apps/DLL/Policy"
            "@odata.type" = "#microsoft.graph.omaSettingString"
            "value"       = "$(Get-Content -Path ".\app_locker\policies\AppLockerRules-DLL.xml")"
        }
        @{
            "displayName" = "Applocker - EXE"
            "omaUri"      = "./Vendor/MSFT/AppLocker/ApplicationLaunchRestrictions/apps/EXE/Policy"
            "@odata.type" = "#microsoft.graph.omaSettingString"
            "value"       = "$(Get-Content -Path ".\app_locker\policies\AppLockerRules-EXE.xml")"
        }
        @{
            "displayName" = "Applocker - MSI"
            "omaUri"      = "./Vendor/MSFT/AppLocker/ApplicationLaunchRestrictions/apps/MSI/Policy"
            "@odata.type" = "#microsoft.graph.omaSettingString"
            "value"       = "$(Get-Content -Path ".\app_locker\policies\AppLockerRules-MSI.xml")"
        }
        @{
            "displayName" = "Applocker - Script"
            "omaUri"      = "./Vendor/MSFT/AppLocker/ApplicationLaunchRestrictions/apps/Script/Policy"
            "@odata.type" = "#microsoft.graph.omaSettingString"
            "value"       = "$(Get-Content -Path ".\app_locker\policies\AppLockerRules-Script.xml")"
        }
    )
}

if ($policy) {
    Write-Warning "Policy already exists: $($policy.displayName). Updating..."
    try {
        Invoke-RestMethod -Method PATCH -Uri "https://graph.microsoft.com/beta/deviceManagement/deviceConfigurations/$($policy.id)" -Body $body -Headers $headers
    }
    catch {
        Write-Error "Update failed: $($policyName). Error: $($_.Exception.Message)"
    }
}
else {
    Write-Warning "Policy does not exist. Creating: $($policyName)"
    try {
        $policy = Invoke-RestMethod -Method POST -Uri "https://graph.microsoft.com/beta/deviceManagement/deviceConfigurations" -Body $body -Headers $headers
    }
    catch {
        Write-Error "Creation failed: $($policyName). Error: $($_.Exception.Message)"
    }
}


$uriAssign = "https://graph.microsoft.com/beta/deviceManagement/deviceConfigurations/$($policy.id)/assign"
$bodyAssigment = ConvertTo-Json -Depth 100 @{
    "assignments" = ($Environment -eq "prod") ? $groupIdsProd : $groupIdsTest
}

try {
    (Invoke-RestMethod -Method POST -Uri $uriAssign -Headers $headers -Body $bodyAssigment)
    Write-Warning "Group assignment successful: $($policyName)"
}
catch {
    Write-Error "Assignment failed: $($policyName). Error: $($_.Exception.Message)"
}