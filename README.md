# Zentra · Catálogo de zapatillas

Demo de frontend con fotografías locales, precios de referencia y un visor 3D opcional. Funciona sin API ni base de datos.

## Cómo se preparó la entrega

1. Se separó la demo de Zentra del ecommerce original y se inicializó un repositorio Git propio. La ruta `/` muestra el catálogo de Vans y Puma.
2. Se copiaron los datos de muestra a `src/data/zentraDemoProducts.json` y los recursos locales a `public/demos/`. Las tarjetas se generan a partir de ese JSON.
3. Se reutilizó el visor de calzado con `@google/model-viewer`. La foto de referencia se muestra primero y el GLB se carga al pulsar **Activar vista 3D**. Los tres acabados pertenecen al modelo de muestra.
4. Se aplicó Aurora Pastel mediante variables de CSS en `src/app/catalog.css`. Los fondos claros conservan el color original de las fotos y el violeta oscuro da contraste a los textos y controles.
5. Se creó un Dockerfile de dos etapas. La primera instala las versiones del lockfile con `npm ci`, ejecuta Vitest y compila Next.js. La segunda copia la compilación, las dependencias de ejecución y los recursos locales, y arranca como usuario `node`.

## Paleta Aurora Pastel

El encabezado de navegación comparte la paleta entre el catálogo, las fichas y la vista 3D.

| Color | Hex | Uso |
| --- | --- | --- |
| Lavanda | `#E9D5FF` | Inicio del degradado y controles de acabados |
| Rosa | `#FFB5D7` | Centro del degradado |
| Durazno | `#FFD6A5` | Final del degradado |
| Menta | `#B5EAD7` | Fondo de la sección 3D |
| Blanco suave | `#FAFAFA` | Fondo general y superficies de imagen |

Para editar los colores, cambiá las variables del bloque `:root`. Los tonos auxiliares `#281B37` y `#542B78` se usan para texto, controles activos y foco de teclado. La grilla se adapta al espacio disponible y el visor pasa a una columna en pantallas angostas.

## Ejecutar con Docker

```sh
docker build -t zentra-demo .
docker run --rm -p 127.0.0.1:8081:3000 zentra-demo
```

Abrí http://localhost:8081. La construcción de la imagen ejecuta las pruebas antes de compilar Next.js.

Para volver a probar un cambio de código, detené el contenedor con **Ctrl+C**, reconstruí la imagen y volvé a ejecutar el comando `docker run`.

## Verificación

El catálogo en `/` filtra por marca en el navegador. Cada tarjeta abre una ficha en `/zapatillas/[id]`, generada durante la compilación a partir del JSON local. La página `/vista-3d` contiene el visor de referencia. Las tres rutas se sirven desde el mismo contenedor.

Con Node.js 22, también podés correr las comprobaciones sin Docker.

```sh
npm ci
npm run test:demos
npm run build
```

Las pruebas cubren el filtro de marca y los enlaces a fichas, la existencia de las fotos, el estado alternativo ante una imagen fallida, los tres acabados del GLB y la activación del visor bajo demanda. Para revisar la entrega en el navegador, filtrá por marca, abrí una ficha y seguí el enlace a la vista 3D. Probá rotar el modelo y cambiar de acabado.

## Validación de la base para CI/CD

El 5 de diciembre de 2026 se actualizó Next.js de la versión instalada 16.4.2
a 16.4.5 para corregir los avisos de seguridad detectados por npm. Se fijaron
las versiones de `next` y `eslint-config-next` y se actualizó el lockfile.

Comprobaciones ejecutadas después de la actualización:

- `npm run test:demos`: 5 pruebas aprobadas.
- `npm run build`: compilación de producción y generación de páginas correctas.
- `npm audit --omit=dev`: 0 vulnerabilidades conocidas en dependencias de producción
  al momento de la consulta. Esta auditoría no reemplaza SAST ni DAST.

La imagen Docker todavía debe construirse y probarse con Docker Desktop en ejecución.

## Créditos de los recursos

Las fotos provienen del catálogo original de Zentra. El modelo 3D de referencia Materials Variants Shoe es de Shopify (2021) y se distribuye bajo [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [Modelo y captura originales](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/MaterialsVariantsShoe)
