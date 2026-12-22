// The coucal bird from the app icon (design/app-icon.svg), drawn in the
// current text color (set it with a text-* class).
export function Bird({ className = "h-6 w-auto" }: { className?: string }) {
  return (
    <svg viewBox="244 124 330 146" className={className} aria-hidden="true">
      <circle cx="300" cy="150" r="23" fill="currentColor" />
      <path d="M 279 153 L 279 142 L 250 148 Z" fill="currentColor" />
      <path
        d="M 300 168 C 320 200 360 210 400 205 C 460 198 520 215 560 260"
        fill="none"
        stroke="currentColor"
        strokeWidth="13"
        strokeLinecap="round"
      />
      <path d="M 326 196 C 352 160, 420 152, 466 186 C 424 180, 372 186, 326 196 Z" fill="currentColor" />
    </svg>
  );
}
