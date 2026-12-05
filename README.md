# Zentra | Proyecto final de CI/CD

Aplicación de demostración utilizada para implementar y validar un pipeline de integración y entrega continuas. Zentra es un catálogo de zapatillas desarrollado con Next.js, React y TypeScript. Incluye filtros por marca, fichas de productos y un visor 3D opcional. Los datos y recursos están incluidos en el repositorio; no requiere API, base de datos ni credenciales para ejecutar la aplicación.

Repositorio público: [zentra-cicd-demo](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo).

## Alcance y estado de la entrega

El proyecto se desarrolla por etapas. La siguiente tabla distingue los componentes disponibles de los requisitos que todavía deben implementarse y validarse.

| Requisito | Implementación y estado |
| --- | --- |
| Aplicación y repositorio independiente | Disponible: código, recursos locales y pruebas automatizadas. |
| Docker multi-stage | Validado: imagen con salida standalone, pruebas y compilación durante el build, ejecución sin root y comprobaciones HTTP. |
| Terraform | Pendiente: infraestructura parametrizable y organizada en módulos. |
| Pipeline CI/CD | CI validado. Publicación y verificación de imágenes en GHCR configuradas, pendientes de su primera ejecución. Provisionamiento y despliegue pendientes. |
| Kubernetes | Pendiente: Deployment, Service, Ingress y HPA. |
| SAST y DAST | Pendiente: análisis estático y análisis de la aplicación desplegada. |
| Prometheus y Grafana | Pendiente: recolección de métricas y dashboards. |
| FinOps | Pendiente: límites de recursos, escalado y apagado o eliminación de recursos sin uso. |
| Evidencias e informe final | Pendiente: logs, capturas y enlaces verificables de la ejecución completa. |

El entorno previsto es Kubernetes local, sin contratar servicios cloud. La configuración de Terraform y su correspondencia con los requisitos de infraestructura se documentarán cuando se implementen.

## Requisitos para ejecutar la aplicación

- Git.
- Node.js 22 y npm para ejecutar sin contenedores.
- Docker Desktop con el motor Linux iniciado para construir y ejecutar la imagen.
- Acceso a internet durante la instalación de dependencias y la descarga de imágenes base.

## Ejecución local

```sh
git clone https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo.git
cd zentra-cicd-demo
npm ci
npm run dev
```

