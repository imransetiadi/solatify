import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "Solatify",
    short_name: "Solatify",
    description:
      "Prayer times, the adhan, the whole Qur’an offline, the qibla, and a prayer tracker for Android.",
    start_url: "/",
    display: "standalone",
    background_color: "#fff7ed",
    theme_color: "#c94b3d",
    icons: [
      {
        src: "/apple-icon.png",
        sizes: "180x180",
        type: "image/png"
      },
      {
        src: "/icon.png",
        sizes: "512x512",
        type: "image/png"
      }
    ]
  };
}
