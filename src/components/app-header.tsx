import Link from "next/link";
import { SignOutButton } from "@/components/auth-buttons";
import { Bird } from "@/components/logo";

export function AppHeader({ userName }: { userName: string }) {
  return (
    <header className="flex items-center justify-between border-b border-line pb-4">
      <Link href="/" className="flex items-center gap-2 text-xl font-semibold">
        <Bird className="h-6 w-auto text-accent" />
        Coucal
      </Link>
      <div className="flex items-center gap-4">
        <span className="text-sm text-secondary">{userName}</span>
        <SignOutButton />
      </div>
    </header>
  );
}
