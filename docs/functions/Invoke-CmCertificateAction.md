# Invoke-CmCertificateAction

## SYNOPSIS
Perform an action against a certificate

## SYNTAX

### Disable
```
Invoke-CmCertificateAction -Path <String> [-Disable] [-AdditionalParameter <Hashtable>]
 [-ThrottleLimit <Int32>] [-TrustClient <TrustClient>] [-ProgressAction <ActionPreference>] [-WhatIf]
 [-Confirm] [<CommonParameters>]
```

### Reset
```
Invoke-CmCertificateAction -Path <String> [-Reset] [-AdditionalParameter <Hashtable>] [-ThrottleLimit <Int32>]
 [-TrustClient <TrustClient>] [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### Renew
```
Invoke-CmCertificateAction -Path <String> [-Renew] [-Algorithm <String>] [-CertificateAuthorityPath <String>]
 [-Wait] [-TimeoutSec <Int32>] [-AdditionalParameter <Hashtable>] [-ThrottleLimit <Int32>]
 [-TrustClient <TrustClient>] [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### Push
```
Invoke-CmCertificateAction -Path <String> [-Push] [-AdditionalParameter <Hashtable>] [-ThrottleLimit <Int32>]
 [-TrustClient <TrustClient>] [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### Validate
```
Invoke-CmCertificateAction -Path <String> [-Validate] [-AdditionalParameter <Hashtable>]
 [-ThrottleLimit <Int32>] [-TrustClient <TrustClient>] [-ProgressAction <ActionPreference>] [-WhatIf]
 [-Confirm] [<CommonParameters>]
```

### Revoke
```
Invoke-CmCertificateAction -Path <String> [-Revoke] [-AdditionalParameter <Hashtable>] [-ThrottleLimit <Int32>]
 [-TrustClient <TrustClient>] [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### Delete
```
Invoke-CmCertificateAction -Path <String> [-Delete] [-AdditionalParameter <Hashtable>] [-ThrottleLimit <Int32>]
 [-TrustClient <TrustClient>] [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION
One stop shop for basic certificate actions.
You can Retire, Reset, Renew, Push, Validate, Revoke, or Delete.
If using PowerShell v7+, this will be run in parallel.

## EXAMPLES

### EXAMPLE 1
```
Invoke-CmCertificateAction -Path '\VED\Policy\My folder\app.mycompany.com' -Revoke
```

Perform an action

### EXAMPLE 2
```
Invoke-CmCertificateAction -Path '\VED\Policy\My folder\app.mycompany.com' -Delete -Confirm:$false
```

Perform an action bypassing the confirmation prompt. 
Only applicable to revoke, disable, and delete.

### EXAMPLE 3
```
Invoke-CmCertificateAction -Path '\VED\Policy\My folder\app.mycompany.com' -Revoke -Confirm:$false | Invoke-CmCertificateAction -Delete -Confirm:$false
```

Chain multiple actions together

### EXAMPLE 4
```
Invoke-CmCertificateAction -Path '\VED\Policy\My folder\app.mycompany.com' -Push -AdditionalParameter @{'PushToAll'=$false; 'ApplicationDN'=@('\VED\Policy\My folder\app.mycompany.com\app1','\VED\Policy\My folder\app.mycompany.com\app2')}
```

Perform a push to a subset of associated applications overwriting the default of pushing to all.

### EXAMPLE 5
```
Invoke-CmCertificateAction -Path '\VED\Policy\My folder\app.mycompany.com' -Revoke -AdditionalParameter @{'Comments'='Key compromised'; 'Reason'='3'}
```

Perform a revoke sending additional parameters.

### EXAMPLE 6
```
Find-CmCertificate -Algorithm 'ECDSA P-256', 'Ed25519' | Invoke-CmCertificateAction -Renew -Algorithm 'ECDSA P-384' -WhatIf
```

Show which P-256 and Ed25519 certificates would move to P-384, eg.
where ML-DSA isn't supported yet. 
Run again without -WhatIf to renew them.

### EXAMPLE 7
```
Find-CmCertificate -Path '\VED\Policy\Pilot' -Algorithm 'RSA 2048' | Invoke-CmCertificateAction -Renew -Algorithm ML-DSA87 -CertificateAuthorityPath '\VED\Policy\Administration\CAs\PQC CA' -WhatIf
```

Show which certificates would move from RSA 2048 to ML-DSA87 from a post-quantum CA. 
Run again without -WhatIf to renew them.

### EXAMPLE 8
```
$results = Find-CmCertificate -Path '\VED\Policy\Pilot' -Algorithm 'RSA 2048' | Invoke-CmCertificateAction -Renew -Algorithm ML-DSA87 -CertificateAuthorityPath '\VED\Policy\Administration\CAs\PQC CA' -Wait -Confirm:$false
$results | Where-Object Success -eq $false
```

Move certificates to ML-DSA87 from a post-quantum CA, wait for each renewal, and list the ones that failed with the reason, eg.
the CA rejecting the algorithm.

### EXAMPLE 9
```
$results | Where-Object Success | ForEach-Object { Invoke-CmCertificateAction -Path $_.Path -Renew -Algorithm $_.PreviousAlgorithm -CertificateAuthorityPath $_.PreviousCertificateAuthorityPath -Confirm:$false }
```

Move the certificates from the previous example back to their previous algorithm and CA.

Comments: The details about why the certificate is being revoked.
Be sure the comment length does not exceed the limitation from the CA.
When accepting a revocation request, they may handle data outside their limits differently.
For Entrust CA or EntrustPKI CA, the maximum character limit is 250.

Values for Reason can be:
    0: None
    1: User key compromised
    2: CA key compromised
    3: User changed affiliation
    4: Certificate superseded
    5: Original use no longer valid

## PARAMETERS

### -Path
Full path to the certificate

```yaml
Type: String
Parameter Sets: (All)
Aliases: CertificateID, id

Required: True
Position: Named
Default value: None
Accept pipeline input: True (ByPropertyName, ByValue)
Accept wildcard characters: False
```

### -Disable
Disable a certificate

```yaml
Type: SwitchParameter
Parameter Sets: Disable
Aliases: Retire

Required: True
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -Reset
Reset the state of a certificate and its associated applications

```yaml
Type: SwitchParameter
Parameter Sets: Reset
Aliases:

Required: True
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -Renew
Requests immediate renewal for an existing certificate

```yaml
Type: SwitchParameter
Parameter Sets: Renew
Aliases:

Required: True
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -Algorithm
Renew with a new key algorithm, eg.
to move to a post-quantum algorithm.
Provide the name, eg.
ML-DSA65 or 'ECDSA P-256'; tab completion lists the algorithms the server supports.
The algorithm is set on the certificate before renewal. 
If policy doesn't allow it, the server's reason is returned in Error and nothing is changed.
The CA must also support the algorithm; use -CertificateAuthorityPath to move to one that does.
Renew only, requires v25.1 or later.

```yaml
Type: String
Parameter Sets: Renew
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -CertificateAuthorityPath
Renew with a different CA template, eg.
one that issues post-quantum certificates.
The CA template is set on the certificate before renewal.
If policy locks the certificate's CA to a different template, nothing is changed and Error says which folder sets it.
Renew only.

```yaml
Type: String
Parameter Sets: Renew
Aliases: CertificateAuthorityDN, CADN

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Wait
Wait for each renewal to finish and report the result, including errors from the CA.
Without -Wait, Success means the renewal was requested, not that a certificate was issued.
Renew only.

```yaml
Type: SwitchParameter
Parameter Sets: Renew
Aliases:

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -TimeoutSec
The number of seconds to wait for each renewal with -Wait. 
The default is 300.
Renew only.

```yaml
Type: Int32
Parameter Sets: Renew
Aliases:

Required: False
Position: Named
Default value: 300
Accept pipeline input: False
Accept wildcard characters: False
```

### -Push
Provisions the same certificate and private key to one or more devices or servers.
The certificate must be associated with one or more Application objects.
By default, this will provision the certificate to all associated applications.
To specify a subset of applications, use the AdditionalParameter parameter as shown in the examples.

```yaml
Type: SwitchParameter
Parameter Sets: Push
Aliases:

Required: True
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -Validate
Initiates SSL/TLS network validation

```yaml
Type: SwitchParameter
Parameter Sets: Validate
Aliases:

Required: True
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -Revoke
Sends a revocation request to the certificate CA

```yaml
Type: SwitchParameter
Parameter Sets: Revoke
Aliases:

Required: True
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -Delete
Delete a certificate.

```yaml
Type: SwitchParameter
Parameter Sets: Delete
Aliases:

Required: True
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -AdditionalParameter
Additional items specific to the action being taken, if needed.
See the examples for suggestions.

```yaml
Type: Hashtable
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -ThrottleLimit
Limit the number of threads when running in parallel; the default is 100.
Setting the value to 1 will disable multithreading.
On PS v5 the ThreadJob module is required. 
If not found, multithreading will be disabled.

```yaml
Type: Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: 100
Accept pipeline input: False
Accept wildcard characters: False
```

### -TrustClient
Authentication for the function.
The value defaults to the script session object $TrustClient created by New-TrustClient.

```yaml
Type: TrustClient
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: (Get-TrustClient)
Accept pipeline input: False
Accept wildcard characters: False
```

### -WhatIf
Shows what would happen if the cmdlet runs.
The cmdlet is not run.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases: wi

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Confirm
Prompts you for confirmation before running the cmdlet.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases: cf

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -ProgressAction
{{ Fill ProgressAction Description }}

```yaml
Type: ActionPreference
Parameter Sets: (All)
Aliases: proga

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

### Path
## OUTPUTS

### PSCustomObject with the following properties:
###     CertificateID - Certificate path
###     Success - A value of true indicates that the action was successful
###     Error - Indicates any errors that occurred. Not returned when Success is true
### When renewing with -Algorithm or -CertificateAuthorityPath, also:
###     PreviousAlgorithm - The certificate's algorithm before the change
###     PreviousCertificateAuthorityPath - The certificate's CA template before the change
## NOTES

## RELATED LINKS

[https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-Reset.php](https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-Reset.php)

[https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-renew.php](https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-renew.php)

[https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-Push.php](https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-Push.php)

[https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-Validate.php](https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-Validate.php)

[https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-revoke.php](https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-revoke.php)

