import Link from "next/link";
import { SignOutButton } from "@/components/auth-buttons";
import { Wordmark } from "@/components/logo";

export function AppHeader({ userName }: { userName: string }) {
  return (
    <header className="flex items-center justify-between border-b border-line pb-4">
      <Link href="/" className="mr-3 shrink-0">
        <Wordmark className="h-auto w-28" />
      </Link>
      <div className="flex min-w-0 items-center gap-4">
        <span className="truncate text-sm text-secondary">{userName}</span>
        <SignOutButton />
      </div>
    </header>
  );
}
