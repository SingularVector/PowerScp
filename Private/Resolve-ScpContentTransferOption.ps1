function Resolve-ScpContentTransferOption
{
    param
    (
        [WinSCP.TransferOptions]
        $TransferOptions
    )

    if ($TransferOptions.OverwriteMode -ne 'Overwrite')
    {
        throw 'Content writes require Overwrite mode.'
    }

    if ($TransferOptions.FileMask)
    {
        throw 'Content writes do not accept a FileMask.'
    }

    if ($TransferOptions.TransferMode -ne 'Binary')
    {
        throw 'Content writes require Binary transfer mode to preserve exact bytes.'
    }

    # Return the validated options unchanged; do not mutate a caller-owned object.
    $TransferOptions
}
