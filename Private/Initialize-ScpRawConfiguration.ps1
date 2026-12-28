function Initialize-ScpRawConfiguration
{
    param
    (
        [WinSCP.SessionOptions]
        $Options,

        [System.Collections.IDictionary]
        $Parameters
    )

    # Copy raw settings before applying named S3 options, which take precedence.
    $settings = @{}
    $S3CredentialsFromEnvironment = $Parameters.S3CredentialsFromEnvironment

    foreach ($key in $Parameters.RawSettings.Keys)
    {
        $settings[$key] = [string]$Parameters.RawSettings[$key]
    }

    $s3Parameters = @('S3Bucket', 'S3Region', 'S3SessionToken', 'S3UrlStyle', 'S3CredentialsFromEnvironment', 'S3Profile')

    if ($options.Protocol -ne 'S3')
    {
        foreach ($parameter in $s3Parameters)
        {
            if ($Parameters.ContainsKey($parameter))
            {
                throw 'S3 settings require Protocol S3.'
            }
        }
    }

    if ($Parameters.S3Bucket)
    {
        if ($Parameters.S3Bucket -match '[/\\]')
        {
            throw 'S3Bucket must be a bucket name, without a path.'
        }

        if ($Parameters.WebDavRoot)
        {
            throw 'Use S3Bucket or RootPath, not both.'
        }

        $options.RootPath = '/' + $Parameters.S3Bucket
    }

    if ($Parameters.S3Region)
    {
        $settings['S3DefaultRegion'] = $Parameters.S3Region
    }

    if ($Parameters.S3UrlStyle)
    {
        # WinSCP expects the URL style as a numeric string: 1 for path, 0 for virtual host.
        $settings['S3UrlStyle'] = [string][int]($Parameters.S3UrlStyle -eq 'Path')
    }

    if ($Parameters.S3Profile)
    {
        if ($Parameters.ContainsKey('S3CredentialsFromEnvironment') -and !$S3CredentialsFromEnvironment)
        {
            throw 'S3Profile requires environment credential lookup.'
        }

        $S3CredentialsFromEnvironment = $true
        $settings['S3Profile'] = $Parameters.S3Profile
    }

    if ($S3CredentialsFromEnvironment -and ($Parameters.Credentials -or $options.UserName -or $options.Password))
    {
        throw 'Use AWS environment/profile credentials or explicit access keys, not both.'
    }

    if ($Parameters.ContainsKey('S3CredentialsFromEnvironment') -or $Parameters.S3Profile)
    {
        $settings['S3CredentialsEnv'] = [string][int][bool]$S3CredentialsFromEnvironment
    }

    if ($Parameters.S3SessionToken)
    {
        # WinSCP raw settings require a string. Clear the temporary plaintext copy afterwards.
        $token = [System.Net.NetworkCredential]::new('', $Parameters.S3SessionToken).Password

        try
        {
            $options.AddRawSettings('S3SessionToken', $token)
        }
        finally
        {
            $token = $null
        }

        $settings.Remove('S3SessionToken')
    }

    foreach ($key in $settings.Keys)
    {
        $options.AddRawSettings([string]$key, $settings[$key])
    }
}
