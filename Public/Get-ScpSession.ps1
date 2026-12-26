function Get-ScpSession
{
    <#
        .SYNOPSIS
            Retrieve sessions registered by the module.

        .DESCRIPTION
            Returns both open and closed registered sessions by default. Names are unique within
            the current module instance. A missing requested name raises an error.

        .PARAMETER Name
            Name assigned by New-ScpSession. Omit it to retrieve all tracked sessions.

        .PARAMETER OpenedOnly
            Return only sessions whose Opened property is true.

        .EXAMPLE
            Get-ScpSession -OpenedOnly
            Lists open registered sessions.

        .EXAMPLE
            Get-ScpSession -Name archive
            Retrieves the session named archive.

        .OUTPUTS
            WinSCP.Session

        .LINK
            New-ScpSession

        .LINK
            Test-ScpSession
    #>

    [CmdletBinding()]
    [OutputType([WinSCP.Session])]
    param
    (
        [string]
        $Name,

        [switch]
        $OpenedOnly
    )

    if ($Name)
    {
        if (!$script:ScpSessions.ContainsKey($Name))
        {
            throw "No session named '$Name' exists in this module instance."
        }

        $sessions = @($script:ScpSessions[$Name])
    }
    else
    {
        $sessions = @($script:ScpSessions.Values)
    }

    foreach ($session in $sessions)
    {
        if (!$OpenedOnly -or $session.Opened)
        {
            $session
        }
    }
}
