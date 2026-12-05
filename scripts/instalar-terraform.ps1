$ErrorActionPreference = 'Stop'

if ([System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString() -ne 'X64' -or
    [System.Environment]::OSVersion.Platform -ne [System.PlatformID]::Win32NT) {
    throw 'Este instalador es para Windows x64. Para otros sistemas, consultar el README.'
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$toolsDirectory = Join-Path $repoRoot '.tools'
$terraformExecutable = Join-Path $toolsDirectory 'terraform.exe'
$terraformVersion = '1.17.3'
$expectedHash = '21755094fca331f6e29c07f8cb43fbf2827416ed35798eea32fcf6dade10b1b9'

New-Item -ItemType Directory -Path $toolsDirectory -Force | Out-Null
$terraformArchive = Join-Path $toolsDirectory 'terraform.download.zip'
Invoke-WebRequest -Uri "https://releases.hashicorp.com/terraform/$terraformVersion/terraform_${terraformVersion}_windows_amd64.zip" -OutFile $terraformArchive
if ((Get-FileHash -LiteralPath $terraformArchive -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expectedHash) {
    throw 'El checksum no coincide con la publicación oficial. No se instalará el archivo descargado.'
}

$extractDirectory = Join-Path $toolsDirectory 'terraform-install'
Expand-Archive -LiteralPath $terraformArchive -DestinationPath $extractDirectory -Force
Move-Item -LiteralPath (Join-Path $extractDirectory 'terraform.exe') -Destination $terraformExecutable -Force
& $terraformExecutable version
if ($LASTEXITCODE -ne 0) { throw 'No se pudo ejecutar Terraform.' }
