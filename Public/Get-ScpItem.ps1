function Get-ScpItem
{
    <#
        .SYNOPSIS
            List remote directory contents or retrieve metadata for a literal path.

        .DESCRIPTION
            Preserves the original listing behaviour of Get-ScpItem. With LiteralPath, performs a
            metadata lookup rather than enumerating directory contents. Use Receive-ScpItem to
            download files.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER RemotePath
            Remote directory to list, or one or more exact remote file/directory paths when
            LiteralPath is used. Defaults to the session current directory (.).

        .PARAMETER Filter
            Wildcard for the returned name. Listing uses WinSCP Windows-style wildcards;
            LiteralPath uses PowerShell wildcard matching on the retrieved item name.

        .PARAMETER Recurse
            Include subdirectories. Without this switch only immediate children are listed.

        .PARAMETER Depth
            Maximum subdirectory levels to visit with Recurse. Immediate children are at depth
            zero; zero means unlimited. Positive values prevent listing deeper directories.

        .PARAMETER FilesOnly
            Return only files and other non-directory entries. Cannot be combined with
            DirectoriesOnly.

        .PARAMETER DirectoriesOnly
            Return only directories. Cannot be combined with FilesOnly.

        .PARAMETER Name
            Return item names instead of WinSCP.RemoteFileInfo objects.

        .PARAMETER LiteralPath
            Retrieve metadata for the exact path instead of enumerating it. Cannot be combined
            with Recurse, positive Depth, FilesOnly, DirectoriesOnly or Name.

        .EXAMPLE
            Get-ScpItem -Session $session -RemotePath '/incoming' -Filter '*.csv'
            Lists matching files or directories under /incoming.

        .EXAMPLE
            Get-ScpItem -Session $session -RemotePath '/incoming/report[1].csv' -LiteralPath
            Retrieves metadata for the exact filename, including its brackets.

        .OUTPUTS
            WinSCP.RemoteFileInfo or System.String

        .LINK
            Get-ScpChildItem

        .LINK
            Get-ScpItemType
    #>

    [CmdletBinding()]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [string[]]
        $RemotePath = @('.'),

        [string]
        $Filter = '*',

        [switch]
        $Recurse,

        [ValidateRange(0, 2147483647)]
        [int]
        $Depth = 0,

        [switch]
        $FilesOnly,

        [switch]
        $DirectoriesOnly,

        [switch]
        $Name,

        [switch]
        $LiteralPath
    )

    process
    {
        # Keep the legacy listing interface separate from exact metadata lookup.
        if ($LiteralPath)
        {
            if ($Recurse -or $Depth -or $FilesOnly -or $DirectoriesOnly -or $Name)
            {
                throw 'LiteralPath metadata lookup cannot be combined with listing switches.'
            }

            Get-ScpItemType -Session $Session -RemotePath $RemotePath -Filter $Filter
        }
        else
        {
            $arguments = @{}

            foreach ($key in $PSBoundParameters.Keys)
            {
                if ($key -ne 'LiteralPath')
                {
                    $arguments[$key] = $PSBoundParameters[$key]
                }
            }

            $arguments.Session = $Session
            Get-ScpChildItem @arguments
        }
    }
}
