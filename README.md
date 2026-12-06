# Zentra - Proyecto final de CI/CD

Para este trabajo usé una versión simple de Zentra: un catálogo de zapatillas hecho con Next.js, React y TypeScript. Tiene filtros por marca, fichas de productos y una vista 3D. Los productos y las imágenes están en el repo, así que no hace falta levantar un backend ni una base de datos.

La idea es tomar esta aplicación y automatizar sus pruebas, la construcción de la imagen Docker y el despliegue en Kubernetes. El entorno elegido es local, para poder practicar sin contratar infraestructura cloud.

## Estado del proyecto

| Parte de la entrega | Estado |
| --- | --- |
| Demo independiente | Lista. |
| Docker multi-stage | Construido y probado. |
| Pruebas y build en GitHub Actions | Funcionando. |
| Publicación de la imagen en GHCR | Imagen pública, descargada sin credenciales y probada localmente. |
| Cluster local con kind | Dos nodos en estado Ready y prueba de DNS aprobada. |
| Terraform | Cluster creado con un módulo y variables; segundo plan sin cambios. |
| Kubernetes: Deployment, Service, Ingress y HPA | Demo desplegada; acceso por Ingress y escalado de 2 a 4 réplicas y vuelta a 2 comprobados. |
| Provisionamiento y despliegue en CI | Terraform, despliegue, comprobaciones y limpieza automática validados en GitHub Actions. |
| SAST y DAST | Semgrep y npm audit aprobados; ZAP ejecutado con advertencias documentadas. |
| Prometheus y Grafana | Dashboard y tres fuentes de métricas comprobados localmente y en GitHub Actions. |
| FinOps: límites, escalado y apagado de recursos | Cuotas y asignaciones verificadas localmente y en CI; HPA, apagado del contenedor duplicado y limpieza del cluster comprobados. |
| Informe final en PDF o Google Docs | Pendiente. |

## Ejecutar la demo en tu máquina

Necesitás Git, Node.js 22 y npm.

```sh
git clone https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo.git
cd zentra-cicd-demo
npm ci
npm run dev
```

