param(
    [string]$Context = 'kind-zentra-local',
    [string]$ApplicationUrl = 'http://localhost:8080',
    [string]$EvidenceDirectory = ''
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$kubeconfigPath = Join-Path $repoRoot '.local/kubeconfig'
if ($Context -notmatch '^kind-[a-z][a-z0-9-]+$') { throw 'Usar un contexto local de kind.' }
$appUri = [uri]$ApplicationUrl
if ($appUri.Scheme -ne 'http' -or $appUri.Host -notin @('localhost', '127.0.0.1')) {
    throw 'La prueba de tráfico se limita a HTTP en localhost.'
}
function Invoke-ProjectKubectl {
    $output = & kubectl --kubeconfig $kubeconfigPath --context $Context --request-timeout=15s @args
    if ($LASTEXITCODE -ne 0) { throw "kubectl falló: $args" }
    return $output
}
$apiUri = [uri](Invoke-ProjectKubectl config view --minify --output 'jsonpath={.clusters[0].cluster.server}')
if ($apiUri.Scheme -ne 'https' -or $apiUri.Host -notin @('localhost', '127.0.0.1')) {
    throw 'La API de Kubernetes debe estar en localhost y usar HTTPS.'
}
function Get-PrometheusQuery([string]$Query) {
    $encoded = [uri]::EscapeDataString($Query)
    $raw = Invoke-ProjectKubectl get --raw "/api/v1/namespaces/monitoring/services/prometheus:9090/proxy/api/v1/query?query=$encoded"
    $response = $raw | ConvertFrom-Json
    if ($response.status -ne 'success') { throw 'Prometheus no pudo ejecutar la consulta.' }
    return $response.data.result
}

# Generar tráfico real, incluyendo una ruta inexistente para comprobar los códigos HTTP.
for ($i = 0; $i -lt 30; $i++) {
    $response = Invoke-WebRequest -UseBasicParsing -Uri "$ApplicationUrl/" -TimeoutSec 10
    if ($response.StatusCode -ne 200) { throw 'La aplicación no devolvió HTTP 200.' }
    Start-Sleep -Milliseconds 100
}
try { Invoke-WebRequest -UseBasicParsing -Uri "$ApplicationUrl/ruta-inexistente-monitoreo" -TimeoutSec 10 | Out-Null }
catch { if ([int]$_.Exception.Response.StatusCode -ne 404) { throw } }

$deadline = (Get-Date).AddSeconds(150)
do {
    # Mantener muestras entre scrapes para que rate y p95 tengan datos.
    Invoke-WebRequest -UseBasicParsing -Uri "$ApplicationUrl/" -TimeoutSec 10 | Out-Null
    $up = @(Get-PrometheusQuery 'up{job=~"prometheus|traefik|kube-state-metrics"}')
    $traffic = @(Get-PrometheusQuery 'sum(traefik_service_requests_total{service="zentra-zentra-http@kubernetes"})')
    $replicas = @(Get-PrometheusQuery 'kube_deployment_status_replicas_available{namespace="zentra",deployment="zentra"}')
    $hpa = @(Get-PrometheusQuery 'kube_horizontalpodautoscaler_status_desired_replicas{namespace="zentra",horizontalpodautoscaler="zentra"}')
    $rates = @(Get-PrometheusQuery 'sum(rate(traefik_service_requests_total{service="zentra-zentra-http@kubernetes"}[1m]))')
    $latency = @(Get-PrometheusQuery 'histogram_quantile(0.95, sum by(le) (rate(traefik_service_request_duration_seconds_bucket{service="zentra-zentra-http@kubernetes"}[1m])))')
    $ready = $up.Count -eq 3 -and @($up | Where-Object { $_.value[1] -ne '1' }).Count -eq 0 -and
        $traffic.Count -gt 0 -and [double]$traffic[0].value[1] -gt 0 -and
        $replicas.Count -gt 0 -and [double]$replicas[0].value[1] -ge 2 -and
        $hpa.Count -gt 0 -and $rates.Count -gt 0 -and $latency.Count -gt 0 -and $latency[0].value[1] -ne 'NaN'
    if (-not $ready) { Start-Sleep -Seconds 5 }
} while (-not $ready -and (Get-Date) -lt $deadline)
if (-not $ready) { throw 'No llegaron todas las métricas esperadas a Prometheus.' }
$health = (Invoke-ProjectKubectl get --raw '/api/v1/namespaces/monitoring/services/grafana:3000/proxy/api/health') | ConvertFrom-Json
if ($health.database -ne 'ok') { throw 'La base de datos de Grafana no está lista.' }
$result = [ordered]@{
    context = $Context; checked_at = (Get-Date).ToUniversalTime().ToString('o')
    targets = $up; requests = $traffic; available_replicas = $replicas
    hpa_desired_replicas = $hpa; requests_per_second = $rates; latency_p95_seconds = $latency
    grafana = $health
}
if ($EvidenceDirectory) {
    New-Item -ItemType Directory -Force -Path $EvidenceDirectory | Out-Null
    $result | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $EvidenceDirectory 'metricas.json') -Encoding utf8
    Invoke-ProjectKubectl -n monitoring get 'deployments,pods,services' -o wide |
        Set-Content -LiteralPath (Join-Path $EvidenceDirectory 'recursos.txt') -Encoding utf8
}
Write-Output 'Tres fuentes de métricas UP; tráfico y latencia registrados; réplicas y HPA presentes; Grafana saludable.'
