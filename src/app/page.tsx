import CatalogGrid from "@/components/CatalogGrid";

export default function Catalog() {
  return (
    <main>
      <header>
        <p className="eyebrow">Zentra · Vans / Puma</p>
        <h1>Catálogo de zapatillas</h1>
        <p>Selección de calzado urbano con precios de referencia.</p>
      </header>
      <CatalogGrid />
    </main>
  );
}
