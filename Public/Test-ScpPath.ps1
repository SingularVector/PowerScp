function Test-ScpPath
{
    <#
        .SYNOPSIS
            Check whether literal remote paths exist.

        .DESCRIPTION
            Calls WinSCP FileExists for each supplied path and returns its Boolean result.
            Communication or permission failures may still raise errors; false is not proof of
            network connectivity.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER RemotePath
            One or more literal remote paths. Use forward slashes; backslashes are not converted.

        .EXAMPLE
            Test-ScpPath -Session $session -RemotePath '/incoming/report.csv'
            Checks the existence of the exact remote file.

        .OUTPUTS
            System.Boolean

        .LINK
            Get-ScpItemType
    #>

    [CmdletBinding()]
    [OutputType([bool])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]
        $RemotePath
    )

    process
    {
        Assert-ScpSession $Session

        foreach ($path in (Resolve-ScpRemotePath $RemotePath))
        {
            $Session.FileExists($path)
        }
    }
}
