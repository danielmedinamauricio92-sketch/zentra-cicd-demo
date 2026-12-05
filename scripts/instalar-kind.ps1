$ErrorActionPreference = 'Stop'

if ([System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString() -ne 'X64' -or
    [System.Environment]::OSVersion.Platform -ne [System.PlatformID]::Win32NT) {
    throw 'Este instalador es para Windows x64. Para otros sistemas, consultar el README.'
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$toolsDirectory = Join-Path $repoRoot '.tools'
$kindExecutable = Join-Path $toolsDirectory 'kind.exe'
$expectedHash = '4b22adaa135368c5a465d56bbd8e520cbea87272a06ca00b6078e7b81515c9fc'

New-Item -ItemType Directory -Path $toolsDirectory -Force | Out-Null
if ((Test-Path -LiteralPath $kindExecutable) -and
    (Get-FileHash -LiteralPath $kindExecutable -Algorithm SHA256).Hash.ToLowerInvariant() -eq $expectedHash) {
    Write-Output 'kind v0.33.0 ya está instalado y su checksum es correcto.'
    return
}

$kindDownload = Join-Path $toolsDirectory 'kind.download'
Invoke-WebRequest -Uri 'https://github.com/kubernetes-sigs/kind/releases/download/v0.33.0/kind-windows-amd64' -OutFile $kindDownload
if ((Get-FileHash -LiteralPath $kindDownload -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expectedHash) {
    throw 'El checksum no coincide con la publicación oficial. No se ejecutará el archivo descargado.'
}

Move-Item -LiteralPath $kindDownload -Destination $kindExecutable -Force
& $kindExecutable version
if ($LASTEXITCODE -ne 0) { throw 'No se pudo ejecutar kind.' }
