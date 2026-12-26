function New-ScpItemPermission
{
    <#
        .SYNOPSIS
            Create a reusable Unix permission object.

        .DESCRIPTION
            Builds permission options in memory from octal, decimal, symbolic or individual flag
            values. The flag parameter set starts with zero permissions. Pass the object to
            New-ScpTransferOptions; this command does not change remote file permissions by
            itself.

        .PARAMETER Octal
            Unix permissions in three or four octal digits, such as 640 or 0755.

        .PARAMETER Numeric
            Decimal permission bitmask from 0 to 4095. For example, decimal 420 represents octal
            644.

        .PARAMETER Text
            Symbolic permission string, such as rw-r--r--.

        .PARAMETER UserRead
            Enable read permission for the owner.

        .PARAMETER UserWrite
            Enable write permission for the owner.

        .PARAMETER UserExecute
            Enable execute permission for the owner.

        .PARAMETER GroupRead
            Enable read permission for the group.

        .PARAMETER GroupWrite
            Enable write permission for the group.

        .PARAMETER GroupExecute
            Enable execute permission for the group.

        .PARAMETER OtherRead
            Enable read permission for other users.

        .PARAMETER OtherWrite
            Enable write permission for other users.

        .PARAMETER OtherExecute
            Enable execute permission for other users.

        .PARAMETER SetUid
            Set the set-user-ID permission bit.

        .PARAMETER SetGid
            Set the set-group-ID permission bit.

        .PARAMETER Sticky
            Set the sticky permission bit.

        .EXAMPLE
            $permissions = New-ScpItemPermission -Octal 640
            $options = New-ScpTransferOptions -FilePermissions $permissions
            Builds upload settings with read/write permission for the owner and read permission
            for the group.

        .EXAMPLE
            New-ScpItemPermission -UserRead -UserWrite -GroupRead
            Creates the equivalent permissions through individual switches.

        .OUTPUTS
            WinSCP.FilePermissions

        .LINK
            New-ScpTransferOptions
    #>

    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Constructs an in-memory options or unopened session object; public mutations implement ShouldProcess.')]
    [CmdletBinding(DefaultParameterSetName = 'Octal')]
    [OutputType([WinSCP.FilePermissions])]
    param
    (
        [Parameter(Mandatory, ParameterSetName = 'Octal')]
        [ValidatePattern('^[0-7]{3,4}$')]
        [string]
        $Octal,

        [Parameter(Mandatory, ParameterSetName = 'Numeric')]
        [ValidateRange(0, 4095)]
        [int]
        $Numeric,

        [Parameter(Mandatory, ParameterSetName = 'Text')]
        [ValidateNotNullOrEmpty()]
        [string]
        $Text,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $UserRead,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $UserWrite,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $UserExecute,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $GroupRead,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $GroupWrite,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $GroupExecute,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $OtherRead,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $OtherWrite,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $OtherExecute,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $SetUid,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $SetGid,

        [Parameter(ParameterSetName = 'Flags')]
        [switch]
        $Sticky
    )

    $permissions = New-Object WinSCP.FilePermissions

    if ($PSCmdlet.ParameterSetName -eq 'Flags')
    {
        $permissions.Numeric = 0

        foreach ($key in $PSBoundParameters.Keys)
        {
            if ($key -in @('UserRead', 'UserWrite', 'UserExecute', 'GroupRead', 'GroupWrite', 'GroupExecute', 'OtherRead', 'OtherWrite', 'OtherExecute', 'SetUid', 'SetGid', 'Sticky'))
            {
                $permissions.$key = [bool]$PSBoundParameters[$key]
            }
        }
    }
    else
    {
        # Parameter set names mirror the WinSCP permission properties (Octal, Numeric and Text).
        $permissions.($PSCmdlet.ParameterSetName) = $PSBoundParameters[$PSCmdlet.ParameterSetName]
    }

    $permissions
}
