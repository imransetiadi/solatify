import { release } from "@/lib/content";

export const dynamic = "force-static";

/**
 * What "Check for a newer version" in the app asks: the version that the
 * download button offers. Null while a release is not published yet.
 */
export function GET() {
  return Response.json({ version: release.published ? release.version : null });
}
