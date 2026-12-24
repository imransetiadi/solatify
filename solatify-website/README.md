# Solatify website

The landing page of Solatify, live at [solatify.my.id](https://solatify.my.id). Built with the Next.js App Router, in English and Indonesian, with a light and a dark theme.

## Where things are

| What | Where |
| --- | --- |
| All text in both languages, titles and descriptions, the version, and the download link | `src/lib/content.ts` |
| The page | `src/components/landing-page.tsx` |
| The addresses, `/` in English and `/id` in Indonesian | `src/app/(en)`, `src/app/(id)/id`, `src/lib/languages.ts` |
| Who is sent from `/` to `/id`, and the choice that is remembered | `src/middleware.ts` |
| Styling | `src/app/globals.css` |
| Sharing tags | `src/app/root-document.tsx`, `src/app/manifest.ts` |
| Pictures for shared links, 1200 × 630, with the title and two screens | `public/share/en.jpg`, `public/share/id.jpg` |
| Screenshots of the app, 900 × 2000 | `public/screenshots/en`, `public/screenshots/id` |

## When a new version of the app comes out

1. Set `release.version` in `src/lib/content.ts` and bring the text up to date. Only write what the app really does.
2. Leave `release.published` on `false`: the page then says that the version is coming and the download button is switched off.
3. Once the APK is attached to the release on GitHub, download it and compare its SHA-256 with the one in `docs/releases`. Then set `release.published` to `true`.
4. If a screen changed, take the screenshots again in both languages, under the same file names. If Home or the title changed, make the two pictures in `public/share` again as well.

## Development

```bash
npm ci
npm run dev
```

Open `http://localhost:3000`. Before a pull request, run `npm run lint` and `npm run build`.

## Deploy

Vercel builds this folder and publishes it after every merge into `main`.
