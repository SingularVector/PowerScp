function Invoke-ScpCommand
{
    <#
        .SYNOPSIS
            Execute remote shell commands on a server that supports them.

        .DESCRIPTION
            Passes commands directly to WinSCP for execution on a compatible remote shell. This is
            not a local PowerShell pipeline. Do not concatenate untrusted input into shell
            commands. Failure stops subsequent commands in the same invocation. Supports WhatIf
            and Confirm.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER Command
            One or more remote shell command strings, executed in order. Server support is
            required.

        .EXAMPLE
            Invoke-ScpCommand -Session $session -Command 'pwd' -WhatIf
            Previews executing the remote shell command without running it.

        .OUTPUTS
            WinSCP.CommandExecutionResult

        .LINK
            New-ScpSession

        .LINK
            https://winscp.net/eng/docs/library_session_executecommand
    #>

    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([WinSCP.CommandExecutionResult])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]
        $Command
    )

    process
    {
        Assert-ScpSession $Session

        foreach ($item in $Command)
        {
            if ($PSCmdlet.ShouldProcess($item, 'Execute remote command'))
            {
                try
                {
                    $result = $Session.ExecuteCommand($item)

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
