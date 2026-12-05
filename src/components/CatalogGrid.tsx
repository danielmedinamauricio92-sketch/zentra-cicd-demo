"use client";

import Image from "next/image";
import Link from "next/link";
import { useState } from "react";
import products from "@/data/zentraDemoProducts.json";
import { price } from "@/data/catalog";

const filters = ["Todas", ...new Set(products.map((product) => product.category))];

export default function CatalogGrid() {
  const [brand, setBrand] = useState("Todas");
  const visible = products.filter((product) => brand === "Todas" || product.category === brand);

  return (
    <>
      <div className="filters" role="group" aria-label="Filtrar por marca">
        {filters.map((filter) => (
          <button key={filter} type="button" aria-pressed={brand === filter}
            onClick={() => setBrand(filter)}>
            {filter}
          </button>
        ))}
      </div>
      <p role="status">{visible.length} zapatillas</p>
      <ul className="catalog">
        {visible.map((product) => (
          <li key={product.id}>
            <Link href={`/zapatillas/${product.id}`}>
              <div className="product-image">
                <Image src={product.image} alt="" fill unoptimized
                  sizes="(max-width: 600px) 90vw, (max-width: 1000px) 45vw, 280px" />
              </div>
              <div className="product-info">
                <p className="eyebrow">{product.category}</p>
                <h2>{product.name}</h2>
                <p>{price.format(product.price)}</p>
              </div>
            </Link>
          </li>
        ))}
      </ul>
    </>
  );
}
