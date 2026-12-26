function Format-StringPath
{
    <#
        .SYNOPSIS
            Explicitly convert backslash separators to forward slashes.

        .DESCRIPTION
            Converts each backslash to a forward slash. Does not resolve filesystem paths,
            validate remote paths or escape wildcard masks. Use only when deliberately converting
            a legacy path; do not apply it to remotely returned names containing literal
            backslashes.

        .PARAMETER Path
            One or more strings to convert. Accepts strings through the pipeline.

        .EXAMPLE
            Format-StringPath 'reports\daily.csv'
            Returns reports/daily.csv.

        .OUTPUTS
            System.String

        .LINK
            ConvertTo-ScpEscapedString
    #>

    [CmdletBinding()]
    [OutputType([string])]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [string[]]
        $Path
    )

    process
    {
        foreach ($item in $Path)
        {
            $item.Replace('\', '/')
        }
    }
}
