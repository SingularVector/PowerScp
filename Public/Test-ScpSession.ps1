function Test-ScpSession
{
    <#
        .SYNOPSIS
            Check whether a session is open.

        .DESCRIPTION
            Returns the state of the supplied WinSCP object. This checks the Opened property, not
            the current network reachability of the remote server.

        .PARAMETER Session
            WinSCP session object to inspect. Accepts pipeline input; a null reference returns
            false.

        .EXAMPLE
            Get-ScpSession -Name archive | Test-ScpSession
            Returns true if that registered session is open.

        .OUTPUTS
            System.Boolean

        .LINK
            Get-ScpSession

        .LINK
            Close-ScpSession
    #>

    [CmdletBinding()]
    [OutputType([bool])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [AllowNull()]
        [WinSCP.Session]
        $Session
    )

    process
    {
        $null -ne $Session -and $Session.Opened
    }
}
