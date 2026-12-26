function Initialize-ScpAuthentication
{
    param
    (
        [WinSCP.SessionOptions]
        $Options,

        [System.Collections.IDictionary]
        $Parameters
    )

    # Preserve credentials parsed from SessionUrl unless a caller supplied replacements.
    if ($Parameters.Credentials)
    {
        $options.UserName = $Parameters.Credentials.UserName
        $options.SecurePassword = $Parameters.Credentials.Password
    }
    else
    {
        if (!$Parameters.SessionUrl -or $Parameters.ContainsKey('UserName'))
        {
            $options.UserName = [string]$Parameters.UserName
        }

        if ($Parameters.ContainsKey('UserPassword'))
        {
            $options.Password = $Parameters.UserPassword
        }
    }

    if ($Parameters.ContainsKey('SshHostKeyPolicy'))
    {
        $options.SshHostKeyPolicy = $Parameters.SshHostKeyPolicy
    }

    if ($Parameters.NoSshKeyCheck)
    {
        if ($Parameters.ContainsKey('SshHostKeyPolicy') -and $Parameters.SshHostKeyPolicy -ne 'GiveUpSecurityAndAcceptAny')
        {
            throw 'NoSshKeyCheck conflicts with SshHostKeyPolicy.'
        }

        $options.SshHostKeyPolicy = 'GiveUpSecurityAndAcceptAny'
    }
    elseif ($Parameters.ContainsKey('NoSshKeyCheck'))
    {
        if ($Parameters.ContainsKey('SshHostKeyPolicy'))
        {
            if ($Parameters.SshHostKeyPolicy -eq 'GiveUpSecurityAndAcceptAny')
            {
                throw 'NoSshKeyCheck false conflicts with SshHostKeyPolicy.'
            }
        }
        else
        {
            # Explicit false disables the legacy bypass without overriding an explicit safe policy.
            $options.SshHostKeyPolicy = 'Check'
        }
    }

    # Check whether the switch was bound so an explicit false value is applied too.
    if ($Parameters.ContainsKey('NoTlsCheck'))
    {
        $options.GiveUpSecurityAndAcceptAnyTlsHostCertificate = [bool]$Parameters.NoTlsCheck
    }

    if ($Parameters.SshHostKeyFingerprint)
    {
        $options.SshHostKeyFingerprint = $Parameters.SshHostKeyFingerprint -join ';'
    }

    if (!$Parameters.Scan -and $options.Protocol -in @('Scp', 'Sftp') -and $options.SshHostKeyPolicy -eq 'Check' -and !$options.SshHostKeyFingerprint)
    {
        throw 'Specify SshHostKeyFingerprint or choose an explicit SshHostKeyPolicy.'
    }

    if ($Parameters.SshKeyPath)
    {
        $options.SshPrivateKeyPath = (Resolve-Path -LiteralPath $Parameters.SshKeyPath -ErrorAction Stop).ProviderPath
    }

    if ($Parameters.TlsClientCertificatePath)
    {
        $options.TlsClientCertificatePath = (Resolve-Path -LiteralPath $Parameters.TlsClientCertificatePath -ErrorAction Stop).ProviderPath
    }

    # WinSCP uses the same passphrase property for SSH private keys and TLS client certificates.
    if (($Parameters.SshKeyPassword -or $Parameters.SecurePrivateKeyPassphrase) -and
        !$options.SshPrivateKeyPath -and !$options.TlsClientCertificatePath)
    {
        throw 'A supplied passphrase requires SshKeyPath or TlsClientCertificatePath.'
    }

    if ($Parameters.SshKeyPassword)
    {
        $options.PrivateKeyPassphrase = $Parameters.SshKeyPassword
    }

    if ($Parameters.SecurePrivateKeyPassphrase)
    {
        $options.SecurePrivateKeyPassphrase = $Parameters.SecurePrivateKeyPassphrase
    }

    if ($Parameters.TlsHostCertificateFingerprint)
    {
        $options.TlsHostCertificateFingerprint = $Parameters.TlsHostCertificateFingerprint
    }
}
