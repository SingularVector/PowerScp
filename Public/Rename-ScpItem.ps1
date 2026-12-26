function Rename-ScpItem
{
    <#
        .SYNOPSIS
            Rename a remote item within its current directory.

        .DESCRIPTION
            Treats the new name as an exact destination name rather than a directory. Existing
            directories are rejected. Force uses sibling backup recovery for file replacement; the
            operation is not atomic and requires server rename/delete support. Supports WhatIf and
            Confirm.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER RemotePath
            Literal remote source path using forward slashes.

        .PARAMETER NewName
            A single new filename or directory name, without a path.

        .PARAMETER Force
            Allow replacing an existing file. The previous target is saved under a unique sibling
            backup name and restored on failure when safe. Directories cannot be replaced; the
            operation is not atomic. A retained backup path is reported if recovery or cleanup
            fails.

        .PARAMETER PassThru
            Return metadata for the renamed item.

        .EXAMPLE
            Rename-ScpItem -Session $session -RemotePath '/powerscp-test/report.tmp' -NewName 'report.csv' -WhatIf
            Previews renaming a file in its current directory.

        .OUTPUTS
            WinSCP.RemoteFileInfo when PassThru is set; otherwise no output.

        .LINK
            Move-ScpItem

        .LINK
            Copy-ScpItem
    #>

    [CmdletBinding(SupportsShouldProcess)]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $RemotePath,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $NewName,

        [switch]
        $Force,

        [switch]
        $PassThru
    )

    process
    {
        Assert-ScpSession $Session
        Assert-ScpLeafName $NewName
        $source = Resolve-ScpRemotePath $RemotePath
        $parent = [WinSCP.RemotePath]::GetDirectoryName($source)
        $destination = [WinSCP.RemotePath]::Combine($parent, $NewName)

        if ($PSCmdlet.ShouldProcess("$source -> $destination", 'Rename remote item'))
        {
            try
            {
                Invoke-ScpRelocation -Session $Session -RemotePath $source -Destination $destination -ExactDestination -Force:$Force -PassThru:$PassThru
            }
            catch
            {
                $PSCmdlet.ThrowTerminatingError($_)
            }
        }
    }
}
