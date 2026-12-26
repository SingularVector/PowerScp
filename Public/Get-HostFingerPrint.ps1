function Get-HostFingerPrint
{
    <#
        .SYNOPSIS
            Scan the SSH host key or TLS certificate fingerprint of a server.

        .DESCRIPTION
            Scans a server on Windows without opening a reusable authenticated session. A scan
            alone does not establish trust: compare the returned fingerprint independently with
            the server administrator before connecting. SHA-256 is recommended. For TLS, supply
            secure connection settings or reusable options.

        .PARAMETER SessionOptions
            A reusable WinSCP.SessionOptions object. For an SSH scan, build it with
            New-ScpSessionOptions -Scan.

        .PARAMETER RemoteHost
            Server hostname or address to scan.

        .PARAMETER UserName
            Legacy login name accepted by the wrapper. WinSCP fingerprint scans do not require
            authentication.

        .PARAMETER Password
            Legacy plaintext password accepted by the wrapper. Do not supply a password for a
            fingerprint scan.

        .PARAMETER Credentials
            Optional legacy-compatible credential representation. Cannot be combined with UserName
            or Password; authentication is not needed for scanning.

        .PARAMETER PortNumber
            Remote TCP port. Zero (default) uses the protocol default.

        .PARAMETER ConnectionTimeOut
            Response timeout as a TimeSpan. Defaults to 15 seconds.

        .PARAMETER Algorithm
            SHA-256 (default and recommended) or legacy SSH MD5. Do not use MD5 for new
            connections.

        .PARAMETER Protocol
            Connection protocol. Defaults to Scp; use Sftp for SFTP.

        .PARAMETER FtpSecure
            FTP security mode. Use Explicit or Implicit for an FTPS certificate scan.

        .PARAMETER WebDavSecure
            Enable TLS for a WebDAV certificate scan.

        .EXAMPLE
            Get-HostFingerPrint -RemoteHost sftp.example.org -Protocol Sftp
            Scans the server host key. Verify the fingerprint through a separate trusted channel
            before using it.

        .OUTPUTS
            System.String

        .LINK
            New-ScpSessionOptions

        .LINK
            https://winscp.net/eng/docs/library_session_scanfingerprint
    #>

    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingUsernameAndPasswordParams', '', Justification = 'Legacy username/password parameters are retained for compatibility; PSCredential is the recommended alternative.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingPlainTextForPassword', '', Justification = 'Legacy string passwords are retained for compatibility; use Credentials and SecurePrivateKeyPassphrase instead.')]
    [CmdletBinding(DefaultParameterSetName = 'Connection')]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline, ParameterSetName = 'Options')]
        [WinSCP.SessionOptions]
        $SessionOptions,

        [Parameter(Mandatory, ParameterSetName = 'Connection')]
        [Alias('Host', 'Server', 'RemoteServer')]
        [string]
        $RemoteHost,

        [Parameter(ParameterSetName = 'Connection')]
        [string]
        $UserName,

        [Parameter(ParameterSetName = 'Connection')]
        [Alias('UserPassword')]
        [string]
        $Password,

        [Parameter(ParameterSetName = 'Connection')]
        [pscredential]
        $Credentials,

        [Parameter(ParameterSetName = 'Connection')]
        [ValidateRange(0, 65535)]
        [int]
        $PortNumber = 0,

        [Parameter(ParameterSetName = 'Connection')]
        [timespan]
        $ConnectionTimeOut = [timespan]::FromSeconds(15),

        [ValidateSet('SHA-256', 'MD5')]
        [string]
        $Algorithm = 'SHA-256',

        [Parameter(ParameterSetName = 'Connection')]
        [WinSCP.Protocol]
        $Protocol = 'Scp',

        [Parameter(ParameterSetName = 'Connection')]
        [WinSCP.FtpSecure]
        $FtpSecure = 'None',

        [Parameter(ParameterSetName = 'Connection')]
        [switch]
        $WebDavSecure
    )

    process
    {
        if ($PSCmdlet.ParameterSetName -eq 'Options')
        {
            $options = $SessionOptions
        }
        else
        {
            if ($Credentials -and ($PSBoundParameters.ContainsKey('UserName') -or $PSBoundParameters.ContainsKey('Password')))
            {
                throw 'Use Credentials or UserName/Password, not both.'
            }

            $arguments = @{
                RemoteHost = $RemoteHost
                ServerPort = $PortNumber
                Protocol = $Protocol
                ConnectionTimeOut = $ConnectionTimeOut
                Scan = $true
            }

            if ($Credentials)
            {
                $arguments.Credentials = $Credentials
            }
            else
            {
                if ($UserName)
                {
                    $arguments.UserName = $UserName
                }

                if ($PSBoundParameters.ContainsKey('Password'))
                {
                    $arguments.UserPassword = $Password
                }
            }

            foreach ($key in @('FtpSecure', 'WebDavSecure'))
            {
                if ($PSBoundParameters.ContainsKey($key))
                {
                    $arguments[$key] = $PSBoundParameters[$key]
                }
            }

            $options = New-ScpSessionOptions @arguments
        }

        $session = New-ScpSessionObject

        try
        {
            $session.ScanFingerprint($options, $Algorithm)
        }
        finally
        {
            $session.Dispose()
        }
    }
}
