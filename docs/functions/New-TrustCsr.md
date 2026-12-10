# New-TrustCsr

## SYNOPSIS
Generate a private key and certificate signing request (CSR) locally

## SYNTAX

### RSA (Default)
```
New-TrustCsr -CommonName <String> [-Organization <String>] [-OrganizationalUnit <String[]>] [-City <String>]
 [-State <String>] [-Country <String>] [-SanDns <String[]>] [-SanIP <String[]>] [-SanUri <String[]>]
 [-SanEmail <String[]>] [-KeySize <Int32>] [-PrivateKeyPassword <PSObject>] [-OutPath <String>] [-PassThru]
 [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### EC
```
New-TrustCsr -CommonName <String> [-Organization <String>] [-OrganizationalUnit <String[]>] [-City <String>]
 [-State <String>] [-Country <String>] [-SanDns <String[]>] [-SanIP <String[]>] [-SanUri <String[]>]
 [-SanEmail <String[]>] -KeyCurve <String> [-PrivateKeyPassword <PSObject>] [-OutPath <String>] [-PassThru]
 [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### PQC
```
New-TrustCsr -CommonName <String> [-Organization <String>] [-OrganizationalUnit <String[]>] [-City <String>]
 [-State <String>] [-Country <String>] [-SanDns <String[]>] [-SanIP <String[]>] [-SanUri <String[]>]
 [-SanEmail <String[]>] -Algorithm <String> [-PrivateKeyPassword <PSObject>] [-OutPath <String>] [-PassThru]
 [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION
Generate a key pair and PKCS#10 CSR on this machine so the private key never leaves it.
RSA, EC, ED25519, and the post-quantum ML-DSA and SLH-DSA keys are supported.
The CSR can be provided to New-TrustCertificate with -Csr.
For Certificate Manager, Self-Hosted, use the New-CmCsr alias and provide the CSR to New-CmCertificate with -Csr.
A connection to a platform is not required.
Works on PowerShell v5.1 and later.

## EXAMPLES

### EXAMPLE 1
```
New-TrustCsr -CommonName 'app.mycert.com'
```

Create a 2048 bit RSA key and CSR

### EXAMPLE 2
```
$csr = New-TrustCsr -CommonName 'app.mycert.com' -KeyCurve P256 -PrivateKeyPassword 'myPassw0rd!'
New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -Csr $csr.Csr
```

Create an EC key encrypted with a password and request a certificate with the CSR

### EXAMPLE 3
```
New-TrustCsr -CommonName 'app.mycert.com' -SanDns 'app.mycert.com', 'www.mycert.com' -SanIP '1.2.3.4' -Organization 'My Company' -Country US
```

Create a CSR with a subject and multiple SANs

### EXAMPLE 4
```
New-TrustCsr -CommonName 'app.mycert.com' -KeySize 4096 -OutPath '~/temp'
```

Create a 4096 bit RSA key and CSR and save them to ~/temp/app.mycert.com.key and ~/temp/app.mycert.com.csr

### EXAMPLE 5
```
New-TrustCsr -CommonName 'app.mycert.com' -Algorithm ML-DSA65
```

Create a post-quantum ML-DSA key and CSR

### EXAMPLE 6
```
New-TrustCsr -CommonName 'app.mycert.com' -Algorithm SLH-DSA-SHA2-128s -PrivateKeyPassword 'myPassw0rd!' -OutPath '~/temp'
```

Create a post-quantum SLH-DSA key, encrypted with a password, and CSR and save them to ~/temp

### EXAMPLE 7
```
$csr = New-CmCsr -CommonName 'app.mycert.com' -Algorithm ML-DSA65
New-CmCertificate -Path '\ved\policy\folder' -Name 'app.mycert.com' -Csr $csr.Csr
```

Create a post-quantum key and CSR locally and request a certificate from Certificate Manager, Self-Hosted with it, using the New-CmCsr alias

## PARAMETERS

### -CommonName
Common name (CN) for the subject

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: True
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Organization
The Organization field for the certificate Subject DN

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

### -OrganizationalUnit
One or more departments or divisions within the organization that is responsible for maintaining the certificate

```yaml
Type: String[]
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -City
The City/Locality field for the certificate Subject DN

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

### -State
The State field for the certificate Subject DN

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

### -Country
The Country field for the certificate Subject DN, a 2 letter country code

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

### -SanDns
One or more subject alternative name dns entries.
Defaults to the common name if not provided.
The default can be overridden by providing $null or an empty array to use no dns SANs, or by providing specific values.

```yaml
Type: String[]
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -SanIP
One or more subject alternative name ip address entries

```yaml
Type: String[]
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -SanUri
One or more subject alternative name uri entries

```yaml
Type: String[]
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -SanEmail
One or more subject alternative name email entries

```yaml
Type: String[]
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -KeySize
Specify a key size for RSA keys.
Valid values are: 2048, 3072, 4096
The default is 2048.
Cannot be used with -KeyCurve or -Algorithm.

```yaml
Type: Int32
Parameter Sets: RSA
Aliases:

Required: False
Position: Named
Default value: 2048
Accept pipeline input: False
Accept wildcard characters: False
```

### -KeyCurve
Specify the elliptic curve for key generation.
Valid values are: P256, P384, P521, ED25519
Cannot be used with -KeySize or -Algorithm.

```yaml
Type: String
Parameter Sets: EC
Aliases:

Required: True
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Algorithm
Specify a post-quantum key algorithm.
Valid values are:
    ML-DSA44, ML-DSA65, ML-DSA87 (FIPS 204)
    SLH-DSA-SHA2-128s, SLH-DSA-SHA2-128f, SLH-DSA-SHA2-192s, SLH-DSA-SHA2-192f, SLH-DSA-SHA2-256s, SLH-DSA-SHA2-256f,
    SLH-DSA-SHAKE-128s, SLH-DSA-SHAKE-128f, SLH-DSA-SHAKE-192s, SLH-DSA-SHAKE-192f, SLH-DSA-SHAKE-256s, SLH-DSA-SHAKE-256f (FIPS 205)
The CSR is signed with the pure, not pre-hash, form of the algorithm.
Composite keys, eg.
ML-DSA65 with ECDSA P-256, are not supported.
The request policy, or the Certificate Manager, Self-Hosted policy folder, and the CA must allow the algorithm.
Cannot be used with -KeySize or -KeyCurve.

```yaml
Type: String
Parameter Sets: PQC
Aliases:

Required: True
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -PrivateKeyPassword
Password to encrypt the private key with.
You can either provide a String, SecureString, or PSCredential.
The key is encrypted as PKCS#8 using PBES2 with PBKDF2-HMAC-SHA256 and AES-256.
If not provided, the private key is returned unencrypted.

```yaml
Type: PSObject
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -OutPath
Folder path to save the CSR and private key to. 
The files are named after the common name, with .csr and .key extensions.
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

### -PassThru
Return the CSR and private key when saving to -OutPath. 
By default nothing is returned in that case.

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

### None
## OUTPUTS

### pscustomobject with the following properties:
###     CommonName - Common name of the CSR
###     Csr - CSR in PEM format
###     PrivateKey - Private key in PKCS#8 PEM format, encrypted if -PrivateKeyPassword was provided
###     OutPath - Folder the files were saved to, if -OutPath was provided
## NOTES

## RELATED LINKS

[https://venafi.github.io/VenafiPS/functions/New-TrustCsr/](https://venafi.github.io/VenafiPS/functions/New-TrustCsr/)

[https://github.com/Venafi/VenafiPS/blob/main/VenafiPS/Public/New-TrustCsr.ps1](https://github.com/Venafi/VenafiPS/blob/main/VenafiPS/Public/New-TrustCsr.ps1)

