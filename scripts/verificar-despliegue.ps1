param(
    [string]$Context = 'kind-zentra-local',
    [string]$BaseUrl = 'http://127.0.0.1:8080',
    [string]$ExpectedImage = ''
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$kubeconfigPath = Join-Path $repoRoot '.local/kubeconfig'
$baseUri = [uri]$BaseUrl
if ($baseUri.Scheme -ne 'http' -or $baseUri.Host -notin @('localhost', '127.0.0.1')) {
    throw 'La verificación HTTP está limitada al entorno de pruebas en localhost.'
}
if ($Context -notmatch '^kind-[a-z][a-z0-9-]+$') {
    throw 'La verificación requiere un contexto de kind.'
}

function Invoke-ProjectKubectl {
    $result = & kubectl --kubeconfig $kubeconfigPath --context $Context @args
    if ($LASTEXITCODE -ne 0) { throw "kubectl falló: $args" }
    return $result
}

Invoke-ProjectKubectl -n zentra rollout status deployment/zentra --timeout=180s
Invoke-ProjectKubectl -n zentra wait --for=condition=ScalingActive hpa/zentra --timeout=180s
$deployment = Invoke-ProjectKubectl -n zentra get deployment zentra -o json | Out-String | ConvertFrom-Json
$hpa = Invoke-ProjectKubectl -n zentra get hpa zentra -o json | Out-String | ConvertFrom-Json
$actualImage = $deployment.spec.template.spec.containers[0].image
if ($ExpectedImage -and $actualImage -ne $ExpectedImage) {
    throw "La imagen desplegada no coincide con la publicada: $actualImage"
}
if ($deployment.status.availableReplicas -lt $hpa.spec.minReplicas) {
    throw 'Hay menos réplicas disponibles que el mínimo configurado en el HPA.'
}
if (-not $hpa.status.currentMetrics) { throw 'El HPA no tiene métricas disponibles.' }

$ingressReady = $false
for ($attempt = 0; $attempt -lt 15; $attempt++) {
    try {
        $response = Invoke-WebRequest -Uri ($BaseUrl.TrimEnd('/') + '/') -TimeoutSec 3
        if ($response.StatusCode -eq 200) { $ingressReady = $true; break }
    } catch { Start-Sleep -Seconds 2 }
}
if (-not $ingressReady) { throw 'El Ingress no respondió HTTP 200 a tiempo.' }

foreach ($route in @('/', '/vista-3d', '/zapatillas/z0', '/demos/zentra/z0-photo.webp', '/demos/models/shoe.glb')) {
    $response = Invoke-WebRequest -Uri ($BaseUrl.TrimEnd('/') + $route) -TimeoutSec 20
    if ($response.StatusCode -ne 200) { throw "Falló la ruta $route" }
    Write-Output "$route HTTP $($response.StatusCode)"
}

$pods = Invoke-ProjectKubectl -n zentra get pods -l app=zentra -o json | Out-String | ConvertFrom-Json
$readyPods = @($pods.items | Where-Object {
    @($_.status.conditions | Where-Object { $_.type -eq 'Ready' -and $_.status -eq 'True' }).Count -gt 0
})
if ($readyPods.Count -lt $hpa.spec.minReplicas) { throw 'No hay suficientes pods Ready.' }
$execArguments = @('-n', 'zentra', 'exec', $readyPods[0].metadata.name, '--', 'id', '-u')
$uid = Invoke-ProjectKubectl @execArguments
if ($uid -ne '1000') { throw "UID inesperado: $uid" }

Write-Output "Imagen verificada: $actualImage"
Write-Output "Pods Ready: $($readyPods.Count)"
Write-Output "HPA con métricas disponibles. Mínimo: $($hpa.spec.minReplicas), máximo: $($hpa.spec.maxReplicas)."
Write-Output "UID de ejecución: $uid"
