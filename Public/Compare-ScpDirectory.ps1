function Compare-ScpDirectory
{
    <#
        .SYNOPSIS
            Inspect planned directory synchronization differences without transferring files.

        .DESCRIPTION
            Compares local and remote directories using the supplied synchronization settings.
            Returns WinSCP differences describing planned operations, without applying them. Use
            the same settings for Sync-ScpDirectory. The comparison is not a lock or guarantee
            that the directories remain unchanged.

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
            Compare-ScpDirectory -Session $session -LocalPath './data' -RemotePath '/powerscp-test' -Mode Remote
            Lists the proposed upload synchronization differences without changing the
            directories.

        .OUTPUTS
            WinSCP.ComparisonDifference objects

        .LINK
            Sync-ScpDirectory

        .LINK
            https://winscp.net/eng/docs/library_session_comparedirectories
    #>

    [CmdletBinding()]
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

        $Session.CompareDirectories([WinSCP.SynchronizationMode]$Mode, $directory.FullName, $RemotePath, [bool]$Remove, [bool]$Mirror, $Criteria, $TransferOptions)
    }
}
