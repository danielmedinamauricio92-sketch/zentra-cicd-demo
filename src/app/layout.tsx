import type { Metadata } from "next";
import Link from "next/link";
import "./catalog.css";

export const metadata: Metadata = {
  title: "Zentra · Catálogo de zapatillas",
  description: "Selección de zapatillas Vans y Puma de Zentra.",
};

export default function Layout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="es-AR">
      <body>
        <nav className="site-nav" aria-label="Navegación principal">
          <Link href="/">Zentra · Catálogo</Link>
          <Link href="/vista-3d">Vista 3D</Link>
        </nav>
        {children}
      </body>
    </html>
  );
}
