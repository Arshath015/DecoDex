"use client";

import Image from "next/image";
import lightLogo from "../../logo/main logo.png";

export function BrandLogo({ size = "compact" }: { size?: "compact" | "large" }) {
  const imageSize = size === "large" ? "h-14" : "h-8";
  const imageClass = `${imageSize} w-auto object-contain`;

  return (
    <span className="brand-logo-mark inline-flex shrink-0 items-center">
      <Image
        src="/decodex-wordmark.png"
        alt="DecoDex"
        width={2172}
        height={724}
        sizes={size === "large" ? "200px" : "120px"}
        className={`brand-logo-dark ${imageClass}`}
      />
      <Image
        src={lightLogo}
        alt="DecoDex"
        width={2172}
        height={724}
        sizes={size === "large" ? "200px" : "120px"}
        className={`brand-logo-light ${imageClass}`}
      />
    </span>
  );
}
