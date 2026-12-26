BeforeDiscovery { Import-Module (Join-Path (Split-Path $PSScriptRoot -Parent) 'PowerScp.psd1') -Force -ErrorAction Stop }
BeforeAll {
    $script:root = Split-Path $PSScriptRoot -Parent
    Import-Module (Join-Path $root 'PowerScp.psd1') -Force -ErrorAction Stop
}
Describe 'Public module contract' {
    It 'imports the manifest and exports only public commands' {
        $manifest = Test-ModuleManifest (Join-Path $root 'PowerScp.psd1') -ErrorAction Stop
        $manifest.Version | Should -Be '1.2.1'
        @(Get-Command -Module PowerScp).Count | Should -Be 31
        Get-Command Assert-ScpSession -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }
    It 'provides a description and example for every exported command and parameter' {
        foreach ($command in (Get-Command -Module PowerScp))
        {
            $help = Get-Help $command.Name -Full
            $help.Synopsis | Should -Not -BeNullOrEmpty -Because "$($command.Name) needs a synopsis"
            $help.Description.Text | Should -Not -BeNullOrEmpty -Because "$($command.Name) needs a description"
            $help.examples.example | Should -Not -BeNullOrEmpty -Because "$($command.Name) needs a usage example"

            $ast = $command.ScriptBlock.Ast

            if ($ast -is [System.Management.Automation.Language.FunctionDefinitionAst])
            {
                $ast = $ast.Body
            }

            foreach ($parameter in $ast.ParamBlock.Parameters)
            {
                $name = $parameter.Name.VariablePath.UserPath
                $entry = @($help.parameters.parameter | Where-Object Name -EQ $name)

                $entry.Count | Should -Be 1 -Because "$($command.Name) must document $name"
                $entry[0].Description.Text | Should -Not -BeNullOrEmpty -Because "$($command.Name) needs help for $name"
            }
        }
    }

    It 'applies all transfer settings simultaneously' {
        $options = New-ScpTransferOptions -Permissions '0755' -SpeedLimit 1024 -FileMask '*.txt' -OverWriteMode Resume -PreserveTimeStamp $false -TransferMode Text
        $options.FilePermissions.Octal | Should -Be '755'
        $options.SpeedLimit | Should -Be 1024
        $options.FileMask | Should -Be '*.txt'
        $options.OverwriteMode.ToString() | Should -Be 'Resume'
        $options.PreserveTimestamp | Should -BeFalse
        $options.TransferMode.ToString() | Should -Be 'Ascii'
    }
    It 'rejects invalid octal permissions and negative speeds' {
        { New-ScpTransferOptions -Permissions 789 } | Should -Throw
        { New-ScpTransferOptions -SpeedLimit -1 } | Should -Throw
    }
    It 'binds and validates a piped session in process' {
        $session = New-Object WinSCP.Session
        try {
            $session | Test-ScpSession | Should -BeFalse
            { $session | Test-ScpPath -RemotePath '/' } | Should -Throw '*not in an open state*'
        } finally { $session.Dispose() }
    }
    It 'normalizes each piped remote path' {
        @('a\b','c\d') | Format-StringPath | Should -Be @('a/b','c/d')
    }
}
Describe 'Connection options' {
    InModuleScope PowerScp {
        It 'preserves protocol, credentials, port defaults and timeout' {
            $cred = [pscredential]::new('alice',(ConvertTo-SecureString 'secret' -AsPlainText -Force))
            $options = New-ScpSessionOptions -RemoteHost example.org -Credentials $cred -Protocol Sftp -SshHostKeyFingerprint @(('a'*43),('b'*43)) -ConnectionTimeOut ([timespan]::FromSeconds(30))
            $options.Protocol.ToString() | Should -Be 'Sftp'
            $options.PortNumber | Should -Be 0
            $options.UserName | Should -Be 'alice'
            $options.SecurePassword.Length | Should -Be 6
            $options.Timeout.TotalSeconds | Should -Be 30
            $options.SshHostKeyFingerprint | Should -Be (('a'*43)+';'+('b'*43))
        }
        It 'honors explicit false security switches' {
            { New-ScpSessionOptions -Protocol Sftp -NoSshKeyCheck:$false } | Should -Throw '*fingerprint*'
            $options = New-ScpSessionOptions -Protocol Sftp -SshHostKeyFingerprint ('a'*43) -NoSshKeyCheck:$false -NoTlsCheck:$false
            $options.GiveUpSecurityAndAcceptAnySshHostKey | Should -BeFalse
            $options.GiveUpSecurityAndAcceptAnyTlsHostCertificate | Should -BeFalse
        }
        It 'sets WebDAV root and TLS options and rejects invalid protocol combinations' {
            $options = New-ScpSessionOptions -Protocol Webdav -WebDavSecure -WebDavRoot '/dav' -TlsHostCertificateFingerprint ((@('aa')*32)-join ':')
            $options.RootPath | Should -Be '/dav'
            $options.WebdavSecure | Should -BeTrue
            $options.TlsHostCertificateFingerprint | Should -Be ((@('aa')*32)-join ':')
            { New-ScpSessionOptions -Protocol S3 -WebDavSecure } | Should -Throw '*WebDAV*'
        }
        It 'allows unencrypted private keys without a passphrase' {
            $keyPath = Join-Path $TestDrive 'key.ppk'
            Set-Content $keyPath 'test key'
            $options = New-ScpSessionOptions -Protocol Sftp -SshHostKeyFingerprint ('a'*43) -SshKeyPath $keyPath
            $options.SshPrivateKeyPath | Should -Be $keyPath
        }
        It 'disposes a failed connection and allows key-only authentication' {
            $fake = [pscustomobject]@{ Disposed=$false; XmlLogPreserve=$false }
            $fake | Add-Member ScriptMethod Open { param($options) throw 'Open failed' }
            $fake | Add-Member ScriptMethod Dispose { $this.Disposed=$true }
            Mock New-ScpSessionObject { $fake }
            { New-ScpSession -RemoteHost example.org -UserName alice -Protocol Sftp -SshHostKeyFingerprint ('a'*43) } | Should -Throw '*Open failed*'
            $fake.Disposed | Should -BeTrue
        }
        It 'applies FTP connection options' {
            $options = New-ScpSessionOptions -RemoteHost example.org -Protocol Ftp -ServerPort 2121 -FtpMode Active -FtpSecure Explicit
            $options.FtpMode.ToString() | Should -Be Active
            $options.FtpSecure.ToString() | Should -Be Explicit
            $options.PortNumber | Should -Be 2121
        }
        It 'uses the requested fingerprint scan settings and disposes its session' {
            $fake = [pscustomobject]@{ Disposed=$false; Scanned=$null }
            $fake | Add-Member ScriptMethod ScanFingerprint { param($options,$algorithm) $this.Scanned=$options; return $algorithm }
            $fake | Add-Member ScriptMethod Dispose { $this.Disposed=$true }
            Mock New-ScpSessionObject { $fake }
            Get-HostFingerPrint -RemoteHost example.org -UserName alice -Password secret -PortNumber 2222 -Protocol Sftp | Should -Be 'SHA-256'
            $fake.Scanned.Password | Should -Be secret
            $fake.Scanned.PortNumber | Should -Be 2222
            $fake.Scanned.Protocol.ToString() | Should -Be Sftp
            $fake.Disposed | Should -BeTrue
        }
    }
}
# WinSCP.Session is sealed and its methods are not virtual. This temporary adapter
# removes only Session type annotations so test doubles can exercise the unchanged
# function bodies. Public type binding is covered above with the real assembly.
Describe 'Transfer and enumeration regressions' {
    BeforeAll {
        . (Join-Path $PSScriptRoot 'Helpers/New-PowerScpTestAdapter.ps1')
        $adapter = New-PowerScpTestAdapter -SourceRoot $root -Destination (Join-Path $TestDrive 'PowerScpHarness') -Name 'PowerScpHarness'
        Import-Module $adapter -Force
        function New-FakeSession {
            $fake = [pscustomobject]@{ Opened=$true; Calls=[collections.generic.list[object]]::new(); Items=@(); Directories=@{}; ListingErrors=@{}; Exists=$true; Fail=$false }
            $fake | Add-Member ScriptMethod FileExists { param($path) $this.Calls.Add(@('Exists',$path)); return $this.Exists }
            $fake | Add-Member ScriptMethod GetFileInfo { param($path) return [pscustomobject]@{IsDirectory=$true;FullName=$path;Name='dir'} }
            $fake | Add-Member ScriptMethod CreateDirectory { param($path) $this.Calls.Add(@('Create',$path)) }
            $fake | Add-Member ScriptMethod PutFiles {
                param($local,$remote,$remove,$options)
                $this.Calls.Add(@('Put',$local,$remote,$remove,$options))
                $result=[pscustomobject]@{Fail=$this.Fail;Checked=$false}
                $result | Add-Member ScriptMethod Check { $this.Checked=$true; if($this.Fail){throw 'Transfer failed'} }
                return $result
            }
            $fake | Add-Member ScriptMethod GetFiles {
                param($remote,$local,$remove,$options)
                return $this.PutFiles($local,$remote,$remove,$options)
            }
            $fake | Add-Member ScriptMethod RemoveFiles {
                param($path) $this.Calls.Add(@('Remove',$path)); return $this.PutFiles('',$path,$false,$null)
            }
            $fake | Add-Member ScriptMethod MoveFile { param($source,$destination) $this.Calls.Add(@('Move',$source,$destination)) }
            $fake | Add-Member ScriptMethod DuplicateFile { param($source,$destination) $this.Calls.Add(@('Copy',$source,$destination)) }
            $fake | Add-Member ScriptMethod ExecuteCommand { param($command) return $this.PutFiles('',$command,$false,$null) }
            $fake | Add-Member ScriptMethod SynchronizeDirectories {
                param($mode,$local,$remote,$remove,$mirror,$criteria,$options)
                $this.Calls.Add(@('Sync',$mode,$local,$remote,$remove,$mirror,$criteria,$options))
                return $this.PutFiles($local,$remote,$remove,$options)
            }
            $fake | Add-Member ScriptMethod CalculateFileChecksum { param($algorithm,$path) $this.Calls.Add(@('Hash',$algorithm,$path)); return 'abc123' }
            $fake | Add-Member ScriptMethod EnumerateRemoteFiles {
                param($path, $filter, $options)

                $this.Calls.Add(@('List', $path, $filter, $options))

                if ($this.ListingErrors.ContainsKey($path))
                {
                    throw $this.ListingErrors[$path]
                }

                if ($this.Directories.Count)
                {
                    if (!$this.Directories.ContainsKey($path))
                    {
                        throw "Unexpected directory listing: $path"
                    }

                    return $this.Directories[$path]
                }

                return $this.Items
            }
            return $fake
        }
    }
    AfterAll { Remove-Module PowerScpHarness }
    BeforeEach {
        $fake=New-FakeSession
        $local=Join-Path $TestDrive 'source[1].txt'
        Set-Content -LiteralPath $local 'contents'
    }
    It 'uploads without TransferFilesOnly and never interprets overwrite mode as removal' {
        $result=Send-ScpItem -Session $fake -LocalPath $local -RemotePath '/upload' -OverWriteMode Resume
        $call=@($fake.Calls | Where-Object { $_[0] -eq 'Put' })[0]
        $call[1] | Should -Be ($local.Replace('[','[[]'))
        $call[2] | Should -Be '/upload/'
        $call[3] | Should -BeFalse
        $call[4].OverwriteMode.ToString() | Should -Be Resume
        $result.Checked | Should -BeTrue
    }
    It 'prepares a common upload destination just once for multiple files' {
        $other = Join-Path $TestDrive 'other.txt'
        Set-Content -LiteralPath $other -Value 'other'

        $results = @(Send-ScpItem -Session $fake -LocalPath @($local, $other) -RemotePath '/upload')

        @($fake.Calls | Where-Object { $_[0] -eq 'Exists' }).Count | Should -Be 1
        @($fake.Calls | Where-Object { $_[0] -eq 'Put' }).Count | Should -Be 2
        $results.Count | Should -Be 2
        $results[0].Checked | Should -BeTrue
        $results[1].Checked | Should -BeTrue
    }

    It 'creates a missing destination only once before uploading the batch' {
        $other = Join-Path $TestDrive 'other.txt'
        Set-Content -LiteralPath $other -Value 'other'

        $fake | Add-Member ScriptMethod FileExists -Force {
            param($path)
            $this.Calls.Add(@('Exists', $path))
            return ($path -eq '/')
        }

        Send-ScpItem -Session $fake -LocalPath @($local, $other) -RemotePath '/upload' | Out-Null

        $creates = @($fake.Calls | Where-Object { $_[0] -eq 'Create' })
        $creates.Count | Should -Be 1
        $creates[0][1] | Should -Be '/upload/'
        @($fake.Calls | Where-Object { $_[0] -eq 'Put' }).Count | Should -Be 2
    }

    It 'does not upload when destination creation was declined' {
        Mock New-ScpDirectory -ModuleName PowerScpHarness { }

        Send-ScpItem -Session $fake -LocalPath $local -RemotePath '/upload' | Out-Null

        Should -Invoke New-ScpDirectory -ModuleName PowerScpHarness -Times 1 -Exactly
        @($fake.Calls | Where-Object { $_[0] -eq 'Put' }).Count | Should -Be 0
    }

    It 'does not reuse upload destination readiness across pipeline sessions' {
        $second = New-FakeSession
        $other = Join-Path $TestDrive 'other.txt'
        Set-Content -LiteralPath $other -Value 'other'

        @($fake, $second) |
            Send-ScpItem -LocalPath @($local, $other) -RemotePath '/upload' |
            Out-Null

        @($fake.Calls | Where-Object { $_[0] -eq 'Exists' }).Count | Should -Be 1
        @($second.Calls | Where-Object { $_[0] -eq 'Exists' }).Count | Should -Be 1
        @($second.Calls | Where-Object { $_[0] -eq 'Put' }).Count | Should -Be 2
    }

    It 'performs no remote reads or writes under WhatIf, even when the directory is missing' {
        $fake.Exists=$false
        Send-ScpItem -Session $fake -LocalPath $local -RemotePath '/missing/' -WhatIf
        $fake.Calls.Count | Should -Be 0
        New-ScpDirectory -Session $fake -RemotePath '/missing' -WhatIf
        @($fake.Calls | Where-Object { $_[0] -eq 'Create' }).Count | Should -Be 0
    }
    It 'checks transfer failures and propagates ErrorAction Stop' {
        $fake.Fail=$true
        { Send-ScpItem -Session $fake -LocalPath $local -RemotePath '/upload' -ErrorAction Stop } | Should -Throw '*Transfer failed*'
    }
    It 'uploads the single file when TransferFilesOnly is specified' {
        Send-ScpItem -Session $fake -LocalPath $local -RemotePath '/upload' -TransferFilesOnly | Out-Null
        @($fake.Calls | Where-Object { $_[0] -eq 'Put' }).Count | Should -Be 1
    }
    It 'rejects flattened duplicate names before a remote mutation' {
        $folder=Join-Path $TestDrive 'tree'
        New-Item -ItemType Directory -Path (Join-Path $folder a),(Join-Path $folder b) -Force | Out-Null
        Set-Content (Join-Path $folder 'a/same.txt') 'a'
        Set-Content (Join-Path $folder 'b/same.txt') 'b'
        { Send-ScpItem -Session $fake -LocalPath $folder -RemotePath '/upload' -TransferFilesOnly } | Should -Throw '*duplicate*'
        $fake.Calls.Count | Should -Be 0
    }
    It 'rejects duplicate names in normal uploads before any remote operation' {
        $folder = Join-Path $TestDrive 'other'
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
        $other = Join-Path $folder 'source[1].txt'
        Set-Content -LiteralPath $other -Value 'other'

        { Send-ScpItem -Session $fake -LocalPath @($local, $other) -RemotePath '/upload' -Remove } |
            Should -Throw '*duplicate*'

        $fake.Calls.Count | Should -Be 0
    }

    It 'rejects overlapping directory sources when source removal is requested' {
        $folder = Join-Path $TestDrive 'tree'
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
        $child = Join-Path $folder 'child.txt'
        Set-Content -LiteralPath $child -Value 'child'

        { Send-ScpItem -Session $fake -LocalPath @($folder, $child) -RemotePath '/upload' -Remove } |
            Should -Throw '*overlapping*'

        $fake.Calls.Count | Should -Be 0
    }

    It 'rejects an empty explicit destination filename instead of uploading under the original name' {
        { Send-ScpItem -Session $fake -LocalPath $local -RemotePath '/upload' -DestinationFileName '' } |
            Should -Throw

        $fake.Calls.Count | Should -Be 0
    }

    It 'rejects an empty explicit download name instead of using the original filename' {
        { Receive-ScpItem -Session $fake -RemotePath '/file.txt' -LocalPath $TestDrive -LiteralPath -DestinationFileName '' } |
            Should -Throw

        $fake.Calls.Count | Should -Be 0
    }

    It 'rejects ambiguous remote paths before touching any item in a batch' {
        { Remove-ScpItem -Session $fake -RemotePath @('/safe.txt', '/data/a\b.txt') -Confirm:$false } |
            Should -Throw '*forward slashes*'
        { Send-ScpItem -Session $fake -LocalPath $local -RemotePath '/data\upload' } |
            Should -Throw '*forward slashes*'
        { Move-ScpItem -Session $fake -RemotePath '/safe.txt' -Destination '/data\upload' } |
            Should -Throw '*forward slashes*'
        { Receive-ScpItem -Session $fake -RemotePath @('/safe.txt', '/data/a\b.txt') -LocalPath $TestDrive -LiteralPath } |
            Should -Throw '*forward slashes*'

        $fake.Calls.Count | Should -Be 0
    }

    It 'allows explicit conversion of legacy remote separators' {
        $path = Format-StringPath 'dir\file.txt'
        Get-ScpItemCheckSum -Session $fake -ItemName $path | Should -Be abc123
        $fake.Calls[0][2] | Should -Be 'dir/file.txt'
    }

    It 'stops failed mutation batches without relying on ErrorAction Stop' -TestCases @(
        @{ Command = 'Send-ScpItem'; Operation = 'Put' }
        @{ Command = 'Receive-ScpItem'; Operation = 'Put' }
        @{ Command = 'Remove-ScpItem'; Operation = 'Remove' }
        @{ Command = 'Invoke-ScpCommand'; Operation = 'Put' }
    ) {
        param($Command, $Operation)

        $other = Join-Path $TestDrive 'second.txt'
        Set-Content -LiteralPath $other -Value 'other'

        # A separate runspace avoids the Pester framework's own try/catch changing
        # PowerShell's statement-terminating error behavior.
        $shell = [powershell]::Create()

        try
        {
            $null = $shell.AddScript({
                param($ModulePath, $Factory, $Command, $Operation, $Local, $Other, $Directory)

                $ErrorActionPreference = 'Continue'
                Import-Module $ModulePath -Force -ErrorAction Stop
                Set-Item Function:New-FakeSession -Value ([scriptblock]::Create($Factory))
                $fake = New-FakeSession
                $fake.Fail = $true

                $results = @(
                    switch ($Command)
                    {
                        'Send-ScpItem' { Send-ScpItem -Session $fake -LocalPath @($Local, $Other) -RemotePath '/upload' }
                        'Receive-ScpItem' { Receive-ScpItem -Session $fake -RemotePath '/first.txt', '/second.txt' -LocalPath $Directory }
                        'Remove-ScpItem' { Remove-ScpItem -Session $fake -RemotePath '/first.txt', '/second.txt' -Confirm:$false }
                        'Invoke-ScpCommand' { Invoke-ScpCommand -Session $fake -Command 'first', 'second' }
                    }
                )

                [pscustomobject]@{
                    Operations = @($fake.Calls | Where-Object { $_[0] -eq $Operation }).Count
                    Results    = $results.Count
                }
            }).AddArgument($adapter).AddArgument(${function:New-FakeSession}.ToString()).AddArgument($Command).AddArgument($Operation).AddArgument($local).AddArgument($other).AddArgument($TestDrive)

            $output = $shell.Invoke()
            $shell.HadErrors | Should -BeTrue
            $shell.Streams.Error[0].Exception.Message | Should -Match 'Transfer failed'
            $output.Count | Should -Be 1
            $output[0].Operations | Should -Be 1
            $output[0].Results | Should -Be 0
        }
        finally
        {
            $shell.Dispose()
        }
    }

    It 'uses the supplied checksum path and algorithm' {
        Get-ScpItemCheckSum -Session $fake -ItemName 'dir/file.txt' -HashAlgorithm sha-256 | Should -Be abc123
        $fake.Calls[0][2] | Should -Be 'dir/file.txt'
    }
    It 'limits actual remote listings and visits nonmatching directories' {
        $fake.Directories = @{
            '/root' = @(
                [pscustomobject]@{ FullName='/root/a.txt'; Name='a.txt'; IsDirectory=$false }
                [pscustomobject]@{ FullName='/root/child'; Name='child'; IsDirectory=$true }
            )
            '/root/child' = @(
                [pscustomobject]@{ FullName='/root/child/b.TXT'; Name='b.TXT'; IsDirectory=$false }
                [pscustomobject]@{ FullName='/root/child/deeper'; Name='deeper'; IsDirectory=$true }
                [pscustomobject]@{ FullName='/root/child/note.md'; Name='note.md'; IsDirectory=$false }
            )
            '/root/child/deeper' = @(
                [pscustomobject]@{ FullName='/root/child/deeper/c.txt'; Name='c.txt'; IsDirectory=$false }
            )
        }

        $names = @(Get-ScpChildItem -Session $fake -RemotePath '/root' -Recurse -Depth 1 -FilesOnly -Filter '*.txt' -Name)
        $names | Should -Be @('a.txt', 'b.TXT')

        $listings = @($fake.Calls | Where-Object { $_[0] -eq 'List' })
        @($listings | ForEach-Object { $_[1] }) | Should -Be @('/root', '/root/child')
        @($listings | ForEach-Object { $_[3].ToString() }) | Should -Be @('MatchDirectories', 'MatchDirectories')
    }

    It 'includes boundary directories without opening them and keeps relative roots working' {
        $fake.Directories = @{
            '.' = @(
                [pscustomobject]@{ FullName='/home/test/child'; Name='child'; IsDirectory=$true }
            )
            '/home/test/child' = @(
                [pscustomobject]@{ FullName='/home/test/child/deeper'; Name='deeper'; IsDirectory=$true }
            )
        }

        Get-ScpChildItem -Session $fake -Recurse -Depth 1 -DirectoriesOnly -Name |
            Should -Be @('child', 'deeper')

        @($fake.Calls | ForEach-Object { $_[1] }) |
            Should -Be @('.', '/home/test/child')
    }

    It 'keeps native enumeration for unlimited recursion including the requested filter' {
        $fake.Items = @(
            [pscustomobject]@{ FullName='/root/a.txt'; Name='a.txt'; IsDirectory=$false }
            [pscustomobject]@{ FullName='/root/child/b.txt'; Name='b.txt'; IsDirectory=$false }
        )

        Get-ScpChildItem -Session $fake -RemotePath '/root' -Recurse -Depth 0 -FilesOnly -Filter '*.txt' -Name |
            Should -Be @('a.txt', 'b.txt')

        $fake.Calls.Count | Should -Be 1
        $fake.Calls[0][2] | Should -Be '*.txt'
        $fake.Calls[0][3].ToString() | Should -Be AllDirectories
    }

    It 'lists nothing from an empty directory without extra remote calls' {
        $fake.Directories = @{ '/empty' = @() }

        @(Get-ScpChildItem -Session $fake -RemotePath '/empty' -Recurse -Depth 1).Count |
            Should -Be 0

        $fake.Calls.Count | Should -Be 1
    }

    It 'warns about a failed child listing but rejects a failed root listing' {
        $constructor = [WinSCP.SessionRemoteException].GetConstructors([Reflection.BindingFlags]'NonPublic,Instance')[0]
        $failure = $constructor.Invoke([object[]]@($null, 'Access denied'))

        $fake.Directories = @{
            '/root' = @(
                [pscustomobject]@{ FullName='/root/private'; Name='private'; IsDirectory=$true }
                [pscustomobject]@{ FullName='/root/public.txt'; Name='public.txt'; IsDirectory=$false }
            )
        }
        $fake.ListingErrors['/root/private'] = $failure

        $output = @(Get-ScpChildItem -Session $fake -RemotePath '/root' -Recurse -Depth 1 -FilesOnly -Name 3>&1)
        $warnings = @($output | Where-Object { $_ -is [System.Management.Automation.WarningRecord] })
        $names = @($output | Where-Object { $_ -is [string] })

        $names | Should -Be 'public.txt'
        $warnings.Count | Should -Be 1
        $warnings[0].ToString() | Should -Match '/root/private'

        $fake.ListingErrors['/root'] = $failure
        { Get-ScpChildItem -Session $fake -RemotePath '/root' -Recurse -Depth 1 } |
            Should -Throw '*Access denied*'
    }

    It 'downloads without removing sources and checks results' {
        $result=Receive-ScpItem -Session $fake -RemotePath '/remote/*.txt' -LocalPath $TestDrive
        $fake.Calls[0][3] | Should -BeFalse
        $result.Checked | Should -BeTrue
    }
    It 'escapes literal deletion paths and checks removal failures' {
        $fake.Fail=$true
        { Remove-ScpItem -Session $fake -RemotePath '/data/[1].txt' -Confirm:$false -ErrorAction Stop } | Should -Throw '*Transfer failed*'
        $fake.Calls[0][1] | Should -Be '/data/[[]1].txt'
    }
    It 'honors WhatIf across every remote mutation wrapper' {
        Receive-ScpItem -Session $fake -RemotePath '/file' -LocalPath $TestDrive -WhatIf
        Remove-ScpItem -Session $fake -RemotePath '/file' -WhatIf
        Move-ScpItem -Session $fake -RemotePath '/file' -Destination '/new' -WhatIf
        Copy-ScpItem -Session $fake -RemotePath '/file' -Destination '/new' -WhatIf
        Invoke-ScpCommand -Session $fake -Command 'echo hello' -WhatIf
        Sync-ScpDirectory -Session $fake -LocalPath $TestDrive -RemotePath '/root' -WhatIf
        $fake.Calls.Count | Should -Be 0
    }
    It 'passes synchronization settings and checks results' {
        $result=Sync-ScpDirectory -Session $fake -LocalPath $TestDrive -RemotePath '/root' -Mode Local -Remove -Mirror
        $fake.Calls[0][1].ToString() | Should -Be Local
        $fake.Calls[0][4] | Should -BeTrue
        $fake.Calls[0][5] | Should -BeTrue
        $result.Checked | Should -BeTrue
        { Sync-ScpDirectory -Session $fake -LocalPath $TestDrive -RemotePath '/root' -Mode Both -Remove } | Should -Throw '*Mode Both*'
    }
    It 'checks remote command failures' {
        $fake.Fail=$true
        { Invoke-ScpCommand -Session $fake -Command 'bad command' } | Should -Throw '*Transfer failed*'
    }
    It 'uses caller-provided transfer options unchanged' {
        $options=New-ScpTransferOptions -SpeedLimit 10
        Send-ScpItem -Session $fake -LocalPath $local -RemotePath '/upload' -TransferOptions $options | Out-Null
        $call=@($fake.Calls | Where-Object { $_[0] -eq 'Put' })[0]
        [object]::ReferenceEquals($call[4],$options) | Should -BeTrue
    }

    It 'removes files by mask only when explicitly requested' {
        Remove-ScpItem -Session $fake -RemotePath '/data/*.tmp' -UseFileMask -Confirm:$false | Out-Null
        $fake.Calls[0][1] | Should -Be '/data/*.tmp'
    }
    It 'uploads with an explicit destination filename and source removal' {
        Send-ScpItem -Session $fake -LocalPath $local -RemotePath '/upload' -DestinationFileName 'renamed.txt' -Remove | Out-Null
        $call=@($fake.Calls | Where-Object { $_[0] -eq 'Put' })[0]
        $call[2] | Should -Be '/upload/renamed.txt'
        $call[3] | Should -BeTrue
        { Send-ScpItem -Session $fake -LocalPath $local -RemotePath '/upload' -DestinationFileName '../bad.txt' } | Should -Throw '*single filename*'
    }
    It 'executes multiple commands and checks each result' {
        @(Invoke-ScpCommand -Session $fake -Command @('first','second')).Count | Should -Be 2
    }

}

