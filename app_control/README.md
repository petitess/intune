# App Control for Business (formerly Windows Defender Application Control / WDAC)
### Endpoint security -> App Control for Business
### Requires: Windows 10/11 or Server 2016+, ConfigCI module (built-in)

#### First you create Microsoft's “Default Windows” baseline policy. This allows Windows components, WHQL-signed drivers, and Windows Store apps. App Control for Business uses an allowlist model. Approved applications are allowed to run and everything else is blocked when policies are enforced. Creating supplemental policies alone does not block applications. Applications are only restricted after an enforced base policy is deployed. Always test policies in a VM or pilot group before enterprise deployment.

“Default Windows” baseline policy is located under:

`C:\Windows\schemas\CodeIntegrity\ExamplePolicies\DefaultWindows_Enforced.xml`

Copy it to your working folder. 

`Copy-Item "C:\Windows\schemas\CodeIntegrity\ExamplePolicies\DefaultWindows_Enforced.xml" .\DefaultWindows.xml`

Adjust the policy to enable Managed Installer. 

`Set-RuleOption -FilePath ".\Baseline\DefaultWindows.xml" -Option 13`

#### Second you create a supplemental policy(XML-file) for each application.

Command `New-CIPolicy` scans a folder. `-Level Publisher` retrieves a certificate from each file. `-Fallback Hash` is used if no certificate is found.

A certificate should work with other versions of an application. Hash must be updated for each version.

`Set-CIPolicyIdInfo -SupplementsBasePolicyID "0510F47B-39BB-43BB-85AA-348FB15CE9C6"` references the “Default Windows” baseline policy from a supplemental policy.

#### The new XML is now ready to deploy.

Deployed policy are located under:

`C:\Windows\System32\CodeIntegrity\CIPolicies\Active`

If you scanned multiple folders you can merge XML-files with `Merge-CIPolicy`

`Merge-CIPolicy -PolicyPaths '.\AdobeCreativeCloudExperience.xml','.\AdobePhotoshop.xml' -OutputFilePath '.\AdobeCommon.xml'`

An example
```powershell
$app = "AdobePhotoshop"
$appFP = ".\Supplemental\$app\$app.xml"
$appSP = "C:\Program Files\Adobe\Adobe Photoshop 2026"
$appPN = "Supplemental_"+$app
$BasePolicyPath = ".\DefaultWindows_Enforced.xml"
New-CIPolicy -FilePath $appFP -ScanPath $appSP -UserPEs -Level Publisher -NoShadowCopy -Verbose #-Fallback Hash #Skip Hash for large signed applications
Set-CIPolicyIdInfo -FilePath $appFP -PolicyName $appPN -SupplementsBasePolicyID "0510F47B-39BB-43BB-85AA-348FB15CE9C6" -BasePolicyToSupplementPath $BasePolicyPath
```

For a certificate(Publisher) the XML should contain `<Signers>` and `<AllowedSigners>`
```xml
<Signers>
   <Signer ID="ID_SIGNER_S_1" Name="DigiCert Trusted G4 Code Signing RSA4096 SHA384 2021 CA1">
      <CertRoot Type="TBS" Value="65B1D4076A89AE273F57E6EEEDECB3EAE129B4168F76FA7671914CDF461D542255C59D9B85B916AE0CA6FC0FCF7A8E64" />
      <CertPublisher Value="Adobe Inc." />
   </Signer>
</Signers>
<AllowedSigners>
   <AllowedSigner SignerId="ID_SIGNER_S_1" />
</AllowedSigners>
```
For a hash the XML should contain `<FileRules>` and `<FileRulesRef>`
```xml
<FileRules>
   <Allow ID="ID_ALLOW_A_1" FriendlyName="C:\tools\file.exe Hash Sha1" Hash="2F73C6B0D70FC652108F35F8014E227DCEC151C6" />
 </FileRules>
```
```xml
<FileRulesRef>
   <FileRuleRef RuleID="ID_ALLOW_A_1" />
</FileRulesRef>
```
### Deploy to intune using microsoft graph
```powershell
$xmlContent = Get-Content -Path ".\Supplemental\AdobePhotoshop\AdobePhotoshop.xml" -Raw
$policyName = "Windows 11 Abc Supplemental AdobePhotoshop"
$body = ConvertTo-Json -Depth 100 @{
    "name"              = $policyName
    "description"       = "Updated by pipeline on $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    "settings"          = @(
        @{
            "settingInstance" = @{
                "@odata.type"                      = "#microsoft.graph.deviceManagementConfigurationChoiceSettingInstance"
                "choiceSettingValue"               = @{
                    "@odata.type"                   = "#microsoft.graph.deviceManagementConfigurationChoiceSettingValue"
                    "children"                      = @(
                        @{
                            "@odata.type"         = "#microsoft.graph.deviceManagementConfigurationSimpleSettingInstance"
                            "simpleSettingValue"  = @{
                                "@odata.type" = "#microsoft.graph.deviceManagementConfigurationStringSettingValue"
                                "value"       = "$xmlContent"
                            }
                            "settingDefinitionId" = "device_vendor_msft_policy_config_applicationcontrolv2_xmlupload"
                        }
                    )
                    "settingValueTemplateReference" = @{
                        "settingValueTemplateId" = "8e9847a2-8a1b-4168-a5fc-4a99cd8cd480"
                    }
                    "value"                         = "device_vendor_msft_policy_config_applicationcontrolv2_buildoptions_upload_xml_selected"
                }
                "settingDefinitionId"              = "device_vendor_msft_policy_config_applicationcontrolv2_buildoptions"
                "settingInstanceTemplateReference" = @{
                    "settingInstanceTemplateId" = "abc5b8cd-63a0-4a1c-a34d-da84d9a93f62"
                }
            }
        }
    )
    "roleScopeTagIds"   = @(
        "0"
    )
    "platforms"         = "windows10"
    "technologies"      = "mdm"
    "templateReference" = @{
        "templateId" = "d3849ba8-bf95-467c-9640-aa2334eae9e3_1"
    }
}

$uri = "/beta/deviceManagement/configurationPolicies"
$policy = (Invoke-MgGraphRequest -Method POST -Uri $uri -Body $body)
```
### Audit mode vs enforced mode

