import { describe, expect, it, vi } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { readFileSync, existsSync } from "node:fs";
import { resolve } from "node:path";
import DemoPhoto from "@/components/demos/DemoPhoto";
import ShoeViewer from "@/components/demos/ShoeViewer";
import products from "@/data/zentraDemoProducts.json";
import CatalogGrid from "@/components/CatalogGrid";

vi.mock("@google/model-viewer", () => ({}));

describe("Recursos visuales de las demos", () => {
  it("filtra por marca y enlaza a las fichas del catálogo", async () => {
    const user = userEvent.setup();
    render(<CatalogGrid />);
    await user.click(screen.getByRole("button", { name: "Puma" }));
    const pumas = products.filter((product) => product.category === "Puma");
    expect(screen.getAllByRole("link").map((link) => link.getAttribute("href")))
      .toEqual(pumas.map(({ id }) => `/zapatillas/${id}`));
    await user.click(screen.getByRole("button", { name: "Todas" }));
    expect(screen.getAllByRole("link")).toHaveLength(products.length);
  });
  it("tiene todos los productos con fotografías locales existentes", () => {
    for (const product of products) {
        expect(product.image?.startsWith("/demos/")).toBe(true);
        expect(existsSync(resolve("public", product.image!.slice(1)))).toBe(
          true,
        );
      }
  });
  it("muestra un estado visible si una imagen falla", () => {
    render(
      <DemoPhoto
        src="/imagen-no-disponible.jpg"
        alt="Producto de prueba"
        sizes="100vw"
      />,
    );
    fireEvent.error(screen.getByRole("img", { name: "Producto de prueba" }));
    expect(
      screen.getByRole("img", {
        name: "Imagen no disponible: Producto de prueba",
      }),
    ).toBeDefined();
    expect(screen.getByText("Imagen no disponible")).toBeDefined();
  });
  it("usa un GLB íntegro con las tres variantes declaradas", () => {
    const glb = readFileSync(resolve("public/demos/models/shoe.glb"));
    expect(glb.toString("utf8", 0, 4)).toBe("glTF");
    expect(glb.readUInt32LE(8)).toBe(glb.length);
    const length = glb.readUInt32LE(12);
    const model = JSON.parse(glb.toString("utf8", 20, 20 + length));
    expect(
      model.extensions.KHR_materials_variants.variants
        .map((item: { name: string }) => item.name)
        .sort(),
    ).toEqual(["beach", "midnight", "street"]);
  });
  it("activa el visor bajo demanda y cambia el material tras cargar", async () => {
    const user = userEvent.setup();
    const { container } = render(<ShoeViewer />);
    expect(container.querySelector("model-viewer")).toBeNull();
    expect(
      (screen.getByRole("button", { name: "Midnight" }) as HTMLButtonElement)
        .disabled,
    ).toBe(true);
    await user.click(screen.getByRole("button", { name: /Activar vista 3D/ }));
    await waitFor(() =>
      expect(container.querySelector("model-viewer")).not.toBeNull(),
    );
    const model = container.querySelector("model-viewer")!;
    fireEvent(model, new Event("load"));
    await user.click(screen.getByRole("button", { name: "Midnight" }));
    expect((model as HTMLElement & { variantName: string }).variantName).toBe(
      "midnight",
    );
    expect(
      screen
        .getByRole("button", { name: "Midnight" })
        .getAttribute("aria-pressed"),
    ).toBe("true");
  });
});
