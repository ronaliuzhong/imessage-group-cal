import { signInWithGoogle, signOutAction } from "@/app/actions";

// `redirectTo` is where to land after Google sends the user back, e.g. an
// invite page, so they can finish joining.
export function SignInButton({ label, redirectTo = "/" }: { label: string; redirectTo?: string }) {
  return (
    <form action={signInWithGoogle.bind(null, redirectTo)}>
      <button className="rounded-lg bg-accent px-4 py-2 font-medium text-white hover:opacity-90">
        {label}
      </button>
    </form>
  );
}

export function SignOutButton() {
  return (
    <form action={signOutAction}>
      <button className="text-sm text-secondary underline hover:text-ink">
        Sign out
      </button>
    </form>
  );
}
