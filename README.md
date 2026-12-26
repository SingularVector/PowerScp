# PowerScp

[![CI](https://github.com/SingularVector/PowerScp/actions/workflows/test.yml/badge.svg)](https://github.com/SingularVector/PowerScp/actions/workflows/test.yml)
[![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%20%7C%207-5391FE?logo=powershell)](https://github.com/PowerShell/PowerShell)
[![WinSCP](https://img.shields.io/badge/WinSCP-integrated-2E7D32)](https://winscp.net/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)

PowerScp is a PowerShell module for moving files reliably between local and remote systems. It uses [WinSCP](https://winscp.net/) to handle SFTP, SCP, FTP, FTPS, WebDAV, WebDAVS and S3 connections.

Use it for scheduled report uploads, remote file inventories and synchronisation,
with explicit session settings and cleanup. SSH host fingerprints must be verified
before connecting.

| Runtime | Platform | Project checks |
| --- | --- | --- |
| Windows PowerShell 5.1 or PowerShell 7 | Live transfers require Windows; offline wrapper tests can run on Linux/macOS | [Windows CI](https://github.com/SingularVector/PowerScp/actions/workflows/test.yml); [test scope and live-test setup](docs/TESTING.md) |

## Preview an SFTP upload

From the repository root, use an existing report, your server's verified fingerprint
and an account authorised for the destination. This example opens a real connection
but previews the upload with `-WhatIf`:

```powershell
Import-Module ./PowerScp.psd1

$connection =
@{
    RemoteHost           = 'sftp.example.org'
    Protocol             = 'Sftp'
    Credentials          = (Get-Credential)
    SshHostKeyFingerprint = '<verified SSH host fingerprint>'
}

$session = New-ScpSession @connection

try
{
    Send-ScpItem -Session $session -LocalPath './report.csv' -RemotePath '/incoming' -WhatIf
}
finally
{
    Remove-ScpSession -Session $session
}
```

The preview reports the proposed transfer; it does not upload the report. Remove
`-WhatIf` only after reviewing the source and destination. Offline tests check
wrapper behaviour, while a real server is needed to validate transfer protocols.

## What you need

PowerScp supports Windows PowerShell 5.1 and PowerShell 7 on Windows. WinSCP still needs Windows to open connections and transfer files, even if you use PowerShell 7. You can import the module, create transfer options and run the offline tests on macOS or Linux.

WinSCP 6.5.7 is included in the repository. The module loads the .NET Framework assembly in Windows PowerShell and the .NET Standard assembly in PowerShell 7. There is no separate WinSCP installation step when using this checkout.

If you update WinSCP yourself, keep the executable and both assemblies on the same version, then restart PowerShell. The [WinSCP installation documentation](https://winscp.net/eng/docs/library_install) explains the two assembly builds. Details about the bundled files and their licenses are in [bin/README.md](bin/README.md).

## Documentation map

- [CHANGELOG.md](./CHANGELOG.md)
- [docs/TESTING.md](./docs/TESTING.md)
- [docs/REVIEW.md](./docs/REVIEW.md)
- [bin/README.md](./bin/README.md)

## Help wanted

PowerScp is a practical project and there is room for useful contributions. If you have experience with PowerShell automation, SFTP or other transfer workflows, or test automation around remote systems, I would welcome help with:

- improving documentation and examples
- testing transfer scenarios on different platforms and protocols
- validating edge cases around connection handling and file synchronization
- reviewing edge conditions and reliability improvements

If you are interested in helping, please open an issue or start a discussion with a short description of the scenario you want to test or improve.

## At a glance

| Focus area | What it covers |
| --- | --- |
| Connection handling | SFTP, SCP, FTP, FTPS, WebDAV, WebDAVS and S3 sessions |
| File operations | upload, download, rename, copy, move and delete |
| Remote discovery | directory listings, metadata checks and path validation |
| Synchronization | compare and sync local/remote folders |
| Operational safety | explicit session cleanup, fingerprints, and secure defaults |

## Getting started

Import the module from the project folder:

```powershell
Import-Module ./PowerScp.psd1
```

To connect to an SFTP server, you will need your credentials and the server's SSH host key fingerprint. Ask the server administrator for the fingerprint and verify it before using it in your script.

This example lists remote files, previews an upload, uploads a report and downloads CSV files. Replace the server address, fingerprint and paths with your own values. The local `downloads` folder must already exist.

```powershell
$credential = Get-Credential
$verifiedFingerprint = 'ssh-ed25519 255 <your verified SHA-256 fingerprint>'

$session = New-ScpSession -RemoteHost 'sftp.example.org' -Protocol Sftp `
    -Credentials $credential -SshHostKeyFingerprint $verifiedFingerprint

try
{
    Get-ScpChildItem -Session $session -RemotePath '/incoming' -Recurse -FilesOnly

    Send-ScpItem -Session $session -LocalPath './report.csv' -RemotePath '/incoming' -WhatIf
    Send-ScpItem -Session $session -LocalPath './report.csv' -RemotePath '/incoming'

    Receive-ScpItem -Session $session -RemotePath '/outgoing/*.csv' -LocalPath './downloads'
}
finally
{
    Remove-ScpSession -Session $session
}
```

Closing the session in a `finally` block releases its resources even when an operation fails. A session that has been removed cannot be opened again; create a new one when you need to reconnect.

## Working with files

`Send-ScpItem` takes local file or directory paths and uploads them to a remote directory. It checks or creates the destination directory and any missing parents once per approved upload batch and session. If the destination disappears during the batch, a failed transfer is reported rather than rechecking the directory before every file. Local paths are treated literally, so a filename containing brackets is handled as a filename rather than a wildcard pattern.

Uploading a directory keeps its folder structure. If you use `-TransferFilesOnly`, the module collects files from the entire directory tree and puts them directly into the destination directory. All upload modes reject duplicate destination names in the supplied source set before uploading, including names that differ only by case. Flattening does not include hidden files by default. With `-Remove`, overlapping local directory sources and their descendants are rejected before transfer.

`Receive-ScpItem` downloads files into an existing local directory. Its remote paths can use WinSCP file masks, such as `/outgoing/*.csv`. Add `-LiteralPath` when a filename contains mask characters. To rename one file during transfer, use `-DestinationFileName`; downloads also require `-LiteralPath` for this option, a remote file source and a valid Windows destination filename.

Uploads and downloads keep the source files by default. Use `-Remove` when you deliberately want to delete each source after a successful transfer.

Commands that change files or directories support `-WhatIf` and `-Confirm`. For uploads, `-WhatIf` also prevents the destination directory from being created. Failed transfers, remote command executions and file removals terminate their command invocation, including multi-item requests. Previously completed operations are not rolled back; use `try`/`catch` to handle the failure explicitly.

### Transfer options

You can reuse the same transfer options across several uploads or downloads:

```powershell
$options = New-ScpTransferOptions -TransferMode Binary -Permissions 644 -SpeedLimit 1024

Send-ScpItem -Session $session -LocalPath './data' -RemotePath '/data' `
    -TransferOptions $options
```

`Permissions` uses Unix octal notation, such as `644` or `755`. `SpeedLimit` is measured in KB/s; zero leaves the transfer speed unlimited. Permissions and other options depend on what the server and protocol support.

### Directory listings

Use `Get-ScpChildItem` to list a directory. Add `-Recurse` to include its subdirectories and `-FilesOnly` to leave directories out of the results.

With `-Recurse`, `-Depth 1` lists the starting directory and its immediate subdirectories, without opening deeper directories. Directory entries at the depth boundary can still appear in the results. A depth of zero means no limit and delegates recursion to WinSCP. Bounded traversal uses the same Windows wildcard matching as WinSCP, including literal brackets, and warns when a child directory cannot be read. An unreadable starting directory reports an error.

Use `-DirectoriesOnly` to list directories or `-Name` to return names instead of file objects. With no remote path, listings start at the session's current directory.

`Get-ScpItem` keeps its original behavior of listing remote items. Add `-LiteralPath` to retrieve metadata for a specific file or directory. Use `Receive-ScpItem` when you want to download them.

### Synchronization

Use `Sync-ScpDirectory` to keep a local and remote directory in sync:

```powershell
Sync-ScpDirectory -Session $session -LocalPath './data' -RemotePath '/data' `
    -Mode Remote -WhatIf
```

For a list of the changes before you transfer anything, run `Compare-ScpDirectory` with the same paths and options. It reads the directory contents and returns WinSCP comparison objects. `-WhatIf` on synchronization only describes the requested operation.

`Remote` uploads local changes, `Local` downloads remote changes, and `Both` works in both directions. Deleting files requires `-Remove`. The `Remove` and `Mirror` options cannot be used with `Both`.

## Connection settings

`New-ScpSession` accepts either a credential object or a username and password. You can also supply an SSH private key with `-SshKeyPath` and, for an encrypted key, its passphrase with `-SshKeyPassword`. An unencrypted key does not need a passphrase. Prefer `-SecurePrivateKeyPassphrase` for new scripts. Both passphrase representations require an SSH private key or TLS client certificate and cannot be combined with `-NoSSHKeyPassword`.

SCP remains the default protocol for compatibility with older scripts. Specify `-Protocol Sftp` for SFTP connections. If you leave the port unspecified, WinSCP chooses the protocol's default port.

`Get-HostFingerPrint` can scan SSH host key fingerprints and TLS certificate fingerprints. For a TLS scan, supply the appropriate FTPS or secure WebDAV settings. Verify a scanned fingerprint independently before trusting it. `-TlsHostCertificateFingerprint` lets you supply a trusted TLS certificate fingerprint when opening a connection.

`-NoSshKeyCheck` and `-NoTlsCheck` disable the corresponding identity checks. Passing either switch as `$false` keeps verification enabled. An explicitly selected `SshHostKeyPolicy AcceptNew` is compatible with `-NoSshKeyCheck:$false`; combining that false switch with an explicit policy that accepts any host key is rejected.

For settings that do not have a dedicated parameter, including additional S3 configuration, use `-RawSettings` with a hashtable of [WinSCP raw settings](https://winscp.net/eng/docs/rawsettings).

### Reusing connection settings

You can prepare connection settings without opening a session, then use them to connect:

```powershell
$options = New-ScpSessionOptions -RemoteHost 'sftp.example.org' -Protocol Sftp `
    -Credentials $credential -SshHostKeyFingerprint $verifiedFingerprint
$session = $options | New-ScpSession -Name 'archive'
Get-ScpSession -Name 'archive'
```

A name helps when you have several connections open. Names are local to this module instance. Removing or force-reimporting the module disposes tracked sessions and clears its list. Keep the session reference and close it in `finally` as in the first example. `Remove-ScpSession` disposes it and removes it from the list. `Close-ScpSession` closes the connection while leaving the object available for an explicit `$session.Open($options)` later.

`New-ScpSessionOptions` also accepts `-SessionUrl`, for example `ftpes://user@example.org:2121/`. Pass credentials separately rather than putting passwords into URLs. `-SshHostKeyPolicy AcceptNew` offers WinSCP's trust-on-first-use behavior; strict fingerprint checking remains the default. Use `-SecurePrivateKeyPassphrase` for a SecureString key or client-certificate passphrase, and `-TlsClientCertificatePath` for a client certificate.

For troubleshooting, `New-ScpSession` accepts session/debug log paths, `-XmlLogPath`, `-XmlLogPreserve` and `-RawConfiguration`.

### FTP and FTPS

FTP uses the same file commands as SFTP. Select the connection settings once:

```powershell
$ftp = New-ScpSession -RemoteHost 'ftp.example.org' -Protocol Ftp `
    -Credentials (Get-Credential) -FtpMode Passive -FtpSecure Explicit
try {
    Send-ScpItem -Session $ftp -LocalPath './report.csv' -RemotePath '/incoming'
    Receive-ScpItem -Session $ftp -RemotePath '/outgoing/*.csv' -LocalPath './downloads'
} finally {
    Remove-ScpSession -Session $ftp
}
```

`Explicit` requests TLS on a regular FTP connection; use `Implicit` for a server that expects TLS from the start. Use `None` for plain FTP if the server requires it. WinSCP selects the default port unless you supply one. Publicly trusted certificates use normal certificate validation; `-TlsHostCertificateFingerprint` can pin a certificate from a private server.

### S3 and compatible storage

S3 also uses the shared listing and transfer commands. A credential's username is the access key ID and its password is the secret access key:

```powershell
$s3 = New-ScpSession -Protocol S3 -Credentials (Get-Credential) `
    -S3Bucket 'company-backups' -S3Region 'eu-central-1'
try {
    Get-ScpChildItem -Session $s3 -RemotePath '/company-backups/reports'
    Send-ScpItem -Session $s3 -LocalPath './report.csv' `
        -RemotePath '/company-backups/reports'
} finally {
    Remove-ScpSession -Session $s3
}
```

Specifying the bucket sets the connection root, which helps when your account cannot list all buckets. Remote paths still include the bucket name.

For temporary credentials, add `-S3SessionToken` with a SecureString token. You can use `-S3CredentialsFromEnvironment` to let WinSCP find AWS credentials, or `-S3Profile 'backup'` for a named profile supported by WinSCP. These modes replace explicit credentials; do not combine them. This is WinSCP's credential lookup, not a full AWS SDK or SSO integration.

For MinIO or another compatible service, supply its hostname with `-RemoteHost` and use `-S3UrlStyle Path` if it requires path-style URLs. S3 connections use TLS by default, including custom endpoints. `-Secure $false` explicitly selects HTTP for an endpoint that needs it.

### Creating and reading remote files

`New-ScpItem` creates an empty file or writes supplied text. Use `-ItemType Directory` for a directory. Existing files need `-Force` before replacement:

```powershell
New-ScpItem -Session $session -RemotePath '/incoming/ready.flag'
New-ScpItem -Session $session -RemotePath '/config/settings.json' -Value $json -Force
Rename-ScpItem -Session $session -RemotePath '/incoming/report.tmp' -NewName 'report.csv'
```

`Set-ScpContent` replaces a file's text. It writes UTF-8 without a byte order mark by default and does not add a newline. Content writes require Binary transfer mode, Overwrite mode and no FileMask. `Get-ScpContent` returns lines, or the whole file with `-Raw`. Reading uses WinSCP streaming, which supports SFTP and FTP/FTPS only. Creation and content writes use regular transfers and also work with other protocols supported by the server. File parents must already exist.

Move, copy and rename refuse to overwrite an existing item unless you pass `-Force`. Force replaces files only; it will not delete an existing destination directory. Forced replacement moves the old target to a unique sibling backup before the operation. If replacement fails and the destination is absent, the original is restored. If a partial target exists or restoration fails, the error reports the retained backup path for manual recovery. Successful replacement removes the backup; a cleanup failure emits a warning with its path. This is not atomic, requires rename/delete permissions, and does not lock out other clients. Rename treats the new name as an exact destination and rejects an existing directory. Use `-PassThru` to retrieve the resulting metadata.

### Permissions and resumable uploads

```powershell
$permissions = New-ScpItemPermission -Octal 640
$resume = New-ScpTransferResumeSupport -State On
$options = New-ScpTransferOptions -FilePermissions $permissions -ResumeSupport $resume
Send-ScpItem -Session $session -LocalPath './backup.zip' -RemotePath '/backups' `
    -TransferOptions $options
```

The permission factory also accepts symbolic text, a decimal bitmask or individual read/write/execute flags. Resume support controls WinSCP's temporary upload filenames and automatic resume behavior where the protocol supports them. Use `-Threshold 512` to select Smart mode for files above 512 KB. Unix file permissions apply to SFTP/SCP uploads, not S3 objects.

## Available commands

| Task | Commands |
| --- | --- |
| Open, check and close connections | `New-ScpSessionOptions`, `New-ScpSession`, `Get-ScpSession`, `Test-ScpSession`, `Close-ScpSession`, `Remove-ScpSession` |
| Get a server fingerprint | `Get-HostFingerPrint` |
| List and inspect remote files | `Get-ScpChildItem`, `Get-ScpItem`, `Get-ScpItemType`, `Test-ScpPath`, `Get-ScpItemCheckSum` |
| Upload and download files | `Send-ScpItem`, `Receive-ScpItem`, `New-ScpTransferOptions`, `New-ScpTransferResumeSupport`, `New-ScpItemPermission` |
| Create directories, delete, move and copy files | `New-ScpDirectory`, `New-ScpItem`, `Remove-ScpItem`, `Move-ScpItem`, `Copy-ScpItem`, `Rename-ScpItem` |
| Compare and synchronize directories | `Compare-ScpDirectory`, `Sync-ScpDirectory` |
| Read and write file content | `Get-ScpContent`, `Set-ScpContent` |
| Run remote commands or open the console | `Invoke-ScpCommand`, `Start-WinScpConsole` |
| Format paths and escape literal file masks | `Format-StringPath`, `ConvertTo-ScpEscapedString` |

Remote copying and command execution depend on server support. `Remove-ScpItem` treats paths literally, including filenames with wildcard characters. Add `-UseFileMask` explicitly for cleanup patterns such as `/incoming/*.tmp`. `New-ScpDirectory -SuppressOutput` hides success output; errors are still reported.

Every public command includes comment-based help with parameter descriptions and usage examples.
For help with a command, run:

```powershell
Get-Help Send-ScpItem -Full
Get-Help New-ScpSession -Examples
Get-Help Receive-ScpItem -Parameter LiteralPath
Get-Command Send-ScpItem -Syntax
```

PowerScp focuses on scripting transfers and remote file operations. WinSCP's editor, bookmarks and interactive background queues are outside the module's scope.

## Updating from an older version

Version 1.1 requires PowerShell 5.1 or later. It also changes a few defaults and fixes behavior that older scripts may have worked around:

- WinSCP chooses the connection port unless you specify one.
- SFTP is now available as an explicit protocol choice; SCP remains the default.
- Transfers default to Binary mode. The existing `Text` value maps to WinSCP's `Ascii` mode.
- Checksums default to SHA-256.
- Missing local upload paths and failed operations report errors instead of being silently skipped.
- Internal helpers and module variables are no longer exported.

Version 1.2 adds the commands and connection settings described above. Move/copy now requires `Force` to replace an existing file. S3 uses TLS by default, and FTP options are validated against the selected protocol.

### Pending safety changes

Remote paths must use forward slashes. Commands no longer silently convert backslashes into directory separators, because a backslash can be part of a remote filename. Backslash-containing remote filenames are not supported by these wrappers. If an older script deliberately supplies Windows-style separators, convert them explicitly with `Format-StringPath` before calling a remote command:

```powershell
$remotePath = Format-StringPath 'reports\daily.csv'
Get-ScpItem -Session $session -RemotePath $remotePath -LiteralPath
```

This legacy conversion is intentional; do not use it to process paths returned by a remote server if they contain literal backslashes. Multiple source paths targeting the same upload name, explicit empty destination filenames and conflicting authentication settings now fail rather than being silently accepted.

The [code review notes](docs/REVIEW.md) describe the earlier fixes.

## Module organization

Each exported command has its own file in `Public/`. Internal helpers live in `Private/`. `PowerScp.psm1` loads the WinSCP assembly, manages session cleanup and loads the function files. The manifest keeps the explicit list of exported commands.

When working on a command, edit its function file. Keep shared implementation details in `Private/`, and add a command to the manifest only when it should be part of the public interface.

## Running the tests

The test suite uses Pester 5.7.1:

```powershell
Import-Module Pester -RequiredVersion 5.7.1
Invoke-Pester ./tests -CI
```

The tests check module loading, connection settings, transfer options and operation behavior. They use the real WinSCP assemblies, with simulated sessions for operations that would otherwise need a server. Since WinSCP's session class cannot be mocked directly, those tests use a temporary copy of the module with the session type annotations removed.

The Windows CI workflow runs the tests in Windows PowerShell 5.1 and the runner's installed PowerShell 7. Local verification has been performed on PowerShell 7.6.6 on macOS. Windows CI and live transfers have not yet been verified for this revision, so testing against your own servers is still needed before a production release.

Static analysis and opt-in live SFTP verification are described in [docs/TESTING.md](docs/TESTING.md).
