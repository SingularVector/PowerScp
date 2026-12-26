function New-ScpSession
{
    <#
        .SYNOPSIS
            Open and register a WinSCP session.

        .DESCRIPTION
            Open a connection on Windows using connection parameters or a reusable SessionOptions
            object. The module tracks successfully opened sessions by name. Dispose them in a
            finally block; unloading the module also disposes tracked sessions. WhatIf builds the
            connection options without opening a connection.

        .PARAMETER SessionOptions
            Reusable WinSCP.SessionOptions object from New-ScpSessionOptions. Accepts input
            through the pipeline; cannot be combined with individual connection settings.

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

        .PARAMETER Name
            Optional unique name for Get-ScpSession. A GUID is generated when omitted.

        .PARAMETER SessionLogPath
            Local path for WinSCP session logging. Protect logs from unauthorized access.

        .PARAMETER DebugLogPath
            Local path for WinSCP assembly debug logging. Debug logs can contain sensitive
            operational information.

        .PARAMETER DebugLevel
            WinSCP debug log level from -1 to 2. Defaults to 0.

        .PARAMETER ReconnectTime
            TimeSpan allowed for reconnecting after a connection loss. Defaults to 120 seconds.

        .PARAMETER XmlLogPath
            Local path for the WinSCP XML operation log.

        .PARAMETER XmlLogPreserve
            Keep the XML operation log after the session is disposed.

        .PARAMETER RawConfiguration
            Hashtable of additional WinSCP application configuration settings.

        .EXAMPLE
            $connection = @{
                RemoteHost            = 'sftp.example.org'
                Protocol              = 'Sftp'
                Credentials           = (Get-Credential)
                SshHostKeyFingerprint = $verifiedFingerprint
            }

            $session = New-ScpSession @connection
            Opens an SFTP connection with a host key fingerprint you have independently verified.
            Release the session with Remove-ScpSession when finished.

        .EXAMPLE
            $options | New-ScpSession -Name archive -WhatIf
            Previews opening a named session from previously constructed options.

        .OUTPUTS
            WinSCP.Session

        .LINK
            New-ScpSessionOptions

        .LINK
            Remove-ScpSession

        .LINK
            https://winscp.net/eng/docs/library_sessionoptions
    #>

    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingUsernameAndPasswordParams', '', Justification = 'Legacy username/password parameters are retained for compatibility; PSCredential is the recommended alternative.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingPlainTextForPassword', '', Justification = 'Legacy string passwords are retained for compatibility; use Credentials and SecurePrivateKeyPassphrase instead.')]
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Connection')]
    [OutputType([WinSCP.Session])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline, ParameterSetName = 'Options')]
        [Alias('SessionOption')]
        [WinSCP.SessionOptions]
        $SessionOptions,

        [Parameter(ParameterSetName = 'Connection')]
        [Alias('Host', 'HostName')]
        [string]
        $RemoteHost,

        [Parameter(ParameterSetName = 'Connection')]
        [string]
        $UserName,

        [Parameter(ParameterSetName = 'Connection')]
        [AllowEmptyString()]
        [string]
        $UserPassword,

        [Parameter(ParameterSetName = 'Connection')]
        [Alias('Credential')]
        [pscredential]
        $Credentials,

        [Parameter(ParameterSetName = 'Connection')]
        [Alias('ConnectionProtocol')]
        [WinSCP.Protocol]
        $Protocol = 'Scp',

        [Parameter(ParameterSetName = 'Connection')]
        [Alias('Port', 'RemoteHostPort')]
        [ValidateRange(0, 65535)]
        [int]
        $ServerPort = 0,

        [Parameter(ParameterSetName = 'Connection')]
        [timespan]
        $ConnectionTimeOut = [timespan]::FromSeconds(15),

        [Parameter(ParameterSetName = 'Connection')]
        [Alias('GiveUpSecurityAndAcceptAnySshHostKey', 'AnySshKey', 'SshCheck', 'AcceptAnySshKey')]
        [switch]
        $NoSshKeyCheck,

        [Parameter(ParameterSetName = 'Connection')]
        [Alias('GiveUpSecurityAndAcceptAnyTlsHostCertificate', 'AnyTlsCertificte', 'AcceptAnyCertificate')]
        [switch]
        $NoTlsCheck,

        [Parameter(ParameterSetName = 'Connection')]
        [string[]]
        $SshHostKeyFingerprint,

        [Parameter(ParameterSetName = 'Connection')]
        [WinSCP.SshHostKeyPolicy]
        $SshHostKeyPolicy = 'Check',

        [Parameter(ParameterSetName = 'Connection')]
        [Alias('SshPrivateKey', 'SshPrivateKeyPath', 'SsheKeyPath')]
        [string]
        $SshKeyPath,

        [Parameter(ParameterSetName = 'Connection')]
        [string]
        $SshKeyPassword,

        [Parameter(ParameterSetName = 'Connection')]
        [securestring]
        $SecurePrivateKeyPassphrase,

        [Parameter(ParameterSetName = 'Connection')]
        [switch]
        $NoSSHKeyPassword,

        [Parameter(ParameterSetName = 'Connection')]
        [WinSCP.FtpMode]
        $FtpMode = 'Passive',

        [Parameter(ParameterSetName = 'Connection')]
        [Alias('FtpSecureMode', 'SecureFtpMode')]
        [WinSCP.FtpSecure]
        $FtpSecure = 'None',

        [Parameter(ParameterSetName = 'Connection')]
        [switch]
        $WebDavSecure,

        [Parameter(ParameterSetName = 'Connection')]
        [Alias('RootPath')]
        [string]
        $WebDavRoot,

        [Parameter(ParameterSetName = 'Connection')]
        [bool]
        $Secure,

        [Parameter(ParameterSetName = 'Connection')]
        [string]
        $TlsHostCertificateFingerprint,

        [Parameter(ParameterSetName = 'Connection')]
        [string]
        $TlsClientCertificatePath,

        [Parameter(ParameterSetName = 'Connection')]
        [hashtable]
        $RawSettings,

        [Parameter(ParameterSetName = 'Connection')]
        [string]
        $SessionUrl,

        [Parameter(ParameterSetName = 'Connection')]
        [string]
        $S3Bucket,

        [Parameter(ParameterSetName = 'Connection')]
        [string]
        $S3Region,

        [Parameter(ParameterSetName = 'Connection')]
        [securestring]
        $S3SessionToken,

        [Parameter(ParameterSetName = 'Connection')]
        [ValidateSet('VirtualHost', 'Path')]
        [string]
        $S3UrlStyle,

        [Parameter(ParameterSetName = 'Connection')]
        [switch]
        $S3CredentialsFromEnvironment,

        [Parameter(ParameterSetName = 'Connection')]
        [string]
        $S3Profile,

        [string]
        $Name,

        [string]
        $SessionLogPath,

        [string]
        $DebugLogPath,

        [Alias('DebugLogLevel')]
        [ValidateRange(-1, 2)]
        [int]
        $DebugLevel = 0,

        [timespan]
        $ReconnectTime = [timespan]::FromSeconds(120),

        [string]
        $XmlLogPath,

        [switch]
        $XmlLogPreserve,

        [hashtable]
        $RawConfiguration
    )

    process
    {
        if ($Name -and $script:ScpSessions.ContainsKey($Name))
        {
            throw "A session named '$Name' already exists. Remove it first."
        }

        if ($PSCmdlet.ParameterSetName -eq 'Options')
        {
            $options = $SessionOptions
        }
        else
        {
            $arguments = @{}
            $optionParameters = (Get-Command New-ScpSessionOptions).Parameters.Keys

            # Forward connection settings while keeping common parameters on this command.
            foreach ($key in $PSBoundParameters.Keys)
            {
                if ($key -in $optionParameters -and $key -notin @('WhatIf', 'Confirm', 'Verbose', 'Debug', 'ErrorAction', 'WarningAction', 'InformationAction', 'ErrorVariable', 'WarningVariable', 'InformationVariable', 'OutVariable', 'OutBuffer', 'PipelineVariable', 'ProgressAction'))
                {
                    $arguments[$key] = $PSBoundParameters[$key]
                }
            }

            $options = New-ScpSessionOptions @arguments
        }

        if (!$options.HostName)
        {
            throw 'RemoteHost is required except when Protocol S3 supplies the AWS endpoint.'
        }

        if ($PSCmdlet.ShouldProcess($options.HostName, 'Open WinSCP session'))
        {
            $sessionObject = New-ScpSessionObject -SessionLogPath $SessionLogPath -DebugLogPath $DebugLogPath -DebugLevel $DebugLevel -ReconnectTime $ReconnectTime

            try
            {
                if ($XmlLogPath)
                {
                    $sessionObject.XmlLogPath = $XmlLogPath
                }

                $sessionObject.XmlLogPreserve = [bool]$XmlLogPreserve

                foreach ($key in $RawConfiguration.Keys)
                {
                    $sessionObject.AddRawConfiguration([string]$key, [string]$RawConfiguration[$key])
                }

                $sessionObject.Open($options)

                if (!$Name)
                {
                    $sessionName = [guid]::NewGuid().ToString()
                }
                else
                {
                    $sessionName = $Name
                }

                $sessionObject | Add-Member -NotePropertyName ScpSessionName -NotePropertyValue $sessionName -Force
                $sessionObject | Add-Member -NotePropertyName RemoteHost -NotePropertyValue $options.HostName -Force

                # Track only successfully opened sessions for lookup and module unload cleanup.
                $script:ScpSessions[$sessionName] = $sessionObject
                $sessionObject
            }
            catch
            {
                # Opening can fail after resources have been allocated; dispose before rethrowing.
                $sessionObject.Dispose()
                $PSCmdlet.ThrowTerminatingError($_)
            }
        }
    }
}
