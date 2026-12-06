param(
    [string]$Context = 'kind-zentra-local'
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$kubeconfigPath = Join-Path $repoRoot '.local/kubeconfig'
if (-not (Test-Path -LiteralPath $kubeconfigPath)) {
    throw 'No se encontró .local/kubeconfig. Primero crear el cluster con Terraform.'
}
if ($Context -notmatch '^kind-[a-z][a-z0-9-]+$') {
    throw 'Este script está preparado para un contexto local de kind.'
}

function Invoke-ProjectKubectl {
    & kubectl --kubeconfig $kubeconfigPath --context $Context @args
    if ($LASTEXITCODE -ne 0) { throw "kubectl falló: $args" }
}

Invoke-ProjectKubectl apply -f (Join-Path $repoRoot 'k8s/base/namespace.yaml')
Invoke-ProjectKubectl apply -k (Join-Path $repoRoot 'k8s/addons/metrics-server')
Invoke-ProjectKubectl apply -f (Join-Path $repoRoot 'k8s/addons/traefik.yaml')
Invoke-ProjectKubectl apply -k (Join-Path $repoRoot 'k8s/base')
Invoke-ProjectKubectl -n ingress-system rollout status deployment/zentra-traefik --timeout=240s
Invoke-ProjectKubectl -n kube-system rollout status deployment/metrics-server --timeout=240s
Invoke-ProjectKubectl -n zentra rollout status deployment/zentra --timeout=240s
Invoke-ProjectKubectl wait --for=condition=Available apiservice/v1beta1.metrics.k8s.io --timeout=180s

Write-Output 'Despliegue terminado. Abrir http://localhost:8080, o el puerto HTTP elegido en Terraform.'
