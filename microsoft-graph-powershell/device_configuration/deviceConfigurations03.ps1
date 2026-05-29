#https://learn.microsoft.com/en-us/graph/api/intune-deviceconfig-deviceconfiguration-list?view=graph-rest-1.0
#DeviceManagementConfiguration.ReadWrite.All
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
            "groupId"     = "12345678-fe00-4e32-8346-dda0513c4767"
        }
    }
    @{
        "target" = @{
            "@odata.type" = "#microsoft.graph.groupAssignmentTarget"
            "groupId"     = "12345678-5df1-47fc-88e1-926f5bb4f47e"
        }
    }
)
$groupIdsProd = @(
    @{
        "target" = @{
            "@odata.type" = "#microsoft.graph.exclusionGroupAssignmentTarget"
            "groupId"     = "12345678-7f62-4ff1-a332-b8515e4d27a0"
        }
    }
    @{
        "target" = @{
            "@odata.type" = "#microsoft.graph.groupAssignmentTarget"
            "groupId"     = "12345678-9f2b-4f61-adc6-732535f0a87d"
        }
    }
)

$policy = (Invoke-MgGraphRequest -Method GET -Uri "https://graph.microsoft.com/beta/deviceManagement/deviceConfigurations?`$filter=displayName eq '$policyName'").value

$body = @{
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
            "value"       = "$(Get-Content -Path ".\AppLocker\applocker\AppLockerRules-20250409-Appx.xml")"
        },
        @{
            "displayName" = "Applocker - DLL"
            "omaUri"      = "./Vendor/MSFT/AppLocker/ApplicationLaunchRestrictions/apps/DLL/Policy"
            "@odata.type" = "#microsoft.graph.omaSettingString"
            "value"       = "$(Get-Content -Path ".\AppLocker\applocker\AppLockerRules-20250409-DLL.xml")"
        }
        @{
            "displayName" = "Applocker - EXE"
            "omaUri"      = "./Vendor/MSFT/AppLocker/ApplicationLaunchRestrictions/apps/EXE/Policy"
            "@odata.type" = "#microsoft.graph.omaSettingString"
            "value"       = "$(Get-Content -Path ".\AppLocker\applocker\AppLockerRules-20250409-EXE.xml")"
        }
        @{
            "displayName" = "Applocker - MSI"
            "omaUri"      = "./Vendor/MSFT/AppLocker/ApplicationLaunchRestrictions/apps/MSI/Policy"
            "@odata.type" = "#microsoft.graph.omaSettingString"
            "value"       = "$(Get-Content -Path ".\AppLocker\applocker\AppLockerRules-20250409-MSI.xml")"
        }
        @{
            "displayName" = "Applocker - Script"
            "omaUri"      = "./Vendor/MSFT/AppLocker/ApplicationLaunchRestrictions/apps/Script/Policy"
            "@odata.type" = "#microsoft.graph.omaSettingString"
            "value"       = "$(Get-Content -Path ".\AppLocker\applocker\AppLockerRules-20250409-Script.xml")"
        }
    )
}

if ($policy) {
    Write-Warning "Policy already exists: $($policy.displayName). Updating..."
    Invoke-MgGraphRequest -Method PATCH -Uri "https://graph.microsoft.com/beta/deviceManagement/deviceConfigurations/$($policy.id)" -Body $body
}else {
    Write-Warning "Policy does not exist. Creating: $($policyName)"
    $policy = Invoke-MgGraphRequest -Method POST -Uri "https://graph.microsoft.com/beta/deviceManagement/deviceConfigurations" -Body $body

}


$uriAssign = "https://graph.microsoft.com/beta/deviceManagement/deviceConfigurations/$($policy.id)/assign"
$bodyAssigment = ConvertTo-Json -Depth 100 @{
    "assignments" = ($Environment -eq "prod") ? $groupIdsProd : $groupIdsTest
}

try {
    (Invoke-MgGraphRequest -Method POST -Uri $uriAssign -Body $bodyAssigment)
    Write-Warning "Group assignment successful: $($policyName)"
}
catch {
    Write-Error "Assignment failed: $($policyName). Error: $($_.Exception.Message)"
}