Abrí [localhost:3000](http://localhost:3000). La demo no necesita un archivo `.env` ni credenciales.

Para correr las pruebas y compilar:

```sh
npm run test:demos
npm run build
```

Hay cinco pruebas. Revisan el filtro por marca, los enlaces a las fichas, las fotos del catálogo y el comportamiento del visor 3D. El build genera la versión de producción; para ejecutarla usamos Docker.

## Ejecutar con Docker

Necesitás Docker Desktop iniciado, con contenedores Linux.

```sh
docker build -t zentra-cicd-demo:local .
docker run --rm --name zentra-demo -p 127.0.0.1:8081:3000 zentra-cicd-demo:local
```

Cuando aparezca `Ready`, abrí [localhost:8081](http://localhost:8081). Para detenerlo, presioná `Ctrl+C`. Si quedó corriendo en segundo plano:

```sh
docker stop zentra-demo
```

El [Dockerfile](Dockerfile) tiene dos etapas. La primera instala las dependencias, corre las pruebas y compila. La segunda copia el servidor standalone de Next.js y los archivos que necesita para funcionar. El contenedor arranca con `node server.js`, usando el usuario `node` en lugar de root.

Con standalone, la imagen local bajó de 1,31 GB a 469 MB, aproximadamente un 64 %. El tamaño se midió con `docker image inspect`; la descarga comprimida desde un registry puede ocupar menos.

Para comprobar el contenedor desde otra terminal:

```sh
docker ps --filter name=zentra-demo
docker logs zentra-demo
docker exec zentra-demo id
```

En el navegador, probá filtrar por marca, abrir una ficha y entrar a `/vista-3d`. La validación HTTP dio 200 para el catálogo, una ficha, la página 3D, una foto, el modelo GLB y un archivo JavaScript. El usuario del contenedor tiene UID 1000.

Los resultados están en [el log del build](evidence/docker/build.txt), [el arranque](evidence/docker/runtime.txt) y [las comprobaciones del contenedor](evidence/docker/validation.txt).

## Cómo funciona GitHub Actions

El archivo [ci.yml](.github/workflows/ci.yml) define cuatro trabajos:

1. **Tests and production build:** instala las dependencias con `npm ci`, corre las pruebas y compila. Se ejecuta en cada push y pull request.
2. **Revisar código y dependencias:** ejecuta Semgrep y npm audit en paralelo con las pruebas. Si encuentra hallazgos o falla la auditoría, bloquea la publicación.
3. **Publish and verify GHCR image:** si los dos controles anteriores pasan y la rama es `main`, construye la imagen y la publica en GHCR. Después la descarga, levanta un contenedor temporal y comprueba las rutas y el usuario. Al terminar elimina ese contenedor.
4. **Crear, desplegar y comprobar Kubernetes:** recibe el digest del trabajo anterior, crea un cluster de prueba con Terraform y despliega esa imagen. Comprueba Ingress, réplicas, HPA y usuario de ejecución; instala y valida Prometheus y Grafana; comprueba las cuotas de recursos y ejecuta DAST. Por último elimina el cluster, incluso si falla una comprobación.

También se puede iniciar desde [Actions > Zentra CI](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/workflows/ci.yml), con **Run workflow**. La publicación solo se habilita para `main`, tanto en pushes como en ejecuciones manuales. Las demás ramas y las pull requests no publican imágenes.

Los logs se guardan durante 30 días en **Artifacts**, incluso cuando falla un control. Para revisar un resultado, abrí la ejecución y entrá al trabajo que quieras comprobar. Si fallan las pruebas, no se compila ni se publica la imagen. Para impedir además que alguien fusione un cambio con CI fallido, todavía falta configurar la protección de rama.

## Imagen en GHCR

La imagen se publica en `ghcr.io/danielmedinamauricio92-sketch/zentra-cicd-demo`, con una etiqueta `sha-<commit completo>`. Así se puede relacionar cada imagen con el código que la generó.

El resumen de la ejecución y el archivo `image.json`, dentro del artifact `registry-evidence-<run_id>-<intento>`, guardan la etiqueta y el digest. El digest identifica el contenido exacto de la imagen y sirve para fijar la versión que se desplegará.

La publicación usa el `GITHUB_TOKEN` temporal de Actions. El permiso `packages: write` está asignado solo a ese trabajo; no hay contraseñas personales guardadas en el repo.

La [primera publicación](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47554393352) terminó correctamente, incluida la descarga y la prueba del contenedor dentro de GitHub Actions. El [paquete de GHCR es público](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/pkgs/container/zentra-cicd-demo): también lo descargué localmente con una configuración de Docker sin credenciales y comprobé que funciona.

Para ejecutar esa versión sin compilar el proyecto:

```sh
docker pull ghcr.io/danielmedinamauricio92-sketch/zentra-cicd-demo:sha-e96585162aa11bb2a38c61aa8c11aa96aa66d7f1
docker run --rm --name zentra-ghcr -p 127.0.0.1:8082:3000 ghcr.io/danielmedinamauricio92-sketch/zentra-cicd-demo:sha-e96585162aa11bb2a38c61aa8c11aa96aa66d7f1
```

Abrí [localhost:8082](http://localhost:8082). La imagen publicada es `linux/amd64`. Para detenerla, presioná `Ctrl+C` en la terminal donde está corriendo.

Las comprobaciones locales se hicieron con el digest guardado en [image.json](evidence/registry/image.json). Las cinco rutas probadas respondieron HTTP 200 y el proceso ejecutó con UID 1000. El contenedor de esa comprobación se detuvo al terminar.

Los archivos de esta etapa están en [evidence/registry](evidence/registry):

- [pull.txt](evidence/registry/pull.txt), [smoke.txt](evidence/registry/smoke.txt) y [runtime.txt](evidence/registry/runtime.txt): logs descargados del artifact de GitHub Actions.
- [pull-anonymous.txt](evidence/registry/pull-anonymous.txt): descarga local sin credenciales.
- [local-validation.txt](evidence/registry/local-validation.txt) y [local-runtime.txt](evidence/registry/local-runtime.txt): resultado y arranque de la imagen descargada.

## Crear el entorno con Terraform

El código está en [infra/terraform](infra/terraform). Usa Terraform 1.17.3 y el provider comunitario `tehcyx/kind` 0.13.0. El módulo [kind-cluster](infra/terraform/modules/kind-cluster) crea un nodo de control y, por defecto, un worker. Los nodos son contenedores Docker con Kubernetes 1.36.4.

Estos comandos son para PowerShell en Windows x64, desde la raíz del repo. Necesitás Docker Desktop iniciado y kubectl 1.36.x. El [instalador de Terraform](scripts/instalar-terraform.ps1) descarga la versión fijada desde HashiCorp, comprueba su SHA-256 y la guarda en `.tools`, sin modificar el PATH.

```powershell
./scripts/instalar-terraform.ps1
New-Item -ItemType Directory -Path .local -Force | Out-Null
./.tools/terraform.exe -chdir=infra/terraform init
./.tools/terraform.exe -chdir=infra/terraform fmt -check -recursive
./.tools/terraform.exe -chdir=infra/terraform validate
./.tools/terraform.exe -chdir=infra/terraform plan '-out=../../.local/cluster.tfplan'
./.tools/terraform.exe -chdir=infra/terraform apply '../../.local/cluster.tfplan'
```

Revisá el plan antes de ejecutar `apply`. En una instalación nueva debe proponer crear un recurso de cluster. Después de aplicar, una nueva ejecución de `plan` debe mostrar `No changes`.

En Linux o macOS, instalá Terraform 1.17.3 desde [HashiCorp](https://developer.hashicorp.com/terraform/install) y usá `terraform` en lugar de `./.tools/terraform.exe`. Los comandos de Terraform son los mismos; creá la carpeta `.local` con las herramientas de tu sistema.

### Variables

Los valores por defecto permiten levantar el entorno sin archivos adicionales. Para cambiarlos, copiá [terraform.tfvars.example](infra/terraform/terraform.tfvars.example) como `infra/terraform/terraform.tfvars` y editá los valores.

| Variable | Valor por defecto | Uso |
| --- | --- | --- |
| `cluster_name` | `zentra-local` | Nombre del cluster. |
| `worker_count` | `1` | Workers, entre 1 y 3 para esta demo local. |
| `http_port` | `8080` | Puerto local para el futuro acceso HTTP. |
| `https_port` | `8443` | Puerto local para el futuro acceso HTTPS. |
| `pod_cidr` | `10.244.0.0/16` | Red interna de los Pods. |
| `service_cidr` | `10.96.0.0/16` | Red interna de los Services. |
| `node_image` | Kubernetes `1.36.4`, con digest fijado | Imagen de los nodos. |

Las redes no pueden superponerse y los dos puertos deben ser distintos. La API y los puertos publicados escuchan solo en `127.0.0.1`. El puerto 8080 se conecta con el NodePort 30080 del Ingress. El 8443 queda reservado; HTTPS todavía no está configurado.

El provider recrea el cluster cuando cambia su configuración. Si cambiás workers, imagen, redes o puertos, revisá el plan: el reemplazo elimina lo que haya dentro del cluster.

### Estado y credenciales

El estado se guarda en `.local/terraform.tfstate` y las credenciales en `.local/kubeconfig`. El estado también contiene datos de acceso al cluster: no hay que subirlo ni compartirlo como evidencia. `.local`, `.tools`, los planes y los archivos `*.tfvars` están excluidos de Git y del contexto Docker.

El archivo `.terraform.lock.hcl` sí se guarda en Git, con la versión y los checksums del provider para Windows y Linux.

El provider no permite importar clusters creados a mano. El entorno inicial estaba vacío y se recreó desde Terraform. A partir de esta etapa se administra con los archivos de `infra/terraform`; [cluster.yaml](infra/kind/cluster.yaml) queda como referencia de la configuración manual inicial.

### Comprobar el cluster

Los comandos indican el archivo de credenciales y el contexto del proyecto. Si cambiaste `cluster_name`, reemplazá `kind-zentra-local` por `kind-<nombre>`.

```powershell
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local wait --for=condition=Ready nodes --all --timeout=180s
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local get nodes -o wide
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local get pods --all-namespaces
```

Los dos nodos deben aparecer como `Ready`. Para comprobar el DNS desde un pod temporal:

```powershell
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local apply -f infra/kind/comprobar-dns.yaml
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local wait --for=condition=complete job/comprobar-dns --timeout=150s
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local logs job/comprobar-dns
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local delete job comprobar-dns
```

El Job debe resolver `kubernetes.default.svc.cluster.local`. Esta comprobación pasó también sobre el cluster creado con Terraform; el Job se eliminó después de guardar el resultado.

### Evidencias de Terraform

Las comprobaciones del 5 de diciembre de 2026 quedaron guardadas en [evidence/terraform](evidence/terraform):

- [Validación](evidence/terraform/validacion.txt): configuración válida.
- [Plan inicial](evidence/terraform/plan-inicial.txt): un cluster por crear.
- [Aplicación](evidence/terraform/aplicacion.txt): recurso creado correctamente.
- [Segundo plan](evidence/terraform/plan-sin-cambios.txt): `No changes`.
- [Entradas inválidas](evidence/terraform/restricciones.txt): rechazo de workers inválidos, puertos repetidos y redes superpuestas, sin aplicar esos planes.
- [Nodos](evidence/terraform/nodos.txt) y [DNS](evidence/terraform/dns.txt): cluster disponible y resolución de nombres funcionando.

El workflow [Validar Terraform](.github/workflows/terraform.yml) revisa el formato y la configuración cuando cambian los archivos de Terraform. Usa el lockfile y no configura el backend ni crea infraestructura. El provisionamiento se ejecuta en el tercer trabajo de Zentra CI, después de publicar la imagen, y quedó validado junto con el despliegue y la limpieza.

La [primera ejecución en GitHub](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47557439599) pasó todos los controles. Sus datos están en [ejecucion-github.json](evidence/terraform/ejecucion-github.json).

![Formato y configuración de Terraform aprobados en GitHub Actions](evidence/terraform/validacion-github.jpg)

### Eliminar el entorno

Cuando no lo uses, podés liberar los recursos con:

```powershell
./.tools/terraform.exe -chdir=infra/terraform destroy
```

Revisá lo que propone Terraform antes de confirmar. Esto elimina los nodos y lo que se haya desplegado dentro del cluster. Conservá el estado local mientras el entorno exista, para que Terraform pueda administrarlo.

## Desplegar Zentra en Kubernetes

Con el cluster creado, ejecutá desde PowerShell:

```powershell
./scripts/desplegar-local.ps1
```

El script instala Traefik y metrics-server, aplica los manifiestos de [k8s/base](k8s/base) y espera a que los Deployments estén disponibles. Usa `.local/kubeconfig` y el contexto `kind-zentra-local`. Si elegiste otro nombre de cluster, pasá `-Context kind-<nombre>`.

Abrí [localhost:8080](http://localhost:8080), o el puerto HTTP que hayas configurado en Terraform. Este acceso es HTTP local. La demo usa la imagen pública de GHCR fijada al digest registrado en [image.json](evidence/registry/image.json).

```mermaid
flowchart LR
    Navegador["localhost:8080"] --> Puerto["NodePort 30080"]
    Puerto --> Traefik
    Traefik --> Servicio["Service zentra"]
    Servicio --> Pods["Pods de Zentra"]
```

| Archivo | Qué configura |
| --- | --- |
| [deployment.yaml](k8s/base/deployment.yaml) | Crea y mantiene los Pods. Incluye probes de arranque, disponibilidad y salud. |
| [service.yaml](k8s/base/service.yaml) | Expone los Pods dentro del cluster por el puerto 80. |
| [ingress.yaml](k8s/base/ingress.yaml) | Envía las rutas de la web al Service a través de Traefik. |
| [hpa.yaml](k8s/base/hpa.yaml) | Ajusta entre 2 y 4 réplicas según el uso de CPU. |

Cada pod solicita `100m` de CPU y `128Mi` de memoria, con límites de `500m` y `256Mi`. La aplicación ejecuta con UID 1000, sin permisos de root ni token de la API de Kubernetes. El sistema de archivos es de solo lectura, con volúmenes temporales para la caché y `/tmp`.

Traefik usa la versión 3.8.0. metrics-server usa los [manifiestos oficiales de la versión 0.9.1](https://github.com/kubernetes-sigs/metrics-server/releases/tag/v0.9.1), incluidos en el repo. Las imágenes de ambos componentes también están fijadas por digest.

El parche local de metrics-server agrega `--kubelet-insecure-tls` porque kind usa certificados autofirmados en sus kubelets. Este ajuste corresponde al laboratorio local; para otro entorno hay que configurar la CA de esos certificados. metrics-server proporciona las métricas de CPU del HPA. El monitoreo con Prometheus y Grafana se instala por separado, como se explica abajo.

### Comprobar el despliegue

```powershell
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local get deployments,pods,services,ingresses,hpa -n zentra
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local top pods -n zentra
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local logs -n zentra deployment/zentra
```

Al inicio deben quedar dos pods disponibles. El HPA puede mostrar CPU desconocida durante los primeros muestreos. En kind, el campo ADDRESS del Ingress puede quedar vacío: el acceso se hace por el NodePort publicado en localhost.

### Probar el HPA con carga local

El objetivo del HPA es un uso promedio de CPU del 60 % respecto de los `100m` solicitados por cada pod. Durante una carga puede mostrar más de 100 %: con estos requests, 300 % representa 300m de CPU.

Desde una terminal:

```sh
node scripts/probar-escalado.mjs 120 32
```

El script verifica que responda el catálogo de Zentra y genera pedidos durante 120 segundos, con 32 conexiones concurrentes. Está limitado a direcciones HTTP de localhost. Si cambiaste el puerto, configurá `ZENTRA_LOAD_URL` con la dirección local correspondiente.

En otra terminal podés observar el cambio:

```powershell
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local get hpa -n zentra --watch
```

El HPA puede aumentar hasta cuatro réplicas. Al retirar la carga espera una ventana de estabilización de 60 segundos antes de reducirlas y elimina como máximo una réplica cada 30 segundos. El Deployment omite `spec.replicas` para que reaplicar los manifiestos no sobrescriba el valor elegido por el HPA.

La prueba local del 5 de diciembre de 2026 registró 36.763 respuestas HTTP 200 y cero pedidos fallidos. El HPA pasó de 2 a 4 réplicas y, al retirar la carga, bajó a 3 y luego a 2. El seguimiento completo está en [escalado.txt](evidence/deployment/escalado.txt), y el resultado de la carga en [carga.txt](evidence/deployment/carga.txt).

También quedaron guardados el [log del despliegue](evidence/deployment/despliegue.txt), las [rutas comprobadas por Ingress](evidence/deployment/validacion-http.txt) y el [estado inicial de los recursos](evidence/deployment/estado-inicial.txt).

El 6 de diciembre se volvió a comprobar el entorno: dos pods disponibles, sin reinicios, métricas de CPU disponibles y respuesta HTTP 200 por el Ingress. El [estado final](evidence/deployment/estado-final.txt) y el [detalle del HPA](evidence/deployment/hpa-detalle.txt) incluyen esa comprobación. El detalle conserva los eventos históricos, incluidas las advertencias iniciales de métricas y dos errores transitorios de autorización; al consultarlo, el HPA mostraba `AbleToScale=True` y `ScalingActive=True`.

En el navegador también se comprobó el filtro Puma a través de `localhost:8080`:

![Catálogo filtrado por Puma, servido por el Ingress de Kubernetes](evidence/deployment/zentra-ingress.jpg)

### Despliegue de prueba en GitHub Actions

El pipeline usa los mismos archivos Terraform y Kubernetes. Crea un cluster llamado `zentra-ci-<run_id>` dentro de un runner Ubuntu de GitHub. Es un entorno temporal: no se conecta al cluster de tu computadora ni lo publica en internet.

La imagen se pasa por digest desde el trabajo de publicación. El script genera una configuración temporal de Kustomize en `.local/deployment`, que sustituye la imagen de la base por la recién publicada. Los archivos de `k8s/base` conservan su referencia de prueba local.

El trabajo ejecuta `init`, `validate`, `plan` y `apply`, despliega los componentes y llama a [verificar-despliegue.ps1](scripts/verificar-despliegue.ps1). Este script exige que la imagen coincida con la publicada, que haya suficientes pods Ready y que el HPA pueda leer métricas. También comprueba las cinco rutas HTTP y el UID 1000.

Los pasos de recolección y limpieza se ejecutan también si falla una comprobación. La limpieza intenta `terraform destroy` y comprueba que no queden nodos del cluster de esa ejecución. Si necesita recuperar nodos que hayan quedado sueltos, los identifica por la etiqueta del cluster. Los pushes nuevos a `main` esperan a que termine la ejecución activa para evitar interrumpir esta limpieza.

El artifact `deployment-evidence-<run_id>-<intento>` guarda los logs de creación, despliegue, comprobación y limpieza durante 30 días. El estado, el plan binario y el kubeconfig quedan fuera del artifact. La salida completa de `terraform destroy` se guarda solo en una carpeta privada del runner, porque el provider puede mostrar credenciales al describir el recurso que elimina.

La [ejecución validada](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47643921583) creó el cluster `zentra-ci-47643921583`, desplegó la imagen recién publicada, encontró dos pods Ready, obtuvo métricas del HPA y recibió HTTP 200 en las cinco rutas comprobadas. `terraform destroy` eliminó el recurso y la comprobación final encontró cero nodos de ese cluster.

Las evidencias están en [evidence/pipeline](evidence/pipeline): [plan](evidence/pipeline/terraform-plan.txt), [creación](evidence/pipeline/terraform-apply.txt), [despliegue](evidence/pipeline/despliegue.txt), [verificación](evidence/pipeline/verificacion.txt), [limpieza](evidence/pipeline/limpieza.txt) y [registro de la ejecución](evidence/pipeline/ejecucion.json).

![Pruebas, publicación y despliegue automático aprobados en GitHub Actions](evidence/pipeline/ejecucion-completa.jpg)

El detalle del tercer trabajo muestra también la creación y la eliminación del cluster:

![Pasos de provisionamiento, despliegue, comprobación y limpieza aprobados](evidence/pipeline/despliegue-y-limpieza.jpg)

Este pipeline entrega y comprueba la aplicación en un entorno temporal de pruebas. La siguiente sección describe los controles de seguridad incorporados después de esa ejecución.

## Monitoreo con Prometheus y Grafana

El monitoreo tiene tres componentes, definidos en [k8s/monitoring](k8s/monitoring): Prometheus 3.16.0, Grafana 13.3.2 y kube-state-metrics 2.20.0. Las imágenes están fijadas por digest.

Prometheus consulta cada 15 segundos sus propias métricas, el tráfico HTTP de Traefik y el estado de los objetos de Zentra. kube-state-metrics solo puede leer pods, deployments y HPA del namespace `zentra`; no recibe permisos para leer secretos. Prometheus y Grafana no montan credenciales de Kubernetes.

El dashboard **Zentra · Tráfico y Kubernetes** se carga desde [zentra.json](k8s/monitoring/zentra.json). Muestra fuentes disponibles, solicitudes por segundo, duración p95, códigos HTTP, réplicas disponibles, réplicas deseadas por el HPA y reinicios. Las métricas de tráfico se miden en Traefik; no son métricas internas del proceso de Next.js ni de CPU y memoria consumidas por cada pod.

### Instalar y abrir el monitoreo

Primero creá el cluster con Terraform y desplegá la aplicación. Después, desde la raíz del repo:

```powershell
./scripts/instalar-monitoreo.ps1
./scripts/verificar-monitoreo.ps1 -EvidenceDirectory .local/monitoring-check
```

La instalación genera una contraseña aleatoria y crea el Secret `grafana-admin`. Guarda una copia local en `.local/grafana-admin-password`, carpeta excluida de Git. Si el Secret ya existe, reutiliza la contraseña. No subas ese archivo ni capturas que lo muestren. La primera descarga puede tardar varios minutos; el script espera hasta diez minutos por deployment. Se puede ajustar con `-TimeoutSeconds`.

En una terminal, abrí el acceso local a Grafana:

```powershell
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local -n monitoring port-forward --address 127.0.0.1 service/grafana 3001:3000
```

Entrá a [localhost:3001](http://localhost:3001), con usuario `admin` y la contraseña del archivo local. El dashboard está en la carpeta **Zentra** y también se usa como inicio. La edición se hace en el JSON del repo, para conservar la misma configuración al reinstalar.

Para revisar las fuentes y hacer consultas directamente en Prometheus, ejecutá en otra terminal:

```powershell
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local -n monitoring port-forward --address 127.0.0.1 service/prometheus 9090:9090
```

Abrí [localhost:9090](http://localhost:9090) y consultá `up`. Deben aparecer los trabajos `prometheus`, `traefik` y `kube-state-metrics` con valor 1. Los servicios son internos: no hay Ingress ni NodePort para los paneles o el puerto de métricas de Traefik. Detené cada port-forward con `Ctrl+C`.

### Comprobar los datos

`verificar-monitoreo.ps1` envía 30 solicitudes al catálogo y una a una ruta inexistente. Mantiene un pequeño tráfico mientras consulta la API de Prometheus, hasta encontrar las tres fuentes UP, tráfico acumulado, tasa de solicitudes, latencia p95, al menos dos réplicas disponibles y métricas del HPA. También comprueba la salud de Grafana. Si faltan datos, falla.

Para ver movimiento sostenido en los gráficos podés usar una carga corta:

```sh
node scripts/probar-escalado.mjs 60 4
```

En CI se instala y comprueba este mismo monitoreo antes de DAST. Los resultados quedan en `monitoreo/metricas.json` dentro del artifact de despliegue. La contraseña, el kubeconfig y el estado de Terraform quedan fuera del artifact.

### Evidencias del monitoreo local

La comprobación del 6 de diciembre registró las tres fuentes UP, 110 solicitudes acumuladas, dos réplicas disponibles, dos deseadas por el HPA y la base de Grafana en estado `ok`. Son valores de esa comprobación, no objetivos de rendimiento. La latencia p95 es una estimación a partir de los buckets de Traefik.

Los datos están en [metricas-local.json](evidence/monitoring/metricas-local.json) y el estado de los deployments, pods y servicios en [recursos-local.txt](evidence/monitoring/recursos-local.txt).

![Dashboard de Grafana con fuentes, réplicas, reinicios y tráfico real](evidence/monitoring/grafana-resumen.jpg)

![Tráfico por código HTTP y evolución de las réplicas](evidence/monitoring/grafana-trafico-y-replicas.jpg)

![Las tres fuentes de Prometheus en estado UP](evidence/monitoring/prometheus-fuentes.jpg)

Durante la instalación se corrigió la etiqueta usada por las consultas: Traefik exporta el Service como `zentra-zentra-http@kubernetes`, porque su puerto se llama `http`. La [primera ejecución](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47673401651) falló al comprobar las métricas de tráfico. La limpieza se ejecutó igualmente y encontró [cero nodos restantes](evidence/monitoring/limpieza-tras-fallo.txt). También se amplió el tiempo para la primera descarga y se corrigió el guardado del listado de recursos en PowerShell.

La [ejecución corregida](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47674266329) pasó los cuatro trabajos. Su comprobación registró las tres fuentes UP, 39 solicitudes acumuladas, dos réplicas disponibles y dos deseadas por el HPA. Grafana respondió con su base en estado `ok`. Después pasaron DAST y la limpieza, que dejó cero nodos del cluster de CI.

Las evidencias de CI están en [instalacion-ci.txt](evidence/monitoring/instalacion-ci.txt), [verificacion-ci.txt](evidence/monitoring/verificacion-ci.txt), [metricas-ci.json](evidence/monitoring/metricas-ci.json), [recursos-ci.txt](evidence/monitoring/recursos-ci.txt), [limpieza-ci.txt](evidence/monitoring/limpieza-ci.txt) y [ejecucion.json](evidence/monitoring/ejecucion.json). La muestra de [consumo local](evidence/monitoring/consumo-local.txt) permite revisar también el uso de recursos de los componentes.

### Almacenamiento y recursos

Cada componente tiene requests y límites. Prometheus retiene hasta seis horas o 128 MB de bloques; su volumen temporal admite 512 MiB para contemplar el WAL y otros archivos. Grafana también usa almacenamiento temporal. Los datos se pierden al reemplazar los pods; las configuraciones y el dashboard se recuperan desde Git. Este laboratorio no implementa almacenamiento histórico, alta disponibilidad ni alertas automáticas.

Para quitar solo el monitoreo:

```powershell
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local delete -k k8s/monitoring
```

Para apagar el entorno completo, usá `terraform destroy` como se explica en la sección de Terraform. En CI la limpieza elimina también los recursos del monitoreo.

Referencias: [métricas de Traefik](https://doc.traefik.io/traefik/reference/install-configuration/observability/metrics/), [configuración de Prometheus](https://prometheus.io/docs/prometheus/latest/configuration/configuration/) y [provisionamiento de Grafana](https://grafana.com/docs/grafana/latest/administration/provisioning/).

## FinOps: controlar el consumo del laboratorio

El proyecto usa kind en Docker, sin contratar infraestructura cloud. Las medidas se comprueban en recursos reservados, límites y limpieza; no se calculan ahorros monetarios sin una factura o una tarifa real.

### Recursos y cuotas

Todos los contenedores de la aplicación y del monitoreo tienen requests y limits de CPU y memoria. El request reserva capacidad para el scheduler; el limit establece el máximo del contenedor. Las cuotas limitan lo que se puede admitir en cada namespace. No son un límite de facturación ni una reserva física de toda la cuota.

| Namespace | Máximo de pods | Requests CPU / memoria | Limits CPU / memoria |
| --- | --- | --- | --- |
| `zentra` | 6 | 600m / 768 MiB | 3 CPU / 1536 MiB |
| `monitoring` | 6 | 1 CPU / 1280 MiB | 3 CPU / 3 GiB |

Las cuotas están en [k8s/base/quota.yaml](k8s/base/quota.yaml) y [k8s/monitoring/quota.yaml](k8s/monitoring/quota.yaml). Dejan margen para las réplicas temporales de un rolling update, además de las cuatro réplicas máximas del HPA.

La [medición anterior de Grafana](evidence/monitoring/consumo-local.txt) registró 343 MiB, cerca del límite de 384 MiB. Se ajustó su request de memoria a 384 MiB y el límite a 512 MiB para dar margen al uso observado. Este ajuste aumenta la reserva; busca evitar reinicios por memoria, no presentar una reducción ficticia de consumo. Las otras asignaciones se conservaron para no extrapolar una medición de reposo a una prueba de carga.

### Escalado y almacenamiento

El HPA mantiene entre dos y cuatro réplicas de Zentra y reduce las réplicas cuando baja la carga. El recorrido de cuatro a dos ya quedó registrado en [las pruebas de escalado](evidence/deployment/escalado.txt) y en los gráficos de Grafana. Para la aplicación, esa bajada reduce los requests de 400m y 512 MiB a 200m y 256 MiB. El cálculo no incluye addons ni el control plane, y no equivale a una reducción del 50% en el costo total.

Se conserva un worker por defecto. Terraform permite elegir entre uno y tres; el HPA escala pods, no crea ni elimina nodos. Prometheus mantiene la retención de seis horas o 128 MB de bloques y el monitoreo usa volúmenes temporales, como se explica en su sección. Los artifacts de Actions vencen a los 30 días.

### Apagar lo que no se usa

En cada ejecución de `main`, el cluster de prueba se elimina con Terraform al terminar. El paso de limpieza usa `always()` y comprueba que no queden contenedores de ese cluster. La [validación de monitoreo](evidence/monitoring/limpieza-ci.txt) ya demostró cero nodos restantes; también se comprobó la limpieza después de una validación fallida.

El contenedor `zentra-demo`, usado en la primera prueba de Docker, quedó detenido porque la demo ahora se ejecuta en Kubernetes. La [evidencia del apagado](evidence/finops/duplicado-apagado.json) registra su imagen y sus estados antes y después. Se puede volver a iniciar con `docker start zentra-demo` si se quiere repetir esa prueba.

El cluster local se mantiene encendido durante la preparación de la entrega. No tiene un horario de apagado automático. Al terminar de usarlo, desde la raíz del repo:

```powershell
./.tools/terraform.exe -chdir=infra/terraform destroy
```

Terraform pedirá confirmar la eliminación. Se perderán los datos temporales de Prometheus y Grafana. El estado, el kubeconfig y la salida completa de destroy pueden contener credenciales: no se incluyen en las evidencias. Para reconstruirlo, repetí los pasos de Terraform, despliegue y monitoreo del README. Los port-forward se cierran con `Ctrl+C` en las terminales donde se iniciaron.

### Validar FinOps

Con aplicación y monitoreo instalados:

```powershell
./scripts/verificar-finops.ps1 -EvidenceDirectory .local/finops-check
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local get resourcequota -n zentra
kubectl --kubeconfig .local/kubeconfig --context kind-zentra-local get resourcequota -n monitoring
```

La comprobación exige cuotas activas, requests y limits en los deployments y un HPA entre dos y cuatro réplicas. También envía un pod con un request de 2 CPU usando `--dry-run=server`: la API debe rechazarlo por exceder `zentra-budget`. El pod nunca se crea ni descarga una imagen. Un rechazo por otro motivo no se toma como prueba válida.

La validación local y las muestras de consumo están en [presupuestos-local.json](evidence/finops/presupuestos-local.json), [consumo-zentra.txt](evidence/finops/consumo-zentra.txt) y [consumo-monitoring.txt](evidence/finops/consumo-monitoring.txt). CI ejecuta esta misma comprobación después de validar el monitoreo y antes de DAST.

La [ejecución 47676369150](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47676369150) pasó los cuatro trabajos, incluida la comprobación de FinOps. El pod de prueba fue rechazado por solicitar 2 CPU frente a una cuota de 600m, con 200m ya reservados por la aplicación. No se creó ningún recurso de esa prueba. Después pasaron DAST y `terraform destroy`, con cero nodos restantes del cluster temporal.

Los resultados están en [presupuestos-ci.json](evidence/finops/presupuestos-ci.json), [verificacion-ci.txt](evidence/finops/verificacion-ci.txt), [limpieza-ci.txt](evidence/finops/limpieza-ci.txt) y [ejecucion.json](evidence/finops/ejecucion.json). También se guardaron las muestras de consumo de [Zentra](evidence/finops/consumo-zentra-ci.txt) y del [monitoreo](evidence/finops/consumo-monitoring-ci.txt) en CI.

Referencias: [requests y limits en Kubernetes](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/) y [ResourceQuota](https://kubernetes.io/docs/concepts/policy/resource-quotas/).

## Análisis de seguridad

Antes de publicar una imagen, el trabajo `sast` revisa el código con Semgrep 1.188.0 y las dependencias con `npm audit`. Corre en pushes y pull requests. Semgrep usa el conjunto `p/owasp-top-ten` del registro oficial sobre `src`, `next.config.ts` y `scripts`. Cualquier hallazgo o error del análisis bloquea la publicación. No usa una cuenta ni un token de Semgrep. El conjunto de reglas se descarga en cada ejecución y puede recibir actualizaciones.

`npm audit` incluye las dependencias de desarrollo. El 6 de diciembre corregí ocho avisos, uno crítico, actualizando dependencias compatibles en el lockfile. La auditoría posterior informó cero vulnerabilidades conocidas.

Después de desplegar en Kubernetes, OWASP ZAP 2.17.1 recorre `http://127.0.0.1:8080` y realiza un análisis pasivo con `zap-baseline.py`. No es un pentest ni un escaneo activo completo. Ambas imágenes de análisis están fijadas por digest en el workflow.

DAST bloquea la ejecución si encuentra riesgo alto, errores del escáner o alguna de las alertas marcadas `FAIL` en [security/zap-rules.tsv](security/zap-rules.tsv). Entre ellas están la falta de CSP, de protección contra frames y de `nosniff`. El código 2 de ZAP indica advertencias: se acepta después de comprobar el informe con [scripts/revisar-dast.mjs](scripts/revisar-dast.mjs). No se usa `continue-on-error` ni se ignoran reglas. La limpieza del cluster corre aunque falle el análisis.

La aplicación envía CSP, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, Referrer-Policy y Permissions-Policy. La CSP conserva `unsafe-inline` para los scripts de hidratación de Next.js y los estilos del visor 3D. Es una limitación de esta demo estática; no debe confundirse con una política estricta basada en nonces. El entorno de prueba usa HTTP local y no demuestra una configuración TLS de producción.

El visor también necesita `wasm-unsafe-eval` para decodificar las texturas y conexiones a URLs `blob:` generadas en el navegador. Se comprobó la carga del modelo con sus texturas después de incorporar la CSP.

Los informes JSON y SARIF de SAST quedan en `sast-evidence-<run_id>-<intento>`. El HTML, JSON, log y código de salida de ZAP quedan en la carpeta `dast` del artifact de despliegue. Se conservan 30 días. Descargá el artifact y abrí `zap.html` para revisar cada alerta y las URLs afectadas.

Para repetir la revisión de dependencias:

```sh
npm ci --ignore-scripts
npm audit
```

Para repetir los dos analizadores con el mismo entorno, ejecutá el workflow `Zentra CI` desde Actions en `main`. El trabajo de despliegue crea su propio cluster temporal, analiza la aplicación y lo elimina. El detalle de los comandos y las versiones está en [.github/workflows/ci.yml](.github/workflows/ci.yml).

### Resultado y evidencias

La [ejecución 47646063677](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47646063677) aprobó los cuatro trabajos. Semgrep analizó 19 archivos y no encontró hallazgos ni errores; npm audit informó cero vulnerabilidades. ZAP terminó con código 2: cero reglas FAIL, tres identificadores de regla con advertencias y 65 reglas PASS.

El JSON de ZAP separa los hallazgos con más detalle que el resumen del log:

| Hallazgo | Riesgo | Revisión |
| --- | --- | --- |
| `script-src unsafe-inline` y `style-src unsafe-inline` | Medio: dos alertas | Limitación aceptada para la demo estática. Una política con nonces requiere cambiar la forma de renderizar. |
| Falta de COEP, COOP y CORP | Bajo: tres alertas | El laboratorio no configura aislamiento completo entre orígenes. Queda pendiente para un despliegue de producción. |
| Contenido almacenable y no almacenable | Informativo: dos alertas | Se revisó el contexto: catálogo público, recursos estáticos y rutas inexistentes; sin datos personales ni sesiones. |

Los archivos públicos están en [evidence/security](evidence/security): [Semgrep](evidence/security/semgrep.json), [auditoría npm](evidence/security/npm-audit.json), [ZAP JSON](evidence/security/zap.json), [informe HTML para descargar y abrir](evidence/security/zap.html), [log](evidence/security/zap.txt) y [limpieza del cluster](evidence/security/limpieza.txt). No se eliminaron advertencias del informe para obtener un resultado aprobado.

![Visor 3D con texturas después de aplicar la CSP](evidence/security/visor-con-csp.jpg)

![Cuatro trabajos aprobados, incluido SAST](evidence/security/pipeline-aprobado.jpg)

![Análisis ZAP y eliminación del cluster aprobados](evidence/security/dast-y-limpieza.jpg)

Referencias: [CLI de Semgrep](https://semgrep.dev/docs/cli-reference), [ZAP Baseline y códigos de salida](https://www.zaproxy.org/docs/docker/baseline-scan/) y [CSP en Next.js](https://nextjs.org/docs/app/guides/content-security-policy).

## Capturas de las validaciones

Las capturas se tomaron el 5 de diciembre de 2026. Los logs y enlaces permiten revisar los resultados además de las imágenes.

### CI detectando una foto rota

En la rama `codex/ci-failure-demo` cambié la ruta de la foto del producto `z0` por una inexistente. La prueba que revisa las fotos falló y el build no se ejecutó. El cambio incorrecto no se llevó a `main`.

[Ejecución fallida](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47552661795) - commit `d324b67`.

![Prueba fallida y compilación omitida](evidence/ci/fallo-pruebas.jpg)

### CI después de corregir la ruta

Restauré la foto original y volví a subir el cambio. Las pruebas y el build pasaron, sin cambiar el workflow ni desactivar controles.

[Ejecución corregida](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47552777785) - commit `408a108`.

![Pruebas y compilación aprobadas](evidence/ci/correccion-exitosa.jpg)

Los datos de ambas ejecuciones están en [failure-and-recovery.json](evidence/ci/failure-and-recovery.json). La [primera ejecución de CI en main](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47552219164) también quedó registrada en [first-run.json](evidence/ci/first-run.json).

### La demo en Docker

Catálogo abierto en `localhost:8081`, servido por el contenedor `zentra-demo` con la imagen `zentra-cicd-demo:local`.

![Catálogo funcionando en Docker](evidence/docker/demo-ejecutandose.jpg)

### Imagen publicada en GHCR

La ejecución muestra los dos trabajos aprobados: primero las pruebas y el build, después la publicación y la comprobación de la imagen.

![Pruebas y publicación de la imagen aprobadas en GitHub Actions](evidence/registry/publicacion-aprobada.jpg)

El paquete aparece como público y muestra las etiquetas de los commits publicados.

![Paquete público de Zentra en GitHub Container Registry](evidence/registry/imagen-publica.jpg)

## Seguridad y tareas pendientes

La auditoría completa de npm dio cero vulnerabilidades conocidas el 6 de diciembre de 2026. SAST y DAST se ejecutaron; las advertencias de DAST están documentadas arriba. Todavía no se hizo un análisis de vulnerabilidades de la imagen base.

Falta preparar el informe final y el enlace de entrega.

## Entrega final

El informe reunirá la configuración, las instrucciones y las evidencias del pipeline completo. Se entregará como `PF+MEDINA.pdf` o mediante un enlace de Google Docs, con acceso para el evaluador. El informe y el enlace de Drive todavía están pendientes.

## Recursos usados

Las fotos vienen del catálogo original de Zentra. El modelo 3D Materials Variants Shoe es de Shopify (2021), con licencia [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [Modelo original](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/MaterialsVariantsShoe).
