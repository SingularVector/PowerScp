function Remove-ScpItem
{
    <#
        .SYNOPSIS
            Remove remote files or directories.

        .DESCRIPTION
            Deletion can remove directory contents as well as files. Paths are literal unless
            UseFileMask is requested. Review the intended targets with WhatIf first. On failure
            the command stops; earlier successful removals cannot be undone. Supports Confirm and
            WhatIf.

        .PARAMETER RemotePath
            One or more remote paths. Accepts paths through the pipeline. Paths are literal unless
            UseFileMask is supplied. Use forward slashes.

        .PARAMETER Session
            An open WinSCP session returned by New-ScpSession.

        .PARAMETER UseFileMask
            Interpret RemotePath as a WinSCP file mask instead of escaping wildcard characters.
            This can match multiple items.

        .EXAMPLE
            Remove-ScpItem -Session $session -RemotePath '/powerscp-test/report[1].csv' -WhatIf
            Previews removing the exact file with brackets in its name.

        .EXAMPLE
            Remove-ScpItem -Session $session -RemotePath '/powerscp-test/*.tmp' -UseFileMask -WhatIf
            Previews a mask-based deletion; review matching remote files separately before
            running.

        .OUTPUTS
            WinSCP.RemovalOperationResult

        .LINK
            Test-ScpPath

        .LINK
            Get-ScpChildItem
    #>

    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    [OutputType([WinSCP.RemovalOperationResult])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [ValidateNotNullOrEmpty()]
        [string[]]
        $RemotePath,

        [Parameter(Mandatory)]
        [WinSCP.Session]
        $Session,

        [switch]
        $UseFileMask
    )

    process
    {
        Assert-ScpSession $Session

        foreach ($path in (Resolve-ScpRemotePath $RemotePath))
        {
            $mask = $path

            if (!$UseFileMask)
            {
                $mask = [WinSCP.RemotePath]::EscapeFileMask($path)
            }

            if ($PSCmdlet.ShouldProcess($path, 'Remove remote item'))
            {
                try
                {
                    $result = $Session.RemoveFiles($mask)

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
