function Start-WinScpConsole
{
    <#
        .SYNOPSIS
            Launch the bundled WinSCP console and wait for it to exit.

        .DESCRIPTION
            Starts the repository WinSCP executable with the console argument on Windows. Does not
            establish or register a PowerScp session. Supports WhatIf and Confirm.

        .EXAMPLE
            Start-WinScpConsole -WhatIf
            Previews starting the bundled console on Windows.

        .OUTPUTS
            None

        .LINK
            New-ScpSession
    #>

    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-ScpPlatform
    $path = Join-Path $script:ModuleRoot 'bin/WinSCP.exe'

    if ($PSCmdlet.ShouldProcess($path, 'Start console'))
    {
        Start-Process -FilePath $path -ArgumentList '/console' -Wait
    }
}
