$app = "AdobePhotoshop"
$appFP = ".\Supplemental\$app\$app.xml"
$appSP = "C:\Program Files\Adobe\Adobe Photoshop 2026"
$appPN = "Supplemental_"+$app
$BasePolicyPath = ".\DefaultWindows_Enforced.xml"
New-CIPolicy -FilePath $appFP -ScanPath $appSP -UserPEs -Level Publisher -NoShadowCopy -Verbose #-Fallback Hash #Skip Hash for large signed applications
Set-CIPolicyIdInfo -FilePath $appFP -PolicyName $appPN -SupplementsBasePolicyID "0510F47B-39BB-43BB-85AA-348FB15CE9C6" -BasePolicyToSupplementPath $BasePolicyPath
Set-RuleOption -FilePath ".\Supplemental\$app\$app.xml" -Option 3 -Delete