Abrir [http://localhost:3000](http://localhost:3000). No es necesario crear un archivo `.env`.

## Pruebas y compilación de producción

Desde la raíz del repositorio:

```sh
npm run test:demos
npm run build
```

Las pruebas verifican el filtro por marca, los enlaces a las fichas, la existencia de las fotografías, el comportamiento ante imágenes fallidas y la configuración y activación del visor 3D. La compilación genera las páginas y el servidor standalone de producción. Para desarrollo local se utiliza `npm run dev`; para ejecutar el servidor de producción con sus recursos estáticos, utilizar la imagen Docker descrita a continuación.

Para consultar vulnerabilidades conocidas en las dependencias de producción:

```sh
npm audit --omit=dev
```

Esta auditoría de dependencias es un control complementario; no reemplaza los análisis SAST y DAST requeridos por la actividad.

## Construcción y ejecución con Docker

```sh
docker build -t zentra-cicd-demo:local .
docker run --rm --name zentra-demo -p 127.0.0.1:8081:3000 zentra-cicd-demo:local
```

Esperar el mensaje `Ready` en los logs y abrir [http://localhost:8081](http://localhost:8081). Para detener el contenedor, presionar `Ctrl+C` en la terminal donde se está ejecutando. Si está en segundo plano, utilizar `docker stop zentra-demo`.

El Dockerfile utiliza dos etapas:

1. **Construcción:** instala las dependencias con `npm ci`, ejecuta las pruebas, compila la aplicación y elimina las dependencias de desarrollo.
2. **Ejecución:** copia el servidor standalone y las dependencias que Next.js identifica como necesarias, junto con los archivos estáticos y los recursos públicos. Arranca con `node server.js` como usuario `node`, sin privilegios de root, en el puerto 3000.

El archivo `.dockerignore` excluye dependencias locales, compilaciones anteriores, archivos de entorno, historial Git y evidencias del contexto de construcción.

En la validación local, la imagen pasó de 1.313.084.850 a 469.463.351 bytes al utilizar standalone, una reducción aproximada del 64 %. Estos tamaños corresponden a las imágenes locales inspeccionadas; no representan el tamaño comprimido de descarga desde un registry.

## Validación funcional y del contenedor

Con la aplicación en ejecución:

1. Abrir `/` y comprobar que se muestran las tarjetas con sus imágenes.
2. Filtrar por marca y abrir una ficha en `/zapatillas/[id]` desde el catálogo.
3. Abrir `/vista-3d`, activar el visor y comprobar la rotación y los acabados.

Cuando se ejecute con Docker, consultar desde otra terminal:

```sh
docker ps --filter name=zentra-demo
docker logs zentra-demo
```

El contenedor debe permanecer en ejecución y servir las rutas anteriores. Se verificaron respuestas HTTP 200 para `/`, `/vista-3d`, `/zapatillas/z0`, una fotografía, el modelo GLB y un archivo JavaScript. También se comprobó que el proceso se ejecuta con UID 1000 (`node`). Estas comprobaciones validan el arranque y la entrega de recursos; no sustituyen una revisión visual o interactiva completa del visor 3D.

## Integración continua con GitHub Actions

El workflow [Zentra CI](.github/workflows/ci.yml) se ejecuta en cada push y pull request. También se puede iniciar manualmente desde [Actions](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/workflows/ci.yml), mediante **Run workflow**.

En un runner Ubuntu con Node.js 22 realiza los siguientes controles:

1. Descarga el código e instala las versiones del lockfile con `npm ci`.
2. Ejecuta `npm run test:demos`.
3. Compila la aplicación con `npm run build`.
4. Conserva los logs disponibles como un artifact `ci-logs-<run_id>-<intento>` durante 30 días, incluso si falla una prueba o el build.

Los comandos se ejecutan con Bash y propagación de errores en los pipes: guardar la salida con `tee` no oculta una falla de npm. Si falla una instalación o una prueba, los pasos posteriores de validación no continúan. El workflow tiene permisos de lectura sobre el código, no requiere secretos y utiliza las acciones fijadas a un commit específico.

Para validar una ejecución, abrir **Actions > Zentra CI**, seleccionar el commit y comprobar que el trabajo **Tests and production build** termina correctamente. Sus pasos permiten revisar el resultado de las pruebas y la compilación; los logs también se pueden descargar desde **Artifacts**. La [primera ejecución validada](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47552219164), correspondiente al commit `8b1d422`, terminó con resultado `success`.

No hay una regla de protección de rama configurada por este archivo; un workflow fallido por sí solo no impide fusionar cambios.

## Publicación de imágenes en GHCR

El trabajo **Publish and verify GHCR image** depende de que **Tests and production build** termine correctamente. Solo publica imágenes en pushes a `main` o ejecuciones manuales sobre esa rama. Las pull requests y las demás ramas ejecutan CI sin publicar.

El registry utilizado es `ghcr.io/danielmedinamauricio92-sketch/zentra-cicd-demo`. Cada imagen recibe la etiqueta `sha-<SHA completo del commit>`. El resumen del trabajo y el artifact `registry-evidence-<run_id>-<intento>` registran también el digest de la imagen. Para identificar exactamente un artefacto desplegable, utilizar la referencia `ghcr.io/danielmedinamauricio92-sketch/zentra-cicd-demo@sha256:<digest>`.

La autenticación utiliza el `GITHUB_TOKEN` temporal del workflow. El permiso `packages: write` está limitado al trabajo que publica. No requiere agregar contraseñas ni tokens personales a los archivos del repositorio.

Después del push, el mismo trabajo descarga la imagen por digest, inicia un contenedor temporal, comprueba respuestas HTTP 200 en las rutas principales y verifica que el UID sea 1000. Al terminar, guarda las evidencias y elimina el contenedor de prueba.

La primera publicación todavía está pendiente de validación. La visibilidad del paquete GHCR se administra por separado de la del repositorio: una imagen privada requiere autenticación para descargarse. Se documentará la visibilidad efectiva al validar la publicación.

## Entorno de pruebas y despliegue automatizado

Pendiente de implementación. Esta sección se completará con los requisitos de herramientas, variables y secretos, comandos de Terraform, publicación de la imagen, aplicación de manifiestos Kubernetes y validación del rollout, Service, Ingress y HPA.

Actualmente no hay infraestructura ni despliegues Kubernetes definidos en este repositorio.

## Validación del monitoreo y optimización de costos

Pendiente de implementación. Se documentarán el acceso a Prometheus y Grafana, las métricas recolectadas, la comprobación de los targets y los dashboards. También se incluirán instrucciones para comprobar el escalado y apagar o eliminar los recursos del entorno de pruebas.

## Evidencias de funcionamiento

Comprobaciones locales realizadas el 5 de diciembre de 2026 con Next.js 16.4.5:

| Comprobación | Resultado observado |
| --- | --- |
| `npm run test:demos` | 5 pruebas aprobadas. |
| `npm run build` | Compilación y generación de páginas completadas correctamente. |
| `npm audit --omit=dev` | 0 vulnerabilidades conocidas reportadas en dependencias de producción en esa consulta. |

Evidencias de la imagen Docker validada el 5 de diciembre de 2026:

- [Log de construcción](evidence/docker/build.txt): pruebas, compilación, eliminación de dependencias de desarrollo y creación de la imagen.
- [Log de arranque](evidence/docker/runtime.txt): servidor standalone iniciado correctamente.
- [Validación HTTP e inspección](evidence/docker/validation.txt): rutas y recursos con respuesta 200, usuario sin root, identificador y tamaño de la imagen.

La instalación completa, que incluye herramientas de desarrollo, reportó avisos de seguridad durante la primera construcción. Después de eliminar esas dependencias, npm reportó cero vulnerabilidades conocidas en las dependencias de producción. La revisión de las herramientas de desarrollo queda pendiente para la etapa de seguridad; no se considera validada la seguridad completa del proyecto ni de la imagen base.

Evidencias de integración continua:

- [Ejecución de Zentra CI aprobada](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47552219164): instalación, pruebas y compilación exitosas en GitHub Actions.
- [Artifact con logs](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47552219164/artifacts/15946116848): `ci-logs-47552219164-1`, con vencimiento el 4 de enero de 2027; GitHub puede solicitar inicio de sesión para descargarlo.
- [Registro de la ejecución](evidence/ci/first-run.json): estado, commit, fechas e identificador del artifact obtenidos de la API de GitHub.

### Capturas de las validaciones

Capturas reales tomadas el 5 de diciembre de 2026. Los resultados del CI corresponden a una demostración en la rama `codex/ci-failure-demo`; el error intencional no se incorporó a `main`.

**Detección de un error:** en el commit `d324b67` se cambió la fotografía del producto `z0` por una ruta inexistente. La prueba de existencia de recursos falló, la compilación se omitió y el paso de conservación de logs se ejecutó correctamente. [Ver ejecución fallida](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47552661795).

![CI fallido: pruebas en rojo, compilación omitida y logs conservados](evidence/ci/fallo-pruebas.jpg)

**Recuperación después de corregir el error:** el commit `408a108` restauró la ruta original de la fotografía. Las pruebas y la compilación pasaron sin alterar el workflow ni desactivar controles. [Ver ejecución exitosa](https://github.com/danielmedinamauricio92-sketch/zentra-cicd-demo/actions/runs/47552777785). Los estados de los pasos y los artifacts de ambos casos están registrados en [la evidencia de falla y recuperación](evidence/ci/failure-and-recovery.json).

![CI corregido: pruebas y compilación aprobadas](evidence/ci/correccion-exitosa.jpg)

**Aplicación ejecutándose en Docker:** catálogo servido desde `http://localhost:8081` por el contenedor `zentra-demo`, con la imagen `zentra-cicd-demo:local`. La captura muestra la interfaz y los recursos del catálogo; las comprobaciones HTTP y de usuario del contenedor se encuentran en [validation.txt](evidence/docker/validation.txt).

![Catálogo de Zentra servido por el contenedor Docker local](evidence/docker/demo-ejecutandose.jpg)

Faltan la imagen publicada, el despliegue Kubernetes, los resultados SAST/DAST y las capturas de métricas. Se incorporarán al validar cada componente.

## Informe de entrega

El informe final deberá incluir la arquitectura, los pasos de implementación, las configuraciones, las instrucciones de reproducción y las evidencias verificables. Se entregará como PDF con el nombre `PF+MEDINA.pdf` o mediante una URL de Google Docs, según el formato solicitado. El enlace compartido debe permitir el acceso al evaluador.

El informe final y su enlace de Google Drive todavía no están disponibles. El proyecto no está listo para entregar hasta completar y validar los requisitos pendientes.

## Créditos

Las fotografías provienen del catálogo original de Zentra. El modelo 3D de referencia Materials Variants Shoe es de Shopify (2021), distribuido bajo [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [Recurso original](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/MaterialsVariantsShoe).
