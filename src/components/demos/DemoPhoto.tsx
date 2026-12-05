"use client";

import Image from "next/image";
import { useState } from "react";

export default function DemoPhoto({
  src,
  alt,
  sizes,
  fit = "cover",
  priority = false,
}: {
  src: string;
  alt: string;
  sizes: string;
  fit?: "cover" | "contain";
  priority?: boolean;
}) {
  const [failed, setFailed] = useState(false);
  if (failed)
    return (
      <span
        className="demo-photo-error"
        role="img"
        aria-label={`Imagen no disponible: ${alt}`}
      >
        <strong>Imagen no disponible</strong>
        <small>{alt}</small>
      </span>
    );
  return (
    <Image
      src={src}
      alt={alt}
      fill
      sizes={sizes}
      priority={priority}
      unoptimized
      style={{ objectFit: fit }}
      onError={() => setFailed(true)}
    />
  );
}
