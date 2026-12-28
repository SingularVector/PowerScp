function Initialize-ScpProtocolConfiguration
{
    param
    (
        [WinSCP.SessionOptions]
        $Options,

        [System.Collections.IDictionary]
        $Parameters,

        [WinSCP.FtpMode]
        $FtpMode,

        [WinSCP.FtpSecure]
        $FtpSecure
    )

    if (($Parameters.ContainsKey('FtpMode') -or $Parameters.ContainsKey('FtpSecure')) -and $options.Protocol -ne 'Ftp')
    {
        throw 'FtpMode and FtpSecure require Protocol Ftp.'
    }

    # A parsed FTPS URL can already define its security mode. Only override it
    # when the caller supplied a setting or no URL was parsed.
    if ($options.Protocol -eq 'Ftp')
    {
        if (!$Parameters.SessionUrl -or $Parameters.ContainsKey('FtpMode'))
        {
            $options.FtpMode = $FtpMode
        }

        if (!$Parameters.SessionUrl -or $Parameters.ContainsKey('FtpSecure'))
        {
            $options.FtpSecure = $FtpSecure
        }
    }

    if ($Parameters.WebDavSecure -and $options.Protocol -ne 'Webdav')
    {
        throw 'WebDavSecure requires Protocol Webdav.'
    }

    if (($Parameters.WebDavRoot -or $Parameters.ContainsKey('Secure')) -and $options.Protocol -notin @('Webdav', 'S3'))
    {
        throw 'RootPath and Secure require Protocol Webdav or S3.'
    }

    if ($Parameters.ContainsKey('Secure'))
    {
        $options.Secure = $Parameters.Secure
    }
    elseif ($Parameters.ContainsKey('WebDavSecure'))
    {
        $options.Secure = [bool]$Parameters.WebDavSecure
    }
    elseif ($options.Protocol -eq 'S3' -and (!$Parameters.SessionUrl -or $Parameters.ContainsKey('Protocol')))
    {
        $options.Secure = $true
    }

    if ($Parameters.WebDavSecure -and $Parameters.ContainsKey('Secure') -and !$Parameters.Secure)
    {
        throw 'WebDavSecure conflicts with Secure false.'
    }

    if ($Parameters.WebDavRoot)
    {
        $options.RootPath = Resolve-ScpRemotePath $Parameters.WebDavRoot
    }
}
