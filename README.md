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
| Kubernetes: Deployment, Service, Ingress y HPA | Pendiente. |
| SAST y DAST | Pendiente. |
| Prometheus y Grafana | Pendiente. |
| FinOps: límites, escalado y apagado de recursos | Pendiente. |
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

El archivo [ci.yml](.github/workflows/ci.yml) define dos trabajos:

1. **Tests and production build:** instala las dependencias con `npm ci`, corre las pruebas y compila. Se ejecuta en cada push y pull request.
2. **Publish and verify GHCR image:** si el primero pasa y la rama es `main`, construye la imagen y la publica en GHCR. Después la descarga, levanta un contenedor temporal y comprueba las rutas y el usuario. Al terminar elimina ese contenedor.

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

Las redes no pueden superponerse y los dos puertos deben ser distintos. La API y los puertos publicados escuchan solo en `127.0.0.1`. Los puertos 8080 y 8443 se conectan con los NodePorts 30080 y 30443; el Ingress todavía está pendiente.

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

El Job debe resolver `kubernetes.default.svc.cluster.local`. Esta comprobación pasó también sobre el cluster creado con Terraform; el Job se eliminó después de guardar el resultado. Zentra todavía no está desplegada en Kubernetes.

### Evidencias de Terraform

Las comprobaciones del 5 de diciembre de 2026 quedaron guardadas en [evidence/terraform](evidence/terraform):

- [Validación](evidence/terraform/validacion.txt): configuración válida.
- [Plan inicial](evidence/terraform/plan-inicial.txt): un cluster por crear.
- [Aplicación](evidence/terraform/aplicacion.txt): recurso creado correctamente.
- [Segundo plan](evidence/terraform/plan-sin-cambios.txt): `No changes`.
- [Entradas inválidas](evidence/terraform/restricciones.txt): rechazo de workers inválidos, puertos repetidos y redes superpuestas, sin aplicar esos planes.
- [Nodos](evidence/terraform/nodos.txt) y [DNS](evidence/terraform/dns.txt): cluster disponible y resolución de nombres funcionando.

El workflow [Validar Terraform](.github/workflows/terraform.yml) revisa el formato y la configuración cuando cambian los archivos de Terraform. Usa el lockfile y no configura el backend ni crea infraestructura. La ejecución del provisionamiento dentro del pipeline queda pendiente para la integración con el despliegue.

La [primera ejecución en GitHub](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47557439599) pasó todos los controles. Sus datos están en [ejecucion-github.json](evidence/terraform/ejecucion-github.json).

![Formato y configuración de Terraform aprobados en GitHub Actions](evidence/terraform/validacion-github.jpg)

### Eliminar el entorno

Cuando no lo uses, podés liberar los recursos con:

```powershell
./.tools/terraform.exe -chdir=infra/terraform destroy
```

Revisá lo que propone Terraform antes de confirmar. Esto elimina los nodos y lo que se haya desplegado dentro del cluster. Conservá el estado local mientras el entorno exista, para que Terraform pueda administrarlo.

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

La consulta `npm audit --omit=dev` dio cero vulnerabilidades conocidas en las dependencias de producción el 5 de diciembre de 2026. La instalación completa sí reportó avisos en las dependencias de desarrollo, que todavía hay que revisar. Tampoco se hicieron aún los análisis SAST, DAST ni el análisis de la imagen base.

Falta desplegar Zentra con los manifiestos de Kubernetes, conectar Prometheus y Grafana, y configurar las medidas de FinOps. Cuando estén probados, este README incluirá los comandos para levantar el entorno de pruebas, validar el despliegue, consultar las métricas y apagar los recursos.

## Entrega final

El informe reunirá la configuración, las instrucciones y las evidencias del pipeline completo. Se entregará como `PF+MEDINA.pdf` o mediante un enlace de Google Docs, con acceso para el evaluador. El informe y el enlace de Drive todavía están pendientes.

## Recursos usados

Las fotos vienen del catálogo original de Zentra. El modelo 3D Materials Variants Shoe es de Shopify (2021), con licencia [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [Modelo original](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/MaterialsVariantsShoe).
