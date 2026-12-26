function Set-ScpContent
{
    <#
        .SYNOPSIS
            Replace remote file content with text.

        .DESCRIPTION
            Writes text through a temporary local file and ordinary file transfer, including on
            protocols that do not support streaming. The parent directory must exist. Overwrites
            the target file; does not add a newline or automatically emit a byte order mark. The
            temporary file is cleaned up even after transfer failure. Supports WhatIf and Confirm.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER RemotePath
            Literal remote file path. Use forward slashes; directory destinations are rejected.

        .PARAMETER Value
            Replacement text. An empty string writes an empty file.

        .PARAMETER Encoding
            A .NET text encoding name, default utf-8.

        .PARAMETER TransferOptions
            Requires Binary transfer mode, Overwrite mode and no FileMask. These constraints avoid
            text conversion and accidental filtering.

        .EXAMPLE
            Set-ScpContent -Session $session -RemotePath '/powerscp-test/settings.json' -Value $json -WhatIf
            Previews replacing the test file with the supplied JSON text.

        .OUTPUTS
            WinSCP.TransferOperationResult

        .LINK
            Get-ScpContent

        .LINK
            New-ScpItem
    #>

    [CmdletBinding(SupportsShouldProcess)]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $RemotePath,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]
        $Value,

        [string]
        $Encoding = 'utf-8',

        [WinSCP.TransferOptions]
        $TransferOptions = (New-ScpTransferOptions)
    )

    process
    {
        Assert-ScpSession $Session
        $RemotePath = Resolve-ScpRemotePath $RemotePath
        $options = Resolve-ScpContentTransferOption $TransferOptions

        # GetBytes encodes content without automatically prepending an encoding BOM.
        $bytes = [Text.Encoding]::GetEncoding($Encoding).GetBytes($Value)

        if ($PSCmdlet.ShouldProcess($RemotePath, 'Replace remote file content'))
        {
            try
            {
                Write-ScpByte -Session $Session -RemotePath $RemotePath -Bytes $bytes -TransferOptions $options
            }
            catch
            {
                $PSCmdlet.ThrowTerminatingError($_)
            }
        }
    }
}
