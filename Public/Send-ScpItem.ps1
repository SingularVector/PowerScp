function Send-ScpItem
{
    <#
        .SYNOPSIS
            Upload literal local files or directories to a remote directory.

        .DESCRIPTION
            Normal uploads retain directory structure. A batch checks or creates its remote
            destination once, after an upload is approved. Duplicate destination names, including
            case-only differences, are rejected before transferring; overlapping source
            directories are rejected if Remove is enabled. Existing files can be overwritten by
            default. Failed transfers terminate the invocation; earlier successful transfers are
            not rolled back. WhatIf prevents both transfer and remote directory creation.

        .PARAMETER LocalPath
            One or more literal local filesystem paths. Directories are transferred recursively.

        .PARAMETER RemotePath
            Destination directory on the remote server. Use forward slashes; missing parents are
            created.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER TransferOptions
            A reusable WinSCP.TransferOptions object, for example from New-ScpTransferOptions.
            Omit it to use the module defaults. Cannot be combined with individual runtime
            transfer settings.

        .PARAMETER SpeedLimit
            Maximum transfer speed in KB/s. Zero (default) means unlimited.

        .PARAMETER FileMask
            WinSCP transfer file mask used to include or exclude files. This is separate from the
            source path.

        .PARAMETER Permissions
            Unix octal upload permissions, such as 644, 755 or 0755. Requires server support.

        .PARAMETER OverWriteMode
            Overwrite (default) replaces existing files. Resume continues a smaller partial file;
            Append adds to an existing file. Resume and Append require protocol support.

        .PARAMETER PreserveTimeStamp
            Preserve the source modification time on the destination where supported. Defaults to
            true.

        .PARAMETER TransferMode
            Binary (default) preserves bytes. Ascii performs text conversion; Text is an alias for
            Ascii. Automatic selects a mode based on the file extension.

        .PARAMETER TransferFilesOnly
            Flatten a local directory tree into the destination; hidden files are not included by
            default. Duplicate names are rejected.

        .PARAMETER Remove
            Delete local source files after successful transfer. Disabled by default; not a
            batch-wide atomic move.

        .PARAMETER DestinationFileName
            Rename one local file during upload. Cannot be combined with TransferFilesOnly; supply
            a leaf name, not a directory path.

        .EXAMPLE
            Send-ScpItem -Session $session -LocalPath './report[1].csv' -RemotePath '/powerscp-test' -WhatIf
            Previews an upload without treating brackets as a local wildcard.

        .EXAMPLE
            Send-ScpItem -Session $session -LocalPath './report.csv' -RemotePath '/powerscp-test' -DestinationFileName 'ready.csv'
            Uploads one test file under a new name, keeping the local source.

        .OUTPUTS
            WinSCP.TransferOperationResult

        .LINK
            Receive-ScpItem

        .LINK
            New-ScpTransferOptions

        .LINK
            https://winscp.net/eng/docs/library_session_putfiles
    #>

    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'RuntimeTransferOptions')]
    [OutputType([WinSCP.TransferOperationResult])]
    param
    (
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]
        $LocalPath,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $RemotePath,

        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [Parameter(Mandatory, ParameterSetName = 'TransferOptionsObject')]
        [ValidateNotNull()]
        [WinSCP.TransferOptions]
        $TransferOptions,

        [Parameter(ParameterSetName = 'RuntimeTransferOptions')]
        [ValidateRange(0, 2147483647)]
        [int]
        $SpeedLimit = 0,

        [Parameter(ParameterSetName = 'RuntimeTransferOptions')]
        [string]
        $FileMask,

        [Parameter(ParameterSetName = 'RuntimeTransferOptions')]
        [ValidatePattern('^[0-7]{3,4}$')]
        [string]
        $Permissions,

        [Parameter(ParameterSetName = 'RuntimeTransferOptions')]
        [ValidateSet('Overwrite', 'Resume', 'Append')]
        [string]
        $OverWriteMode = 'Overwrite',

        [Parameter(ParameterSetName = 'RuntimeTransferOptions')]
        [bool]
        $PreserveTimeStamp = $true,

        [Parameter(ParameterSetName = 'RuntimeTransferOptions')]
        [ValidateSet('Automatic', 'Binary', 'Ascii', 'Text')]
        [string]
        $TransferMode = 'Binary',

        [switch]
        $TransferFilesOnly,

        [switch]
        $Remove,

        [ValidateNotNullOrEmpty()]
        [string]
        $DestinationFileName
    )

    process
    {
        Assert-ScpSession $Session
        $options = Resolve-ScpTransferOption $PSBoundParameters
        $destination = (Resolve-ScpRemotePath $RemotePath).TrimEnd('/') + '/'
        $sources = @(foreach ($path in $LocalPath)
            {
                $item = Get-Item -LiteralPath $path -ErrorAction Stop

                if ($item.PSProvider.Name -ne 'FileSystem')
                {
                    throw 'LocalPath must use the FileSystem provider.'
                }

                if ($TransferFilesOnly -and $item.PSIsContainer)
                {
                    Get-ChildItem -LiteralPath $item.FullName -File -Recurse -ErrorAction Stop
                }
                else
                {
                    $item
                }
            })

        if ($DestinationFileName)
        {
            Assert-ScpLeafName $DestinationFileName

            if ($TransferFilesOnly -or $sources.Count -ne 1 -or $sources[0].PSIsContainer)
            {
                throw 'DestinationFileName requires one local file without TransferFilesOnly.'
            }

            $target = [WinSCP.RemotePath]::EscapeOperationMask([WinSCP.RemotePath]::Combine($destination, $DestinationFileName))
        }
        else
        {
            $target = $destination
        }

        # All top-level sources share one destination directory, including non-flattened uploads.
        # Compare names conservatively for servers with case-insensitive filesystems.
        $duplicates = $sources | Group-Object Name | Where-Object Count -GT 1

        if ($duplicates)
        {
            throw 'Upload would overwrite duplicate filenames in the destination.'
        }

        # Removing a directory source can invalidate another requested source inside it.
        if ($Remove)
        {
            foreach ($directory in $sources | Where-Object PSIsContainer)
            {
                $prefix = $directory.FullName.TrimEnd([char[]]'\/') + [IO.Path]::DirectorySeparatorChar

                foreach ($item in $sources)
                {
                    if ($item.FullName.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase))
                    {
                        throw 'Remove cannot be used with overlapping local source directories and files.'
                    }
                }
            }
        }

        $action = 'Upload'

        if ($Remove)
        {
            $action = 'Upload and remove local source'
        }

        # Check/create the shared destination once per session and batch, only
        # after an upload has been approved.
        $destinationReady = $false

        foreach ($item in $sources)
        {
            if ($PSCmdlet.ShouldProcess("$($item.FullName) -> $target", $action))
            {
                try
                {
                    if (!$destinationReady)
                    {
                        $destinationReady = New-ScpDirectory -Session $Session -RemotePath $destination -Force -ErrorAction Stop

                        # Directory creation may have been declined through ShouldProcess.
                        if (!$destinationReady)
                        {
                            continue
                        }
                    }

                    $result = $Session.PutFiles([WinSCP.RemotePath]::EscapeFileMask($item.FullName), $target, [bool]$Remove, $options)

                    # WinSCP records transfer failures in the result; raise them before returning it.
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
}
