function New-ScpEnumerationMatcher
{
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Constructs an in-memory regular expression only.')]
    param
    (
        [string]
        $Filter
    )

    # WinSCP enumeration uses Windows wildcard semantics, not PowerShell wildcards.
    # In particular, brackets are literal and *.* also matches names without dots.
    if (!$Filter -or $Filter -eq '*.*')
    {
        $Filter = '*'
    }

    $pattern = [regex]::Escape($Filter).Replace('\*', '.*').Replace('\?', '.')
    [regex]::new('^' + $pattern + '$', [Text.RegularExpressions.RegexOptions]::IgnoreCase)
}
