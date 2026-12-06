param(
    [string]$Context = 'kind-zentra-local',
    [string]$EvidenceDirectory = ''
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$kubeconfigPath = Join-Path $repoRoot '.local/kubeconfig'
if ($Context -notmatch '^kind-[a-z][a-z0-9-]+$') { throw 'Usar un contexto local de kind.' }
function Invoke-ProjectKubectl {
    $result = & kubectl --kubeconfig $kubeconfigPath --context $Context --request-timeout=15s @args
    if ($LASTEXITCODE -ne 0) { throw "kubectl falló: $args" }
    return $result
}
$apiUri = [uri](Invoke-ProjectKubectl config view --minify --output 'jsonpath={.clusters[0].cluster.server}')
if ($apiUri.Scheme -ne 'https' -or $apiUri.Host -notin @('localhost', '127.0.0.1')) {
    throw 'La API de Kubernetes debe estar en localhost y usar HTTPS.'
}
$quotas = @()
$containers = @()
foreach ($namespace in @('zentra', 'monitoring')) {
    $budget = if ($namespace -eq 'zentra') { 'zentra-budget' } else { 'monitoring-budget' }
    $quota = (Invoke-ProjectKubectl -n $namespace get resourcequota $budget -o json) | ConvertFrom-Json
    if (-not $quota.status.hard -or $quota.status.hard.pods -ne '6') {
        throw "La cuota de $namespace todavía no está activa."
    }
    $quotas += @{namespace = $namespace; hard = $quota.status.hard; used = $quota.status.used}
    $deployments = (Invoke-ProjectKubectl -n $namespace get deployments -o json) | ConvertFrom-Json
    foreach ($deployment in $deployments.items) {
        foreach ($container in $deployment.spec.template.spec.containers) {
            foreach ($kind in @('requests', 'limits')) {
                if (-not $container.resources.$kind.cpu -or -not $container.resources.$kind.memory) {
                    throw "Faltan $kind de CPU o memoria en $($deployment.metadata.name)."
                }
            }
            $containers += @{namespace = $namespace; deployment = $deployment.metadata.name; resources = $container.resources}
        }
    }
}
$hpa = (Invoke-ProjectKubectl -n zentra get hpa zentra -o json) | ConvertFrom-Json
if ($hpa.spec.minReplicas -ne 2 -or $hpa.spec.maxReplicas -ne 4) { throw 'El HPA debe estar acotado entre dos y cuatro réplicas.' }

# La admisión debe rechazar un pod que excede el presupuesto. Dry-run: nunca se crea.
$probe = @{
    apiVersion = 'v1'; kind = 'Pod'
    metadata = @{generateName = 'quota-check-'; namespace = 'zentra'}
    spec = @{
        restartPolicy = 'Never'
        containers = @(@{
            name = 'quota-check'; image = 'registry.k8s.io/pause:3.10'
            resources = @{requests = @{cpu = '2'; memory = '128Mi'}; limits = @{cpu = '2'; memory = '128Mi'}}
        })
    }
} | ConvertTo-Json -Depth 8 -Compress
$rejection = $probe | & kubectl --kubeconfig $kubeconfigPath --context $Context --request-timeout=15s create --dry-run=server -f - 2>&1
$rejected = $LASTEXITCODE -ne 0 -and ($rejection -join "`n") -match 'exceeded quota: zentra-budget'
if (-not $rejected) { throw 'No se comprobó el rechazo por exceso de cuota.' }
$result = [ordered]@{
    checked_at = (Get-Date).ToUniversalTime().ToString('o'); context = $Context
    quotas = $quotas; containers = $containers
    hpa = @{min = $hpa.spec.minReplicas; max = $hpa.spec.maxReplicas}
    oversized_pod_rejected_in_server_dry_run = $true
    rejection = ($rejection -join "`n")
}
if ($EvidenceDirectory) {
    New-Item -ItemType Directory -Force -Path $EvidenceDirectory | Out-Null
    $result | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $EvidenceDirectory 'presupuestos.json') -Encoding utf8
    foreach ($namespace in @('zentra', 'monitoring')) {
        Invoke-ProjectKubectl -n $namespace top pods |
            Set-Content -LiteralPath (Join-Path $EvidenceDirectory "consumo-$namespace.txt") -Encoding utf8
    }
}
Write-Output 'Cuotas activas; contenedores con requests y limits; HPA entre 2 y 4; pod excesivo rechazado sin crearlo.'
