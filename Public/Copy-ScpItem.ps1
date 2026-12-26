function Copy-ScpItem
{
    <#
        .SYNOPSIS
            Copy remote items to another remote path.

        .DESCRIPTION
            Copies files on the remote server where supported by the protocol and server.
            Directories are not supported. An existing destination directory receives the original
            source name. Multiple sources require an existing destination directory. Force
            replaces files only, requiring rename and delete permissions for backup recovery. The
            operation is not atomic and does not lock out other clients. If replacement fails,
            restoration occurs only when the target is absent; otherwise the backup is retained.
            Supports WhatIf and Confirm.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER RemotePath
            One or more literal remote paths. Use forward slashes; backslashes are not converted.

        .PARAMETER Destination
            Exact destination path or existing destination directory. Multiple sources require an
            existing directory.

        .PARAMETER Force
            Allow replacing an existing file. The previous target is saved under a unique sibling
            backup name and restored on failure when safe. Directories cannot be replaced; the
            operation is not atomic. A retained backup path is reported if recovery or cleanup
            fails.

        .PARAMETER PassThru
            Return metadata for the resulting remote item.

        .EXAMPLE
            Copy-ScpItem -Session $session -RemotePath '/powerscp-test/report.csv' -Destination '/powerscp-test/archive' -WhatIf
            Previews a remote copy into an existing archive directory.

        .OUTPUTS
            WinSCP.RemoteFileInfo when PassThru is set; otherwise no output.

        .LINK
            Rename-ScpItem

        .LINK
            Get-ScpItemType
    #>

    [CmdletBinding(SupportsShouldProcess)]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]
        $RemotePath,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $Destination,

        [switch]
        $Force,

        [switch]
        $PassThru
    )

    process
    {
        Assert-ScpSession $Session

        $Destination = Resolve-ScpRemotePath $Destination

        foreach ($path in (Resolve-ScpRemotePath $RemotePath))
        {
            if ($PSCmdlet.ShouldProcess("$path -> $Destination", 'Copy remote item'))
            {
                try
                {
                    if ($RemotePath.Count -gt 1 -and (!$Session.FileExists($Destination) -or !$Session.GetFileInfo($Destination).IsDirectory))
                    {
                        throw 'Multiple source items require an existing destination directory.'
                    }

                    Invoke-ScpRelocation -Session $Session -RemotePath $path -Destination $Destination -Copy:$true -Force:$Force -PassThru:$PassThru
                }
                catch
                {
                    $PSCmdlet.ThrowTerminatingError($_)
                }
            }
        }
    }
}
