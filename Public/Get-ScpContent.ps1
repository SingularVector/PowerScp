function Get-ScpContent
{
    <#
        .SYNOPSIS
            Read remote text without a local temporary file.

        .DESCRIPTION
            Streams a remote text file through WinSCP on SFTP or FTP/FTPS. The stream and reader
            are disposed after use. This is not intended for binary files.

        .PARAMETER Session
            An open WinSCP session, normally returned by New-ScpSession. Accepts sessions through
            the pipeline.

        .PARAMETER RemotePath
            One or more literal remote paths. Use forward slashes; backslashes are not converted.

        .PARAMETER Encoding
            Text encoding name. Defaults to UTF-8; a byte order mark is detected on read.

        .PARAMETER Raw
            Return the entire content of each file as one string, preserving line endings instead
            of returning separate lines.

        .EXAMPLE
            Get-ScpContent -Session $session -RemotePath '/config/settings.json' -Raw
            Reads the complete remote text file.

        .OUTPUTS
            System.String

        .LINK
            Set-ScpContent

        .LINK
            Receive-ScpItem
    #>

    [CmdletBinding()]
    param
    (
        [Parameter(Mandatory, ValueFromPipeline)]
        [WinSCP.Session]
        $Session,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]
        $RemotePath,

        [string]
        $Encoding = 'utf-8',

        [switch]
        $Raw
    )

    process
    {
        Assert-ScpSession $Session
        $textEncoding = [Text.Encoding]::GetEncoding($Encoding)

        foreach ($path in (Resolve-ScpRemotePath $RemotePath))
        {
            $stream = $Session.GetFile($path, (New-ScpTransferOptions))
            $reader = $null

            try
            {
                # Detect a byte order mark before falling back to the requested encoding.
                $reader = [IO.StreamReader]::new($stream, $textEncoding, $true)

                if ($Raw)
                {
                    $reader.ReadToEnd()
                }
                else
                {
                    while (!$reader.EndOfStream)
                    {
                        $reader.ReadLine()
                    }
                }
            }
            finally
            {
                # Disposing the reader closes its stream; close the stream directly if construction failed.
                if ($reader)
                {
                    $reader.Dispose()
                }
                else
                {
                    $stream.Dispose()
                }
            }
        }
    }
}
