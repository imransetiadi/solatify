import { metadataFor, RootDocument } from "@/app/root-document";

export { viewport } from "@/app/root-document";

export const metadata = metadataFor("en");

export default function EnglishLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <RootDocument locale="en">{children}</RootDocument>;
}
