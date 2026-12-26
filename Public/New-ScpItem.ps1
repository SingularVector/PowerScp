function New-ScpItem
{
    <#
        .SYNOPSIS
            Create a remote directory or a UTF-8 text file.

        .DESCRIPTION
            Creates files using UTF-8 without a BOM. An existing file requires Force before
            replacement. Directory destinations cannot be replaced with files. File parents must
            already exist; Force creates missing parents when creating directories. Supports
            WhatIf and Confirm.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER RemotePath
            One or more literal remote paths. Use forward slashes; backslashes are not converted.

        .PARAMETER ItemType
            File (default) or Directory.

        .PARAMETER Value
            Initial text for a file; defaults to an empty string. Not valid for a directory.

        .PARAMETER Force
            Allow replacing existing files or creating missing directory parents. Does not allow a
            file to replace a directory.

        .PARAMETER TransferOptions
            Requires Binary transfer mode, Overwrite mode and no FileMask. These constraints avoid
            text conversion and accidental filtering. Applies to file creation only.

        .EXAMPLE
            New-ScpItem -Session $session -RemotePath '/powerscp-test/ready.flag'
            Creates an empty remote test file. An existing file requires Force.

        .OUTPUTS
            WinSCP.RemoteFileInfo

        .LINK
            New-ScpDirectory

        .LINK
            Set-ScpContent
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

        [ValidateSet('File', 'Directory')]
        [string]
        $ItemType = 'File',

        [AllowEmptyString()]
        [string]
        $Value = '',

        [switch]
        $Force,

        [WinSCP.TransferOptions]
        $TransferOptions = (New-ScpTransferOptions)
    )

    process
    {
        Assert-ScpSession $Session

        foreach ($path in (Resolve-ScpRemotePath $RemotePath))
        {
            if ($PSCmdlet.ShouldProcess($path, "Create remote $ItemType"))
            {
                try
                {
                    if ($ItemType -eq 'Directory')
                    {
                        if ($PSBoundParameters.ContainsKey('Value'))
                        {
                            throw 'Value applies to files only.'
                        }

                        New-ScpDirectory -Session $Session -RemotePath $path -Force:$Force -SuppressOutput -ErrorAction Stop
                    }
                    else
                    {
                        if ($Session.FileExists($path))
                        {
                            if (!$Force)
                            {
                                throw "Remote item already exists: $path. Use Force to replace it."
                            }

                            if ($Session.GetFileInfo($path).IsDirectory)
                            {
                                throw 'Cannot replace a directory with a file.'
                            }
                        }

                        $options = Resolve-ScpContentTransferOption $TransferOptions

                        Write-ScpByte -Session $Session -RemotePath $path -Bytes ([Text.UTF8Encoding]::new($false).GetBytes($Value)) -TransferOptions $options | Out-Null
                    }

                    $Session.GetFileInfo($path)
                }
                catch
                {
                    $PSCmdlet.ThrowTerminatingError($_)
                }
            }
        }
    }
}
