import Image from "next/image";
import { connection } from "next/server";
import { database } from "@benconnect/core/db";

export async function PublishedPartners({ english }: { english: boolean }) {
  await connection();
  const partners = await database().partnerProfile.findMany({
    where: { published: true },
    orderBy: [{ sortOrder: "asc" }, { name: "asc" }, { id: "asc" }],
    select: { id: true, name: true, description: true, website: true, logo: { select: { partnerId: true } } },
  });
  if (!partners.length) return null;

  return <div className="grid">
    {partners.map((partner) => <article className="card stack break" key={partner.id}>
      {partner.logo && <Image src={`/api/partner-logos/${partner.id}`} alt="" width={160} height={80}
        className="h-20 w-40 object-contain object-left" unoptimized />}
      <h2>{partner.name}</h2>
      <p>{partner.description}</p>
      {partner.website && <a href={partner.website}>{english ? "Visit " : "Website von "}{partner.name}</a>}
    </article>)}
  </div>;
}
