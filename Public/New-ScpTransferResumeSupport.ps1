function New-ScpTransferResumeSupport
{
    <#
        .SYNOPSIS
            Configure automatic transfer resume and temporary upload names.

        .DESCRIPTION
            Creates a reusable WinSCP resume configuration without transferring anything. Actual
            support depends on the transfer protocol and server.

        .PARAMETER State
            Default (default), On, Off or Smart. Smart selects resume support based on file size.

        .PARAMETER Threshold
            Minimum size in KB for Smart mode. Supplying a threshold selects Smart mode; an
            explicitly supplied State must be Smart.

        .EXAMPLE
            $resume = New-ScpTransferResumeSupport -State Smart -Threshold 1024
            $options = New-ScpTransferOptions -ResumeSupport $resume
            Prepares transfer settings with Smart resume support for files meeting the 1024 KB
            threshold.

        .OUTPUTS
            WinSCP.TransferResumeSupport

        .LINK
            New-ScpTransferOptions

        .LINK
            https://winscp.net/eng/docs/library_transferresumesupport
    #>

    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Constructs an in-memory options or unopened session object; public mutations implement ShouldProcess.')]
    [CmdletBinding()]
    [OutputType([WinSCP.TransferResumeSupport])]
    param
    (
        [WinSCP.TransferResumeSupportState]
        $State = 'Default',

        [ValidateRange(0, 2147483647)]
        [int]
        $Threshold
    )

    if ($PSBoundParameters.ContainsKey('Threshold') -and $PSBoundParameters.ContainsKey('State') -and $State -ne 'Smart')
    {
        throw 'Threshold can only be combined with State Smart.'
    }

    $resume = New-Object WinSCP.TransferResumeSupport

    $resume.State = $State

    if ($PSBoundParameters.ContainsKey('Threshold'))
    {
        $resume.Threshold = $Threshold
    }

    $resume
}
