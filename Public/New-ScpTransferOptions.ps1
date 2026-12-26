function New-ScpTransferOptions
{
    <#
        .SYNOPSIS
            Construct reusable WinSCP transfer settings.

        .DESCRIPTION
            Creates an options object without transferring files. Use the same object with upload,
            download, comparison or synchronization commands where supported. The server and
            protocol determine which options are available.

        .PARAMETER SpeedLimit
            Maximum transfer speed in KB/s. Zero (default) means unlimited.

        .PARAMETER FileMask
            WinSCP transfer file mask used to include or exclude files. This is separate from the
            source path.

        .PARAMETER Permissions
            Unix octal upload permissions, such as 644, 755 or 0755. Requires server support.

        .PARAMETER OverWriteMode
            Overwrite (default) replaces existing files. Resume continues a smaller partial file;
            Append adds to an existing file. Resume and Append require protocol support.

        .PARAMETER PreserveTimeStamp
            Preserve the source modification time on the destination where supported. Defaults to
            true.

        .PARAMETER TransferMode
            Binary (default) preserves bytes. Ascii performs text conversion; Text is an alias for
            Ascii. Automatic selects a mode based on the file extension.

        .PARAMETER RawSettings
            Hashtable of advanced WinSCP raw transfer settings.

        .PARAMETER FilePermissions
            WinSCP.FilePermissions object from New-ScpItemPermission. Cannot be combined with
            Permissions.

        .PARAMETER ResumeSupport
            WinSCP.TransferResumeSupport object from New-ScpTransferResumeSupport.

        .EXAMPLE
            $options = New-ScpTransferOptions -TransferMode Binary -Permissions 640 -SpeedLimit 1024
            Send-ScpItem -Session $session -LocalPath './report.csv' -RemotePath '/powerscp-test' -TransferOptions $options -WhatIf
            Builds reusable binary transfer options with a speed cap and upload permissions, then
            previews an upload.

        .OUTPUTS
            WinSCP.TransferOptions

        .LINK
            New-ScpItemPermission

        .LINK
            New-ScpTransferResumeSupport

        .LINK
            https://winscp.net/eng/docs/library_transferoptions
    #>

    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Constructs an in-memory options or unopened session object; public mutations implement ShouldProcess.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', '', Justification = 'Established public API mirrors the WinSCP SessionOptions and TransferOptions type names.')]
    [CmdletBinding()]
    [OutputType([WinSCP.TransferOptions])]
    param
    (
        [ValidateRange(0, 2147483647)]
        [int]
        $SpeedLimit = 0,

        [string]
        $FileMask,

        [ValidatePattern('^[0-7]{3,4}$')]
        [string]
        $Permissions,

        [ValidateSet('Overwrite', 'Resume', 'Append')]
        [string]
        $OverWriteMode = 'Overwrite',

        [bool]
        $PreserveTimeStamp = $true,

        [ValidateSet('Automatic', 'Binary', 'Ascii', 'Text')]
        [string]
        $TransferMode = 'Binary',

        [hashtable]
        $RawSettings,

        [WinSCP.FilePermissions]
        $FilePermissions,

        [WinSCP.TransferResumeSupport]
        $ResumeSupport
    )

    if ($FilePermissions -and $PSBoundParameters.ContainsKey('Permissions'))
    {
        throw 'Use Permissions or FilePermissions, not both.'
    }

    $options = New-Object WinSCP.TransferOptions

    $options.SpeedLimit = $SpeedLimit
    $options.FileMask = $FileMask
    $options.OverwriteMode = $OverWriteMode
    $options.PreserveTimestamp = $PreserveTimeStamp

    # Text is a legacy PowerScp value; WinSCP calls the equivalent mode Ascii.
    if ($TransferMode -eq 'Text')
    {
        $TransferMode = 'Ascii'
    }

    $options.TransferMode = $TransferMode

    if ($PSBoundParameters.ContainsKey('Permissions'))
    {
        $options.FilePermissions = New-Object WinSCP.FilePermissions
        $options.FilePermissions.Octal = $Permissions
    }

    if ($FilePermissions)
    {
        $options.FilePermissions = $FilePermissions
    }

    if ($ResumeSupport)
    {
        $options.ResumeSupport = $ResumeSupport
    }

    foreach ($key in $RawSettings.Keys)
    {
        $options.AddRawSettings([string]$key, [string]$RawSettings[$key])
    }

    $options
}
