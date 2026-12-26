function Get-ScpChildItem
{
    <#
        .SYNOPSIS
            List remote directory contents with optional recursion and name filtering.

        .DESCRIPTION
            Enumerates remote file metadata. Positive Depth values limit traversal; a directory at
            the boundary can be returned without opening it. Bounded traversal warns when a child
            directory cannot be read. An unreadable starting directory reports an error.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER RemotePath
            One or more starting directories. Defaults to the session current directory (.). Use
            forward slashes.

        .PARAMETER Filter
            WinSCP Windows-style wildcard applied to names. Defaults to *. Brackets are literal
            characters.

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

        .EXAMPLE
            Get-ScpChildItem -Session $session -RemotePath '/incoming' -Filter '*.csv' -FilesOnly
            Lists CSV files directly under /incoming.

        .EXAMPLE
            Get-ScpChildItem -Session $session -RemotePath '/incoming' -Recurse -Depth 1 -Name
            Returns names from the starting directory and its immediate subdirectories.

        .OUTPUTS
            WinSCP.RemoteFileInfo or System.String

        .LINK
            Get-ScpItem

        .LINK
            Get-ScpItemType

        .LINK
            https://winscp.net/eng/docs/library_session_enumerateremotefiles
    #>

    [CmdletBinding()]
    [OutputType([WinSCP.RemoteFileInfo])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [ValidateNotNullOrEmpty()]
        [string[]]
        $RemotePath = @('.'),

        [string]
        $Filter = '*',

        [switch]
        $Recurse,

        [ValidateRange(0, 2147483647)]
        [int]
        $Depth = 0,

        [Alias('File')]
        [switch]
        $FilesOnly,

        [Alias('Directory')]
        [switch]
        $DirectoriesOnly,

        [switch]
        $Name
    )

    process
    {
        Assert-ScpSession $Session

        if ($FilesOnly -and $DirectoriesOnly)
        {
            throw 'Use FilesOnly or DirectoriesOnly, not both.'
        }

        if ($Depth -gt 0 -and !$Recurse)
        {
            throw 'Depth requires Recurse.'
        }

        $options = [WinSCP.EnumerationOptions]::None

        if ($Recurse)
        {
            $options = $options -bor [WinSCP.EnumerationOptions]::AllDirectories
        }

        if (!$FilesOnly)
        {
            $options = $options -bor [WinSCP.EnumerationOptions]::MatchDirectories
        }

        # A positive depth requires bounded traversal. Unlimited enumeration can
        # continue to use WinSCP's native filtering and recursion.
        if ($Depth -gt 0)
        {
            $matcher = New-ScpEnumerationMatcher -Filter $Filter
        }

        foreach ($path in (Resolve-ScpRemotePath $RemotePath))
        {
            # Stream both enumeration paths into the same output filter.
            & {
                if ($Depth -gt 0)
                {
                    Get-ScpBoundedRemoteItem -Session $Session -Path $path -RemainingDepth $Depth -Matcher $matcher
                }
                else
                {
                    $Session.EnumerateRemoteFiles($path, $Filter, $options)
                }
            } | ForEach-Object {
                $item = $_

                if ((!$FilesOnly -or !$item.IsDirectory) -and
                    (!$DirectoriesOnly -or $item.IsDirectory))
                {
                    if ($Name)
                    {
                        $item.Name
                    }
                    else
                    {
                        $item
                    }
                }
            }
        }
    }
}
