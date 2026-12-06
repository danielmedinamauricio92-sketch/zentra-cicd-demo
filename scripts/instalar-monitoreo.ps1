param(
    [string]$Context = 'kind-zentra-local',
    [ValidateRange(60, 900)][int]$TimeoutSeconds = 600
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$kubeconfigPath = Join-Path $repoRoot '.local/kubeconfig'
if ($Context -notmatch '^kind-[a-z][a-z0-9-]+$') { throw 'Usar un contexto local de kind.' }
function Invoke-ProjectKubectl {
    & kubectl --kubeconfig $kubeconfigPath --context $Context @args
    if ($LASTEXITCODE -ne 0) { throw "kubectl falló: $args" }
}
$apiAddress = Invoke-ProjectKubectl config view --minify --output 'jsonpath={.clusters[0].cluster.server}'
$apiUri = [uri]$apiAddress
if ($apiUri.Scheme -ne 'https' -or $apiUri.Host -notin @('localhost', '127.0.0.1')) {
    throw 'La API de Kubernetes debe estar en localhost y usar HTTPS.'
}

Invoke-ProjectKubectl apply -f (Join-Path $repoRoot 'k8s/monitoring/namespace.yaml')
$existing = Invoke-ProjectKubectl -n monitoring get secret grafana-admin --ignore-not-found -o json
if ($existing) {
    $passwordBase64 = ($existing | ConvertFrom-Json).data.password
} else {
    $bytes = New-Object byte[] 32
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    $password = [Convert]::ToBase64String($bytes)
    $passwordBase64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($password))
    $secret = @{
        apiVersion = 'v1'; kind = 'Secret'; type = 'Opaque'
        metadata = @{name = 'grafana-admin'; namespace = 'monitoring'}
        data = @{password = $passwordBase64}
    } | ConvertTo-Json -Depth 5 -Compress
    $secret | & kubectl --kubeconfig $kubeconfigPath --context $Context create -f -
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear la contraseña de Grafana.' }
}
# No imprimir el secreto ni incluirlo en los artifacts.
[IO.File]::WriteAllText((Join-Path $repoRoot '.local/grafana-admin-password'),
    [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($passwordBase64)))
Remove-Variable password,passwordBase64,secret,existing -ErrorAction SilentlyContinue

Invoke-ProjectKubectl apply -f (Join-Path $repoRoot 'k8s/addons/traefik.yaml')
Invoke-ProjectKubectl apply -k (Join-Path $repoRoot 'k8s/monitoring')
Invoke-ProjectKubectl -n ingress-system rollout status deployment/zentra-traefik --timeout=240s
foreach ($name in @('kube-state-metrics', 'prometheus', 'grafana')) {
    Invoke-ProjectKubectl -n monitoring rollout status "deployment/$name" "--timeout=$($TimeoutSeconds)s"
}
Write-Output 'Monitoreo instalado. La contraseña de admin está en .local/grafana-admin-password.'
Write-Output 'Abrir Grafana mediante port-forward en localhost:3001; no se publica por Ingress.'
