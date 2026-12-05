import Link from "next/link";
import ShoeViewer from "@/components/demos/ShoeViewer";

export default function View3D() {
  return (
    <main>
      <Link href="/">← Volver al catálogo</Link>
      <h1>Vista 3D</h1>
      <ShoeViewer />
    </main>
  );
}
