# AppLocker

AppLocker is Microsoft’s application control feature for Windows Enterprise/Education. It decides which files users are allowed to run based on rules you define.

At a high level, AppLocker works like this:

- Windows checks a file before execution.
- The file is matched against AppLocker rules.
- If an allow rule matches and no deny rule blocks it, the file runs.
- If no allow rule matches in an enforced collection, the file is blocked.

AppLocker organizes rules into “rule collections”:

- `Exe` → `.exe` and `.com`
- `Script` → `.ps1`, `.bat`, `.cmd`, `.vbs`, `.js`
- `Msi` → installers
- `Dll` → DLL loading control
- `Packaged app` → Microsoft Store apps

The most important concept:
AppLocker is usually “default deny”.

That means:
- only explicitly allowed apps run
- everything else is blocked

This is why allow rules are the core of AppLocker management.

Common SIDs

| SID | Meaning |
|---|---|
| S-1-1-0 | Everyone |
| S-1-5-32-544 | Local Administrators |

There are 3 main rule types.

1. Publisher rules (recommended for signed software)

These trust a digital signature.

Example:
- allow all Microsoft signed executables
- allow all Adobe signed apps
- allow one vendor and optionally a version range

Publisher rules are the safest and easiest to maintain because updates continue to work if the signature stays the same.

2. Path rules

These allow files from specific folders.

Example:
- `%WINDIR%\*`
- `%PROGRAMFILES%\*`

Example idea:
```xml
<FilePathCondition Path="%PROGRAMFILES%\Contoso\*" />
```

Good for:
- trusted install locations
- internal deployment folders

Risk:
Users who can write to the folder may bypass security.

Security warning

Avoid allow rules in user writable locations such as:
- %TEMP%
- %LOCALAPPDATA%
- %USERPROFILE%
- Downloads folders

These locations can weaken AppLocker protection.

1. Hash rules

These trust one exact file hash.

If the file changes, the rule breaks.

Good for:
- one-off tools
- unsigned apps
- temporary exceptions

Bad for:
- frequently updated software

Modes:
- `Enabled` → actively block
- `AuditOnly` → log only
- `NotConfigured`

Typical enterprise baseline

Most organizations start with:

Allow:
- `%WINDIR%\*`
- `%PROGRAMFILES%\*`
- Microsoft signed software
- approved vendors

Block:
- user writable locations
- temp folders
- downloads
- scripts from user profiles

How to create allow rules

Graphical method (easiest)

Open:
- `secpol.msc`
or
- Group Policy Editor

Go to:
- Application Control Policies
- AppLocker

Then:
- Right-click collection
- “Create New Rule”

Wizard choices:
1. User/group
2. Allow or Deny
3. Condition:
   - Publisher
   - Path
   - Hash

Useful logs:
Event Viewer →
- Applications and Services Logs
- Microsoft
- Windows
- AppLocker

## Publisher rules

Run `Get-AppLockerFileInformation` to get publisher information.

`Get-AppLockerFileInformation "C:\Tools\terraform.exe" | Select-Object -Property Publisher`

This file is EXE so policy for EXE is used `Type="Exe"`

Id must be an unique guid for each rule.

```xml
<RuleCollection Type="Exe" EnforcementMode="Enabled">
    <FilePublisherRule
        Id="c8151d15-49a9-4c0d-85a0-3af3c3dd1234"
        Name="HASHICORP"
        Description="" UserOrGroupSid="S-1-1-0" Action="Allow">
        <Conditions>
            <FilePublisherCondition
                PublisherName="O=HASHICORP, INC., L=SAN FRANCISCO, S=CALIFORNIA, C=US"
                ProductName="HASHICORP" BinaryName="*">
                <BinaryVersionRange LowSection="*" HighSection="*" />
            </FilePublisherCondition>
        </Conditions>
    </FilePublisherRule>
</RuleCollection>
```

```xml
<RuleCollection Type="Appx" EnforcementMode="Enabled">
    <FilePublisherRule Id="617edd5b-3360-4281-9724-21e453587fce"
        Name="Alla Microsoft-signerade applikationspaket"
        Description="Tillåter medlemmar i gruppen Alla att köra signerade applikationspaket."
        UserOrGroupSid="S-1-1-0" Action="Allow">
        <Conditions>
            <FilePublisherCondition
                PublisherName="CN=MICROSOFT CORPORATION, O=MICROSOFT CORPORATION, L=REDMOND, S=WASHINGTON, C=US"
                ProductName="*" BinaryName="*">
                <BinaryVersionRange LowSection="0.0.0.0" HighSection="*" />
            </FilePublisherCondition>
        </Conditions>
    </FilePublisherRule>
</RuleCollection>
```

## Path rules

Allow every EXE under `%PROGRAMFILES%`

```xml
<RuleCollection Type="Exe" EnforcementMode="Enabled">
    <FilePathRule Id="123cc481-6e17-4653-8f75-050b80acca20"
        Name="Allow program files"
        Description="Tillåter alla i gruppen Alla att köra program i mappen Program."
        UserOrGroupSid="S-1-1-0" Action="Allow">
        <Conditions>
            <FilePathCondition Path="%PROGRAMFILES%\*" />
        </Conditions>
    </FilePathRule>
</RuleCollection>
```
Allow every DLL under `%WINDIR%`

```xml
<RuleCollection Type="Dll" EnforcementMode="Enabled">
    <FilePathRule Id="bac4b0bf-6f1b-40e8-8627-8545fa89c8b6"
        Name="Microsoft Windows-DLL"
        Description="Tillåter medlemmar i gruppen Alla att läsa in DLL-filer som finns i Windows-mappen."
        UserOrGroupSid="S-1-1-0" Action="Allow">
        <Conditions>
            <FilePathCondition Path="%WINDIR%\*" />
        </Conditions>
    </FilePathRule>
</RuleCollection>
```

## Hash rules

`Get-FileHash -Path "C:\temp\remove01.ps1" -Algorithm SHA256`

```xml
<RuleCollection Type="Script" EnforcementMode="Enabled">
    <FileHashRule Id="adc07f58-347b-4401-982c-f765a1de1234"
        Name="Allow remove01.ps1"
        Description="Allow remove01.ps1"
        UserOrGroupSid="S-1-1-0" Action="Allow">
        <Conditions>
            <FileHashCondition>
                <FileHash Type="SHA256"
                    Data="0xA9179C0F6D3D2A67C2BC0C0CA917442699BAC1266E11DCA4F40F0E0234A3A83B"
                    SourceFileName="remove01.ps1" SourceFileLength="*" />
            </FileHashCondition>
        </Conditions>
    </FileHashRule>
</RuleCollection>
```