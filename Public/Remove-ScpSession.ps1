function Remove-ScpSession
{
    <#
        .SYNOPSIS
            Dispose a WinSCP session and remove its registration.

        .DESCRIPTION
            Releases resources and removes entries referencing this object from the session
            registry. A disposed session cannot be reused. Supports WhatIf and Confirm.

        .PARAMETER Session
            WinSCP session to dispose. Accepts sessions through the pipeline.

        .EXAMPLE
            Remove-ScpSession -Session $session
            Disposes the session after completing file operations.

        .OUTPUTS
            System.Boolean

        .LINK
            Close-ScpSession

        .LINK
            New-ScpSession
    #>

    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([bool])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session
    )

    process
    {
        if ($PSCmdlet.ShouldProcess('WinSCP session', 'Dispose'))
        {
            $Session.Dispose()

            # Snapshot keys before removing entries; match the object rather than its assigned name.
            foreach ($key in @($script:ScpSessions.Keys))
            {
                if ([object]::ReferenceEquals($script:ScpSessions[$key], $Session))
                {
                    $script:ScpSessions.Remove($key)
                }
            }

            $true
        }
    }
}
