import { metadataFor, RootDocument } from "@/app/root-document";

export { viewport } from "@/app/root-document";

export const metadata = metadataFor("id");

export default function IndonesianLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <RootDocument locale="id">{children}</RootDocument>;
}
