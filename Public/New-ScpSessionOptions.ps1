function New-ScpSessionOptions
{
    <#
        .SYNOPSIS
            Build reusable WinSCP connection options without opening a connection.

        .DESCRIPTION
            Creates an options object in memory, applying the protocol, credentials and security
            settings to any supplied session URL. Explicit settings override parsed URL values.
            Use the resulting object with New-ScpSession or Get-HostFingerPrint.

        .PARAMETER RemoteHost
            Server hostname or address. Required to open a connection unless supplied by
            SessionUrl or the default S3 endpoint.

        .PARAMETER UserName
            Login name, or access key ID for S3. Use Credentials instead for new scripts. Do not
            combine with Credentials.

        .PARAMETER UserPassword
            Legacy plaintext password or S3 secret access key. Prefer Credentials and do not put
            secrets in command history or scripts.

        .PARAMETER Credentials
            A PSCredential object containing a username and secure password, or the S3 access key
            ID and secret. Do not combine with UserName or UserPassword.

        .PARAMETER Protocol
            Connection protocol: Scp (default for compatibility), Sftp, Ftp, Webdav or S3. Specify
            Sftp explicitly for SFTP.

        .PARAMETER ServerPort
            Remote TCP port. Zero (default) lets WinSCP choose the protocol port.

        .PARAMETER ConnectionTimeOut
            Connection response timeout as a TimeSpan, default 15 seconds.

        .PARAMETER NoSshKeyCheck
            Legacy switch that accepts any SSH host key when true, disabling identity
            verification. Avoid it; use a verified fingerprint. Explicit false disables the bypass
            and conflicts with a policy that accepts any key.

        .PARAMETER NoTlsCheck
            Accept any TLS certificate when true, disabling certificate verification. Avoid it;
            use normal certificate validation or a verified certificate fingerprint. Explicit
            false keeps validation enabled.

        .PARAMETER SshHostKeyFingerprint
            One or more independently verified SSH host key fingerprints. Multiple values are
            joined as alternatives.

        .PARAMETER SshHostKeyPolicy
            Check (default) requires a verified fingerprint for SSH. AcceptNew uses trust on first
            use; GiveUpSecurityAndAcceptAny disables host key verification and is not recommended.

        .PARAMETER SshKeyPath
            Literal local path to an SSH private key file. The file must exist.

        .PARAMETER SshKeyPassword
            Legacy plaintext private-key or client-certificate passphrase. Prefer
            SecurePrivateKeyPassphrase. Requires a key or client certificate and cannot be
            combined with the secure passphrase.

        .PARAMETER SecurePrivateKeyPassphrase
            SecureString passphrase for an SSH private key or TLS client certificate. Requires the
            corresponding key or certificate path.

        .PARAMETER NoSSHKeyPassword
            Compatibility switch for an unencrypted key. No passphrase is needed by default;
            conflicts with a supplied passphrase.

        .PARAMETER FtpMode
            FTP data connection mode: Passive (default) or Active. Requires Protocol Ftp.

        .PARAMETER FtpSecure
            FTP security mode: None (plain FTP, default), Explicit or Implicit TLS. Requires
            Protocol Ftp. Prefer encrypted FTP when supported.

        .PARAMETER WebDavSecure
            Enable TLS for WebDAV. Use only with Protocol Webdav; conflicts with Secure false when
            enabled.

        .PARAMETER WebDavRoot
            Remote root for WebDAV or S3, for example /dav or /bucket. Use forward slashes. Cannot
            be combined with S3Bucket.

        .PARAMETER Secure
            Enable or disable TLS for WebDAV or S3. S3 uses TLS by default; false explicitly
            selects unencrypted HTTP.

        .PARAMETER TlsHostCertificateFingerprint
            Independently verified TLS certificate fingerprint for a server requiring explicit
            trust. Do not use an unverified value.

        .PARAMETER TlsClientCertificatePath
            Literal local path to a TLS client certificate file for certificate-based
            authentication.

        .PARAMETER RawSettings
            Hashtable of additional WinSCP raw session settings. Named S3 settings take precedence
            over matching raw settings.

        .PARAMETER SessionUrl
            WinSCP session URL, such as ftpes://example.org:2121/. Explicit connection parameters
            override parsed values. Avoid passwords in URLs.

        .PARAMETER Scan
            Build options for scanning a host fingerprint without first supplying a trusted SSH
            fingerprint. This is not a request to disable verification when opening a connection.

        .PARAMETER S3Bucket
            S3 bucket name without slashes. Sets the connection root; cannot be combined with
            WebDavRoot.

        .PARAMETER S3Region
            S3 region name, for example eu-central-1.

        .PARAMETER S3SessionToken
            SecureString token for temporary S3 credentials. WinSCP receives it through its raw
            settings.

        .PARAMETER S3UrlStyle
            VirtualHost or Path addressing. Some S3-compatible endpoints require Path.

        .PARAMETER S3CredentialsFromEnvironment
            Use WinSCP credential discovery through supported AWS environment variables or
            credential files. Do not combine with explicit access keys.

        .PARAMETER S3Profile
            Named AWS credential profile supported by WinSCP. Enables environment/profile
            credential lookup; cannot be combined with explicit access keys or
            S3CredentialsFromEnvironment false.

        .EXAMPLE
            $connection = @{
                RemoteHost            = 'sftp.example.org'
                Protocol              = 'Sftp'
                Credentials           = (Get-Credential)
                SshHostKeyFingerprint = $verifiedFingerprint
            }

            $options = New-ScpSessionOptions @connection
            Constructs SFTP connection options using an independently verified fingerprint. No
            connection is opened.

        .EXAMPLE
            $options = New-ScpSessionOptions -Protocol S3 -S3Region eu-central-1 -S3Profile backup
            Constructs encrypted S3 session options using the named AWS profile supported by
            WinSCP.

        .OUTPUTS
            WinSCP.SessionOptions

        .LINK
            New-ScpSession

        .LINK
            Get-HostFingerPrint

        .LINK
            https://winscp.net/eng/docs/library_sessionoptions
    #>

    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingUsernameAndPasswordParams', '', Justification = 'Legacy username/password parameters are retained for compatibility; PSCredential is the recommended alternative.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingPlainTextForPassword', '', Justification = 'Legacy string passwords are retained for compatibility; use Credentials and SecurePrivateKeyPassphrase instead.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Constructs an in-memory options or unopened session object; public mutations implement ShouldProcess.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', '', Justification = 'Established public API mirrors the WinSCP SessionOptions and TransferOptions type names.')]
    [CmdletBinding()]
    [OutputType([WinSCP.SessionOptions])]
    param
    (
        [Alias('Host', 'HostName')]
        [string]
        $RemoteHost,

        [string]
        $UserName,

        [AllowEmptyString()]
        [string]
        $UserPassword,

        [Alias('Credential')]
        [pscredential]
        $Credentials,

        [WinSCP.Protocol]
        $Protocol = 'Scp',

        [Alias('Port', 'PortNumber')]
        [ValidateRange(0, 65535)]
        [int]
        $ServerPort = 0,

        [Alias('Timeout')]
        [timespan]
        $ConnectionTimeOut = [timespan]::FromSeconds(15),

        [switch]
        $NoSshKeyCheck,

        [switch]
        $NoTlsCheck,

        [string[]]
        $SshHostKeyFingerprint,

        [WinSCP.SshHostKeyPolicy]
        $SshHostKeyPolicy = 'Check',

        [Alias('SshPrivateKeyPath')]
        [string]
        $SshKeyPath,

        [string]
        $SshKeyPassword,

        [securestring]
        $SecurePrivateKeyPassphrase,

        [switch]
        $NoSSHKeyPassword,

        [WinSCP.FtpMode]
        $FtpMode = 'Passive',

        [WinSCP.FtpSecure]
        $FtpSecure = 'None',

        [switch]
        $WebDavSecure,

        [Alias('RootPath')]
        [string]
        $WebDavRoot,

        [bool]
        $Secure,

        [string]
        $TlsHostCertificateFingerprint,

        [string]
        $TlsClientCertificatePath,

        [hashtable]
        $RawSettings,

        [string]
        $SessionUrl,

        [switch]
        $Scan,

        [ValidateNotNullOrEmpty()]
        [string]
        $S3Bucket,

        [ValidateNotNullOrEmpty()]
        [string]
        $S3Region,

        [securestring]
        $S3SessionToken,

        [ValidateSet('VirtualHost', 'Path')]
        [string]
        $S3UrlStyle,

        [switch]
        $S3CredentialsFromEnvironment,

        [string]
        $S3Profile
    )

    if ($Credentials -and ($PSBoundParameters.ContainsKey('UserName') -or $PSBoundParameters.ContainsKey('UserPassword')))
    {
        throw 'Use Credentials or UserName/UserPassword, not both.'
    }

    if ($SshKeyPassword -and $SecurePrivateKeyPassphrase)
    {
        throw 'Use one private-key passphrase parameter.'
    }

    if ($NoSSHKeyPassword -and ($SshKeyPassword -or $SecurePrivateKeyPassphrase))
    {
        throw 'NoSSHKeyPassword conflicts with a supplied passphrase.'
    }

    if ($ConnectionTimeOut -le [timespan]::Zero)
    {
        throw 'ConnectionTimeOut must be positive.'
    }

    $options = New-Object WinSCP.SessionOptions

    # Parse the URL first; explicitly bound parameters can then override its values.
    if ($SessionUrl)
    {
        $options.ParseUrl($SessionUrl)
    }

    if (!$SessionUrl -or $PSBoundParameters.ContainsKey('Protocol'))
    {
        $options.Protocol = $Protocol
    }

    # Set protocol before hostname: the assembly supplies the AWS endpoint for S3.
    if ($RemoteHost)
    {
        $options.HostName = $RemoteHost
    }

    if (!$SessionUrl -or $PSBoundParameters.ContainsKey('ServerPort'))
    {
        $options.PortNumber = $ServerPort
    }

    if (!$SessionUrl -or $PSBoundParameters.ContainsKey('ConnectionTimeOut'))
    {
        $options.Timeout = $ConnectionTimeOut
    }

    # Apply independent groups in precedence order. Only explicitly bound settings
    # override a parsed URL; the public parameter defaults remain authoritative.
    Initialize-ScpAuthentication -Options $options -Parameters $PSBoundParameters
    Initialize-ScpProtocolConfiguration -Options $options -Parameters $PSBoundParameters -FtpMode $FtpMode -FtpSecure $FtpSecure
    Initialize-ScpRawConfiguration -Options $options -Parameters $PSBoundParameters

    $options
}
