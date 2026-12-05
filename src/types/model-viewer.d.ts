import type { DetailedHTMLProps, HTMLAttributes } from "react";

declare module "react" {
  namespace JSX {
    interface IntrinsicElements {
      "model-viewer": DetailedHTMLProps<
        HTMLAttributes<HTMLElement>,
        HTMLElement
      > & {
        src: string;
        alt: string;
        "camera-controls"?: boolean;
        "disable-zoom"?: boolean;
        "touch-action"?: string;
        "camera-orbit"?: string;
        "interaction-prompt"?: string;
        "variant-name"?: string;
        exposure?: string;
        "shadow-intensity"?: string;
      };
    }
  }
}
