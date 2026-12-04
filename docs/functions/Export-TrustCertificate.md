# Export-TrustCertificate

## SYNOPSIS
Export certificate data from Certificate Manager, SaaS

## SYNTAX

### PEM (Default)
```
Export-TrustCertificate -ID <String> [-PrivateKeyPassword <PSObject>] [-IncludeChain] [-OutPath <String>]
 [-ThrottleLimit <Int32>] [-Force] [-TrustClient <TrustClient>] [-ProgressAction <ActionPreference>] [-WhatIf]
 [-Confirm] [<CommonParameters>]
```

### JKS
```
Export-TrustCertificate -ID <String> -PrivateKeyPassword <PSObject> [-OutPath <String>] [-JKS]
 [-KeystorePassword <PSObject>] [-CertificateLabel <String>] [-ThrottleLimit <Int32>] [-Force]
 [-TrustClient <TrustClient>] [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### PKCS12
```
Export-TrustCertificate -ID <String> -PrivateKeyPassword <PSObject> [-OutPath <String>] [-PKCS12] [-UseLegacy]
 [-ThrottleLimit <Int32>] [-Force] [-TrustClient <TrustClient>] [-ProgressAction <ActionPreference>] [-WhatIf]
 [-Confirm] [<CommonParameters>]
```

## DESCRIPTION
Export certificate data in PEM format. 
You can retrieve the certificate, chain, and key.
You can also save the certificate and private key in PEM, PKCS12, or JKS format.

## EXAMPLES

### EXAMPLE 1
```
$certId | Export-TrustCertificate
```

Export certificate data

### EXAMPLE 2
```
$certId | Export-TrustCertificate -PrivateKeyPassword 'myPassw0rd!'
```

Export certificate and private key data

### EXAMPLE 3
```
$certId | Export-TrustCertificate -PrivateKeyPassword 'myPassw0rd!' -PKCS12 -OutPath '~/temp'
```

Export certificate and private key in PKCS12 format

### EXAMPLE 4
```
$certId | Export-TrustCertificate -PrivateKeyPassword 'myPassw0rd!' -JKS -OutPath '~/temp'
```

Export certificate and private key in JKS format, using the private key password for the keystore

### EXAMPLE 5
```
$certId | Export-TrustCertificate -PrivateKeyPassword 'myPassw0rd!' -JKS -KeystorePassword 'ksPassw0rd!' -CertificateLabel 'myapp'
```

Export certificate and private key in JKS format with a separate keystore password and entry alias

### EXAMPLE 6
```
$cert | Export-TrustCertificate -OutPath '~/temp'
```

Get certificate data and save to a file

### EXAMPLE 7
```
$cert | Export-TrustCertificate -IncludeChain
```

Get certificate data with the certificate chain included.

## PARAMETERS

### -ID
Certificate ID, also known as uuid. 
Use Find-TrustCertificate or Get-TrustCertificate to determine the ID.
You can pipe from those functions as well.

```yaml
Type: String
Parameter Sets: (All)
Aliases: certificateId

Required: True
Position: Named
Default value: None
Accept pipeline input: True (ByPropertyName, ByValue)
Accept wildcard characters: False
```

### -PrivateKeyPassword
Password required to include the private key.
You can either provide a String, SecureString, or PSCredential.
The password must meet the password requirements of Certificate Manager, SaaS; if it doesn't, the reason is returned in the error property of the result.

```yaml
Type: PSObject
Parameter Sets: PEM
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

```yaml
Type: PSObject
Parameter Sets: JKS, PKCS12
Aliases:

Required: True
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -IncludeChain
Include the certificate chain with the exported or saved PEM certificate data.

```yaml
Type: SwitchParameter
Parameter Sets: PEM
Aliases:

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -OutPath
Folder path to save the certificate to. 
The name of the file will be determined automatically.
For each certificate a directory will be created in this folder with the format Name-ID.
In the case of PKCS12, the file will be saved to the root of the folder.
With -WhatIf, the files are not written.

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -PKCS12
Export the certificate and private key in PKCS12 format. 
The default is PEM.
This is the preferred approach if directly importing into CM or another VC tenant.

```yaml
Type: SwitchParameter
Parameter Sets: PKCS12
Aliases:

Required: True
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -JKS
Export the certificate and private key in Java KeyStore (JKS) format. 
The default is PEM.

```yaml
Type: SwitchParameter
Parameter Sets: JKS
Aliases:

Required: True
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -KeystorePassword
Password for the JKS keystore.
You can either provide a String, SecureString, or PSCredential.
If not provided, the value of -PrivateKeyPassword is used.

```yaml
Type: PSObject
Parameter Sets: JKS
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -CertificateLabel
Alias for the certificate entry in the JKS keystore.
If not provided, the certificate name is used.

```yaml
Type: String
Parameter Sets: JKS
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -UseLegacy
Use legacy encryption algorithm when exporting in PKCS12 format.
Required for older systems that do not support modern algorithms.

```yaml
Type: SwitchParameter
Parameter Sets: PKCS12
Aliases:

Required: False
Position: Named
Default value: False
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

### -Force
This parameter is no longer used and will be removed in a future release.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: False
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

### ID
## OUTPUTS

### PSCustomObject
## NOTES

## RELATED LINKS
