function New-ScpDirectory
{
    <#
        .SYNOPSIS
            Create one or more remote directories.

        .DESCRIPTION
            Returns true for an existing directory or after successful creation. An existing file
            at the requested path reports an error. Supports WhatIf and Confirm; Force permits
            creation of missing parent directories.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER RemotePath
            One or more literal remote paths. Use forward slashes; backslashes are not converted.

        .PARAMETER Force
            Create missing parent directories before creating the requested directory.

        .PARAMETER SuppressOutput
            Do not emit Boolean success output. Errors are still reported.

        .EXAMPLE
            New-ScpDirectory -Session $session -RemotePath '/powerscp-test/incoming/reports' -Force -WhatIf
            Previews creation of a nested directory. Force permits missing parents to be
            created if the operation is executed.

        .OUTPUTS
            System.Boolean

        .LINK
            New-ScpItem

        .LINK
            Test-ScpPath
    #>

    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([bool])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]
        $RemotePath,

        [switch]
        $Force,

        [switch]
        $SuppressOutput
    )

    process
    {
        Assert-ScpSession $Session

        foreach ($path in (Resolve-ScpRemotePath $RemotePath))
        {
            try
            {
                if ($Session.FileExists($path))
                {
                    if (!$Session.GetFileInfo($path).IsDirectory)
                    {
                        throw "Remote path is a file: $path"
                    }

                    if (!$SuppressOutput)
                    {
                        $true
                    }

                    continue
                }

                if ($PSCmdlet.ShouldProcess($path, 'Create remote directory'))
                {
                    if ($Force)
                    {
                        $parent = [WinSCP.RemotePath]::GetDirectoryName($path.TrimEnd('/'))

                        if ($parent -and $parent -ne $path -and !$Session.FileExists($parent))
                        {
                            # Create parents first and suppress their output so only the requested path reports success.
                            New-ScpDirectory -Session $Session -RemotePath $parent -Force -SuppressOutput -ErrorAction Stop
                        }
                    }

                    $Session.CreateDirectory($path)

                    if (!$SuppressOutput)
                    {
                        $true
                    }
                }
            }
            catch
            {
                $PSCmdlet.WriteError($_)
            }
        }
    }
}
