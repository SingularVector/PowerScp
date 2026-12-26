function Close-ScpSession
{
    <#
        .SYNOPSIS
            Close a connection without disposing its session object.

        .DESCRIPTION
            Closes the connection. If the supplied object is registered, it remains in the
            module registry. The object can later be reopened through its Open method with
            connection options. Use Remove-ScpSession to dispose it permanently. Supports
            WhatIf and Confirm.

        .PARAMETER Session
            WinSCP session to close. Accepts sessions through the pipeline.

        .EXAMPLE
            Close-ScpSession -Session $session
            Closes the connection while retaining the session object.

        .OUTPUTS
            None

        .LINK
            Remove-ScpSession

        .LINK
            Get-ScpSession
    #>

    [CmdletBinding(SupportsShouldProcess)]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session
    )

    process
    {
        if ($PSCmdlet.ShouldProcess('WinSCP session', 'Close connection'))
        {
            $Session.Close()
        }
    }
}
