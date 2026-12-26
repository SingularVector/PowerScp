function Get-ScpItemType
{
    <#
        .SYNOPSIS
            Retrieve metadata for literal remote files or directories.

        .DESCRIPTION
            Uses the server metadata lookup for each supplied path. Returns metadata including
            name, size, last modification time and directory status. A missing or unreadable item
            reports an error.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER RemotePath
            One or more literal remote paths. Use forward slashes; backslashes are not converted.

        .PARAMETER Filter
            Optional PowerShell wildcard expression applied to the name after metadata is
            retrieved.

        .EXAMPLE
            Get-ScpItemType -Session $session -RemotePath '/incoming/report.csv'
            Returns the metadata of the exact file.

        .OUTPUTS
            WinSCP.RemoteFileInfo

        .LINK
            Get-ScpItem

        .LINK
            Test-ScpPath
    #>

    [CmdletBinding()]
    [OutputType([WinSCP.RemoteFileInfo])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]
        $RemotePath,

        [string]
        $Filter
    )

    process
    {
        Assert-ScpSession $Session

        foreach ($path in (Resolve-ScpRemotePath $RemotePath))
        {
            $item = $Session.GetFileInfo($path)

            if (!$Filter -or $item.Name -like $Filter)
            {
                $item
            }
        }
    }
}
