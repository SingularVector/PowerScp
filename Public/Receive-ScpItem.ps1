function Receive-ScpItem
{
    <#
        .SYNOPSIS
            Download remote files or directories into a local directory.

        .DESCRIPTION
            The local destination must already exist. Remote paths are WinSCP masks by default;
            LiteralPath selects exact items. Existing local files can be overwritten by default.
            Remote sources remain unless Remove is supplied. A failed transfer stops the
            invocation; earlier successful transfers are not rolled back. Supports WhatIf and
            Confirm.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER RemotePath
            One or more remote WinSCP file masks or literal paths. Use forward slashes.

        .PARAMETER LocalPath
            Existing local filesystem directory for the downloads.

        .PARAMETER TransferOptions
            A reusable WinSCP.TransferOptions object, for example from New-ScpTransferOptions.
            Omit it to use the module defaults.

        .PARAMETER Remove
            Delete remote sources after successful transfer. Disabled by default.

        .PARAMETER LiteralPath
            Escape WinSCP mask characters in the source path to select a specific file or
            directory.

        .PARAMETER DestinationFileName
            A valid Windows filename for one downloaded file. Requires exactly one literal remote
            file, not a directory.

        .EXAMPLE
            Receive-ScpItem -Session $session -RemotePath '/outgoing/*.csv' -LocalPath './downloads' -WhatIf
            Previews downloading CSV files into an existing local directory, keeping the remote
            sources.

        .EXAMPLE
            Receive-ScpItem -Session $session -RemotePath '/outgoing/report[1].txt' -LiteralPath -LocalPath './downloads' -DestinationFileName 'saved.txt'
            Downloads a literal bracket filename under a different local name.

        .OUTPUTS
            WinSCP.TransferOperationResult

        .LINK
            Send-ScpItem

        .LINK
            New-ScpTransferOptions

        .LINK
            https://winscp.net/eng/docs/library_session_getfiles
    #>

    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([WinSCP.TransferOperationResult])]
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
        $LocalPath,

        [WinSCP.TransferOptions]
        $TransferOptions = (New-ScpTransferOptions),

        [switch]
        $Remove,

        [switch]
        $LiteralPath,

        [ValidateNotNullOrEmpty()]
        [string]
        $DestinationFileName
    )

    process
    {
        Assert-ScpSession $Session
        $directory = Get-Item -LiteralPath $LocalPath -ErrorAction Stop

        if (!$directory.PSIsContainer -or $directory.PSProvider.Name -ne 'FileSystem')
        {
            throw 'LocalPath must be an existing filesystem directory.'
        }

        # A trailing separator tells WinSCP to preserve source filenames inside this directory.
        $destination = $directory.FullName.TrimEnd([char[]]'\/') + [IO.Path]::DirectorySeparatorChar

        if ($DestinationFileName)
        {
            if (!$LiteralPath -or $RemotePath.Count -ne 1)
            {
                throw 'DestinationFileName requires one literal remote file.'
            }

            Assert-ScpLeafName $DestinationFileName
            Assert-ScpLocalLeafName $DestinationFileName
            $destination = Join-Path $directory.FullName $DestinationFileName
        }

        foreach ($path in (Resolve-ScpRemotePath $RemotePath))
        {
            try
            {
                $source = $path

                if ($DestinationFileName -and $Session.GetFileInfo($source).IsDirectory)
                {
                    throw 'DestinationFileName requires a remote file, not a directory.'
                }

                # Validate metadata using the exact path before converting it to a transfer mask.
                if ($LiteralPath)
                {
                    $source = [WinSCP.RemotePath]::EscapeFileMask($source)
                }

                $action = 'Download'

                if ($Remove)
                {
                    $action = 'Download and remove remote source'
                }

                if ($PSCmdlet.ShouldProcess("$path -> $destination", $action))
                {
                    $result = $Session.GetFiles($source, $destination, [bool]$Remove, $TransferOptions)

                    $result.Check()
                    $result
                }
            }
            catch
            {
                $PSCmdlet.ThrowTerminatingError($_)
            }
        }
    }
}
