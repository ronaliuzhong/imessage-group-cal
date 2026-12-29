import Image from "next/image";

export function Wordmark({ className }: { className?: string }) {
  return <Image src="/coucal.svg" width={340} height={130} alt="Coucal" className={className} unoptimized />;
}

export function Bird({ className = "h-6 w-auto" }: { className?: string }) {
  return (
    <svg viewBox="0 0 400 400" className={className} aria-hidden="true">
      <g stroke="#241D18" strokeWidth="18" fill="none" strokeLinecap="round" strokeLinejoin="round">
        <path d="M248 124C237 47 121 94 93 219C65 346 194 345 284 252M107 169L52 197L96 216" />
        <ellipse cx="201" cy="151" rx="17" ry="26" transform="rotate(34 201 151)" fill="#BD302B" strokeWidth="8" />
        <path d="M284 252Q277 158 341 123Q358 184 284 252Z" fill="#427FAD" strokeWidth="10" />
      </g>
    </svg>
  );
}