Start in Audit Mode. Audit Mode logs blocked applications but does not block execution.
```xml
<Rule>
    <Option>Enabled:Audit Mode</Option>
</Rule>
```
Switch to Enforced Mode only after validation. Remove the rule from XML or run command:

`Set-RuleOption -FilePath ".\Supplemental\AdobePhotoshop\AdobePhotoshop.xml" -Option 3 -Delete`

### Troubleshooting logs

Event Viewer:

```text
Applications and Services Logs
 -> Microsoft
 -> Windows
 -> CodeIntegrity
 -> Operational
```

### Common issue: Intune payload too large

If Microsoft Graph returns:

```text
String value with length ... does not meet bounds requirements
```

the XML policy is too large for Intune.

Solutions:

- remove `-Fallback Hash`
- use `Publisher` level for signed applications
- split policies into multiple supplemental policies
- scan only `.exe` files
- avoid scanning plugin/cache folders
- avoid scanning temporary folders

### Additional information

#### When creating a policy the size of the payload is limited to 800000 characters. If you scan large applications(many files) the XML-file can be too large. If the application is signed run the script without `-Fallback Hash`. In this case `<FileRules>` and `<FileRulesRef>` should be empty. Certificate information should be visible under `<Signers>` and `CiSigners`. If the application is small it should work fine to scan the whole folder using `-Fallback Hash`. If application is unsigned you must use Hash and include only `.exe` and critical `.dll`. Scanning a single executable may produce an almost empty XML file even if the file is signed. WDAC policy generation works more reliably when scanning a folder.

Check if the application is signed

`Get-AuthenticodeSignature "C:\temp\file.exe" | Format-List *`

Small applications

`New-CIPolicy -FilePath $appFP -ScanPath $appSP -UserPEs -Level Publisher -NoShadowCopy -Verbose -Fallback Hash`

Large signed applications

`New-CIPolicy -FilePath $appFP -ScanPath $appSP -UserPEs -Level Publisher -NoShadowCopy -Verbose`

Large unsigned applications

`New-CIPolicy -FilePath $appFP -ScanPath $appSP -UserPEs -Level Hash -NoShadowCopy -Verbose`

## Choosing the correct rule type

```mermaid
flowchart TD
    A[Application] --> B{Signed?}

    B -->|Yes| C{Large application?}

    C -->|Yes| D[Publisher rules only]
    C -->|No| E[Publisher + Fallback Hash]

    B -->|No| F{Large application?}

    F -->|Yes| G[Hash only on exe and critical dll]
    F -->|No| H[Hash whole folder]
```

Publisher rules are preferred because they normally continue to work after application upgrades.
Hash rules usually need to be updated after every application update.

`-Fallback Hash` creates hash rules only for files where publisher information cannot be used.
For large signed applications this parameter can dramatically increase XML size.

```mermaid
flowchart TD
    A[Microsoft Base Policy] --> B[Enterprise Base Policy]
    B --> C[Supplemental Policy - Adobe]
    B --> D[Supplemental Policy - Developer Tools]
    B --> E[Supplemental Policy - Browsers]
```

## Deploy locally

Supplemental policies do not enforce anything by themselves. A base policy must already be deployed and enforced before supplemental policies become active.
The first step is to convert XML to `.cip` and then copy it to `C:\Windows\System32\CodeIntegrity\CIPolicies\Active`

### Convert XML to binary policy

XML is not the deployed format locally. XML must be converted to `.cip`.

`ConvertFrom-CIPolicy` can be used to verify that the syntax is correct — this usually provides specific information about what is wrong.

```powershell
ConvertFrom-CIPolicy `
    -XmlFilePath ".\Supplemental\AdobePhotoshop\AdobePhotoshop.xml" `
    -BinaryFilePath ".\Supplemental\AdobePhotoshop\AdobePhotoshop.cip"
```
The name must be a guid.
```powershell
Copy-Item `
    ".\Supplemental\AdobePhotoshop\AdobePhotoshop.cip" `
    "C:\Windows\System32\CodeIntegrity\CIPolicies\Active\{$((New-Guid).Guid)}.cip"
```
WDAC policies are loaded during boot. A reboot is required after deploying `.cip` files locally. After reboot:

`Get-CimInstance -Namespace root\Microsoft\Windows\CI -ClassName PS_UpdateAndCompareCIPolicy`


Never start with enforced mode on your primary admin workstation. Because an enforced WDAC policy can lock you out of applications very quickly if rules are incomplete.

Use:
- VM
- test device
- audit mode first
