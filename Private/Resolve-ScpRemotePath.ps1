function Resolve-ScpRemotePath
{
    param
    (
        [string[]]
        $Path
    )

    if (!$Path)
    {
        throw 'At least one remote path is required.'
    }

    # Validate all inputs before returning any path to a caller that changes remote files.
    foreach ($item in $Path)
    {
        if ([string]::IsNullOrWhiteSpace($item) -or $item.IndexOf([char]0) -ge 0)
        {
            throw 'Remote paths must not be empty or contain a NUL character.'
        }

        # A backslash can be a literal filename character on a remote server.
        # Do not silently reinterpret it as a directory separator.
        if ($item.Contains('\'))
        {
            throw 'Remote paths must use forward slashes. Use Format-StringPath explicitly to convert legacy paths.'
        }
    }

    $Path
}
