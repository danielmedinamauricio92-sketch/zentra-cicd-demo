"use client";

import DemoPhoto from "./DemoPhoto";
import "./shoe-viewer.css";
import { useEffect, useRef, useState } from "react";

type ModelElement = HTMLElement & { variantName: string };
const variants = [
  { name: "Beach", value: "beach" },
  { name: "Midnight", value: "midnight" },
  { name: "Street", value: "street" },
];

export default function ShoeViewer() {
  const [active, setActive] = useState(false);
  const [loading, setLoading] = useState(false);
  const [ready, setReady] = useState(false);
  const [error, setError] = useState("");
  const [variant, setVariant] = useState("beach");
  const viewer = useRef<ModelElement>(null);
  useEffect(() => {
    const element = viewer.current;
    if (!active || !element) return;
    const loaded = () => {
      setReady(true);
      setLoading(false);
    };
    const failed = () => {
      setLoading(false);
      setError(
        "Este navegador no pudo mostrar el 3D. Podés seguir viendo la imagen de referencia.",
      );
    };
    element.addEventListener("load", loaded);
    element.addEventListener("error", failed);
    return () => {
      element.removeEventListener("load", loaded);
      element.removeEventListener("error", failed);
    };
  }, [active]);
  async function activate() {
    setError("");
    setLoading(true);
    try {
      await import("@google/model-viewer");
      setActive(true);
    } catch {
      setLoading(false);
      setError(
        "No se pudo cargar el visor. La fotografía de referencia sigue disponible.",
      );
    }
  }
  return (
    <section className="demo-three" aria-labelledby="shoe-viewer-title">
      <div className="demo-three-copy">
        <p className="demo-eyebrow">Exploración de producto · 3D real</p>
        <h2 id="shoe-viewer-title">
          El detalle,
          <br />
          desde otro ángulo.
        </h2>
        <p>
          Arrastrá para girar el calzado y probá sus tres acabados. El modelo se
          carga cuando lo activás.
        </p>
        <p className="demo-footnote">
          Modelo de referencia: no representa un producto Vans o Puma del
          catálogo, ni sus colores disponibles.
        </p>
        <a
          href="https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/MaterialsVariantsShoe"
          target="_blank"
          rel="noopener noreferrer"
        >
          Modelo © Shopify, 2021 · CC BY 4.0 ↗
        </a>
      </div>
      <div>
        <div className="demo-three-stage">
          {(!ready || error) && (
            <DemoPhoto
              src="/demos/models/shoe-poster.png"
              alt="Calzado de referencia del visor tridimensional"
              sizes="(max-width: 700px) 95vw, 55vw"
              fit="contain"
            />
          )}
          {active && !error && (
            <model-viewer
              ref={viewer}
              src="/demos/models/shoe.glb"
              alt="Modelo 3D de calzado de referencia. Arrastrá o usá las flechas del teclado para girarlo."
              camera-controls
              disable-zoom
              touch-action="pan-y"
              camera-orbit="35deg 75deg auto"
              interaction-prompt="none"
              variant-name={variant}
              exposure="1"
              shadow-intensity="0.7"
              style={{
                width: "100%",
                height: "100%",
                position: "absolute",
                inset: 0,
                opacity: ready ? 1 : 0,
              }}
            />
          )}
          {!active && (
            <button
              className="demo-button demo-three-activate"
              disabled={loading}
              onClick={activate}
            >
              {loading ? "Preparando visor…" : "Activar vista 3D ↗"}
            </button>
          )}
          {active && loading && !error && (
            <span className="demo-three-loading" role="status">
              Cargando modelo 3D…
            </span>
          )}
          {error && active && (
            <button
              className="demo-button demo-three-activate"
              onClick={() => {
                setActive(false);
                setReady(false);
                setLoading(false);
                setError("");
                setVariant("beach");
              }}
            >
              Volver a la imagen
            </button>
          )}
        </div>
        <div
          className="demo-three-variants"
          aria-label="Acabados del modelo de referencia"
        >
          {variants.map((value) => (
            <button
              key={value.value}
              disabled={!ready || !!error}
              aria-pressed={variant === value.value}
              onClick={() => {
                if (viewer.current) viewer.current.variantName = value.value;
                setVariant(value.value);
              }}
            >
              {value.name}
            </button>
          ))}
        </div>
        <p role="status" className="demo-footnote">
          {error ||
            (ready
              ? "Arrastrá para girar. Con teclado: enfocá el modelo y usá las flechas."
              : "Visor opcional · modelo de 7,8 MB · sin reproducción automática")}
        </p>
      </div>
    </section>
  );
}
