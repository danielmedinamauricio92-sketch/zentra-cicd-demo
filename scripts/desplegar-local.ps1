param(
    [string]$Context = 'kind-zentra-local',
    [string]$Image = '',
    [switch]$RenderOnly
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$kubeconfigPath = Join-Path $repoRoot '.local/kubeconfig'
if ($Context -notmatch '^kind-[a-z][a-z0-9-]+$') {
    throw 'Este script está preparado para un contexto local de kind.'
}

$applicationDirectory = Join-Path $repoRoot 'k8s/base'
if ($Image) {
    if ($Image -notmatch '^ghcr\.io/[a-z0-9._/-]+@sha256:[a-f0-9]{64}$') {
        throw 'La imagen debe ser una referencia de GHCR fijada por digest SHA-256.'
    }
    $deploymentText = Get-Content -LiteralPath (Join-Path $applicationDirectory 'deployment.yaml') -Raw
    $imageMatch = [regex]::Match($deploymentText, '(?m)^\s+image:\s+([^\s@]+)@sha256:[a-f0-9]{64}\s*$')
    if (-not $imageMatch.Success) { throw 'No se encontró la imagen base de Zentra.' }
    $originalImageName = $imageMatch.Groups[1].Value
    $imageParts = $Image.Split('@')
    $applicationDirectory = Join-Path $repoRoot '.local/deployment'
    New-Item -ItemType Directory -Path $applicationDirectory -Force | Out-Null
    @"
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - ../../k8s/base
images:
  - name: $originalImageName
    newName: $($imageParts[0])
    digest: $($imageParts[1])
"@ | Set-Content -LiteralPath (Join-Path $applicationDirectory 'kustomization.yaml') -Encoding utf8
}

if ($RenderOnly) {
    & kubectl kustomize $applicationDirectory
    if ($LASTEXITCODE -ne 0) { throw 'No se pudieron generar los manifiestos.' }
    return
}

if (-not (Test-Path -LiteralPath $kubeconfigPath)) {
    throw 'No se encontró .local/kubeconfig. Primero crear el cluster con Terraform.'
}

function Invoke-ProjectKubectl {
    & kubectl --kubeconfig $kubeconfigPath --context $Context @args
    if ($LASTEXITCODE -ne 0) { throw "kubectl falló: $args" }
}

$apiAddress = & kubectl --kubeconfig $kubeconfigPath --context $Context config view --minify --output 'jsonpath={.clusters[0].cluster.server}'
if ($LASTEXITCODE -ne 0) { throw 'No se pudo leer el contexto de Kubernetes.' }
$apiUri = [uri]$apiAddress
if ($apiUri.Scheme -ne 'https' -or $apiUri.Host -notin @('localhost', '127.0.0.1')) {
    throw 'El contexto debe apuntar a una API HTTPS de Kubernetes en localhost.'
}

Invoke-ProjectKubectl apply -f (Join-Path $repoRoot 'k8s/base/namespace.yaml')
Invoke-ProjectKubectl apply -k (Join-Path $repoRoot 'k8s/addons/metrics-server')
Invoke-ProjectKubectl apply -f (Join-Path $repoRoot 'k8s/addons/traefik.yaml')
Invoke-ProjectKubectl apply -k $applicationDirectory
Invoke-ProjectKubectl -n ingress-system rollout status deployment/zentra-traefik --timeout=240s
Invoke-ProjectKubectl -n kube-system rollout status deployment/metrics-server --timeout=240s
Invoke-ProjectKubectl -n zentra rollout status deployment/zentra --timeout=240s
Invoke-ProjectKubectl wait --for=condition=Available apiservice/v1beta1.metrics.k8s.io --timeout=180s

Write-Output 'Despliegue terminado. Abrir http://localhost:8080, o el puerto HTTP elegido en Terraform.'
