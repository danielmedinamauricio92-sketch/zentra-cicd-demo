import Image from "next/image";
import Link from "next/link";
import { notFound } from "next/navigation";
import products from "@/data/zentraDemoProducts.json";
import { price } from "@/data/catalog";

export const dynamicParams = false;

export function generateStaticParams() {
  return products.map(({ id }) => ({ id }));
}

export default async function ShoeDetail({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const product = products.find((item) => item.id === id);
  if (!product) notFound();

  return (
    <main>
      <Link href="/">← Volver al catálogo</Link>
      <article className="shoe-detail">
        <div className="product-image">
          <Image src={product.image} alt={product.name} fill unoptimized
            sizes="(max-width: 700px) 90vw, 50vw" />
        </div>
        <div className="detail-copy">
          <p className="eyebrow">{product.category}</p>
          <h1>{product.name}</h1>
          <p>{price.format(product.price)}</p>
          <p>{product.note}</p>
          <Link href="/vista-3d">Explorar el modelo 3D de referencia</Link>
        </div>
      </article>
    </main>
  );
}
