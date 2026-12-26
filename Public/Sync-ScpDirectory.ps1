function Sync-ScpDirectory
{
    <#
        .SYNOPSIS
            Synchronize local and remote directories.

        .DESCRIPTION
            Synchronizes the directories in the requested direction. Removal requires the explicit
            Remove switch. WhatIf describes the operation; use Compare-ScpDirectory to inspect
            individual planned differences. Changes from a previously completed operation can
            remain if synchronization later fails. Supports WhatIf and Confirm.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER LocalPath
            Existing local filesystem directory.

        .PARAMETER RemotePath
            Remote directory to compare or synchronize. Use forward slashes.

        .PARAMETER Mode
            Remote (default) uploads local changes, Local downloads remote changes, and Both
            synchronizes in both directions.

        .PARAMETER Remove
            Include deletion of obsolete files on the destination side. Disabled by default;
            cannot be combined with Mode Both.

        .PARAMETER Mirror
            Include older source files when synchronizing in one direction. Cannot be combined
            with Mode Both.

        .PARAMETER Criteria
            Comparison criteria such as Time (default), Size, Checksum, or a supported
            combination. Both requires Time.

        .PARAMETER TransferOptions
            A reusable WinSCP.TransferOptions object, for example from New-ScpTransferOptions.
            Omit it to use the module defaults.

        .EXAMPLE
            Sync-ScpDirectory -Session $session -LocalPath './data' -RemotePath '/powerscp-test' -Mode Remote -WhatIf
            Previews an upload synchronization without transferring or deleting files.

        .OUTPUTS
            WinSCP.SynchronizationResult

        .LINK
            Compare-ScpDirectory

        .LINK
            https://winscp.net/eng/docs/library_session_synchronizedirectories
    #>

    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([WinSCP.SynchronizationResult])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $LocalPath,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $RemotePath,

        [ValidateSet('Local', 'Remote', 'Both')]
        [string]
        $Mode = 'Remote',

        [switch]
        $Remove,

        [switch]
        $Mirror,

        [WinSCP.SynchronizationCriteria]
        $Criteria = [WinSCP.SynchronizationCriteria]::Time,

        [WinSCP.TransferOptions]
        $TransferOptions = (New-ScpTransferOptions)
    )

    process
    {
        Assert-ScpSession $Session
        $RemotePath = Resolve-ScpRemotePath $RemotePath

        if ($Mode -eq 'Both' -and ($Remove -or $Mirror))
        {
            throw 'Remove and Mirror cannot be used with Mode Both.'
        }

        $directory = Get-Item -LiteralPath $LocalPath -ErrorAction Stop

        if (!$directory.PSIsContainer -or $directory.PSProvider.Name -ne 'FileSystem')
        {
            throw 'LocalPath must be an existing filesystem directory.'
        }

        if ($PSCmdlet.ShouldProcess("$LocalPath <-> $RemotePath", "Synchronize ($Mode, Remove=$Remove, Mirror=$Mirror)"))
        {
            try
            {
                $result = $Session.SynchronizeDirectories([WinSCP.SynchronizationMode]$Mode, $directory.FullName, $RemotePath, [bool]$Remove, [bool]$Mirror, $Criteria, $TransferOptions)

                $result.Check()
                $result
            }
            catch
            {
                $PSCmdlet.ThrowTerminatingError($_)
            }
        }
    }
}
