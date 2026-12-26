function Get-ScpItemCheckSum
{
    <#
        .SYNOPSIS
            Calculate a remote file checksum.

        .DESCRIPTION
            Uses the server checksum extension over SFTP or FTP where supported. The chosen
            algorithm must be supported by the remote server. The command returns checksum bytes,
            not a formatted hexadecimal string. Process each file separately when comparing
            multiple hashes.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER ItemName
            One or more literal remote file paths. RemotePath is an alias. Use forward slashes.

        .PARAMETER HashAlgorithm
            Server-supported algorithm. Defaults to sha-256; weaker legacy algorithms are
            available for interoperability.

        .EXAMPLE
            [byte[]]$checksum = Get-ScpItemCheckSum -Session $session -ItemName '/incoming/report.csv'
            [BitConverter]::ToString($checksum).Replace('-', '').ToLowerInvariant()
            Calculates SHA-256 and converts the returned bytes into a lowercase hexadecimal string
            on PowerShell 5.1 or later.

        .OUTPUTS
            System.Byte (checksum bytes)

        .LINK
            Get-ScpItemType

        .LINK
            https://winscp.net/eng/docs/library_session_calculatefilechecksum
    #>

    [CmdletBinding()]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [Parameter(Mandatory)]
        [Alias('RemotePath')]
        [ValidateNotNullOrEmpty()]
        [string[]]
        $ItemName,

        [ValidateSet('md2', 'md5', 'sha-1', 'sha-224', 'sha-256', 'sha-384', 'sha-512', 'shake128', 'shake256')]
        [string]
        $HashAlgorithm = 'sha-256'
    )

    process
    {
        Assert-ScpSession $Session

        foreach ($path in (Resolve-ScpRemotePath $ItemName))
        {
            $Session.CalculateFileChecksum($HashAlgorithm, $path)
        }
    }
}
