function Get-ScpBoundedRemoteItem
{
    param
    (
        [WinSCP.Session]
        $Session,

        [string]
        $Path,

        [int]
        $RemainingDepth,

        [regex]
        $Matcher,

        [switch]
        $Nested
    )

    try
    {
        # Request all immediate entries once; even nonmatching directories may
        # contain matching files. WinSCP excludes . and .. from this enumeration.
        $items = @($Session.EnumerateRemoteFiles($Path, '*', [WinSCP.EnumerationOptions]::MatchDirectories))
    }
    catch
    {
        # The native recursive enumerator skips inaccessible child directories.
        # Maintain that behavior, but make an incomplete traversal visible.
        $failure = $_.Exception

        while ($failure -and $failure -isnot [WinSCP.SessionRemoteException])
        {
            $failure = $failure.InnerException
        }

        if ($Nested -and $failure)
        {
            Write-Warning "Could not enumerate remote directory '$Path': $_"
            return
        }

        throw
    }

    foreach ($item in $items)
    {
        if ($Matcher.IsMatch($item.Name))
        {
            $item
        }

        if ($item.IsDirectory -and $RemainingDepth -gt 0)
        {
            Get-ScpBoundedRemoteItem -Session $Session -Path $item.FullName -RemainingDepth ($RemainingDepth - 1) -Matcher $Matcher -Nested
        }
    }
}
