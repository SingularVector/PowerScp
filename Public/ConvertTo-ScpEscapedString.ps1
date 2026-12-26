function ConvertTo-ScpEscapedString
{
    <#
        .SYNOPSIS
            Escape literal filenames for use in WinSCP file masks.

        .DESCRIPTION
            Uses WinSCP file-mask escaping rather than PowerShell wildcard escaping. This is not
            an operation-mask or shell-argument escaping function. Commands such as
            Receive-ScpItem -LiteralPath and default Remove-ScpItem already escape their inputs;
            do not escape those paths twice.

        .PARAMETER Path
            One or more literal path strings, including wildcard characters. Accepts pipeline
            input.

        .EXAMPLE
            ConvertTo-ScpEscapedString '/incoming/report[1].csv'
            Returns an escaped WinSCP file mask for the literal bracket filename.

        .OUTPUTS
            System.String

        .LINK
            Format-StringPath

        .LINK
            Receive-ScpItem

        .LINK
            https://winscp.net/eng/docs/library_remotepath_escapefilemask
    #>

    [CmdletBinding()]
    [OutputType([string])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [AllowEmptyString()]
        [string[]]
        $Path
    )

    process
    {
        foreach ($item in $Path)
        {
            [WinSCP.RemotePath]::EscapeFileMask($item)
        }
    }
}
