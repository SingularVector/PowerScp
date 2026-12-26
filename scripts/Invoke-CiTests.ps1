#Requires -Version 5.1
<#
.NOTES
===========================================================================
Created on:     2026-11-25
Last Modified:  2026-12-26
Created by:     Daniele Catanesi
Filename:       Invoke-CiTests.ps1
===========================================================================

.SYNOPSIS
    Installs the pinned test dependencies and runs the offline CI checks.

.DESCRIPTION
    Shared by the Windows PowerShell 5.1 and PowerShell 7 workflow steps so
    both shells run the same analyzer and regression suite.
#>

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

# Windows PowerShell's package tooling may otherwise negotiate older TLS.
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

if ($PSVersionTable.PSEdition -eq 'Desktop')
{
    Install-PackageProvider NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser | Out-Null
}

Install-Module Pester -RequiredVersion 5.7.1 -Force -Scope CurrentUser -SkipPublisherCheck
Import-Module Pester -RequiredVersion 5.7.1 -Force
Install-Module PSScriptAnalyzer -RequiredVersion 1.24.0 -Force -Scope CurrentUser

$root = Split-Path $PSScriptRoot -Parent

# Use the checkout's paths even if the helper is invoked from another directory.
Push-Location $root

try
{
    ./scripts/Test-StaticAnalysis.ps1
    Invoke-Pester ./tests -CI -Output Detailed
}
finally
{
    Pop-Location
}
