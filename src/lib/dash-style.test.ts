import { readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative } from "node:path";
import { describe, expect, it } from "vitest";

// House style: dashes never have spaces around them ("busy or free—never
// what", "7:00–8:30 PM"), anywhere in Coucal: the website, the server's
// text, the iPhone app, the database schema and the docs.
//
// Caught everywhere: an em or en dash with a space on either side, and a
// double hyphen with a space on each side. Caught in Markdown only: a
// single hyphen used as a dash between words ("foo - bar"). Code files are
// skipped for that one because " - " there is usually a minus sign.

const ROOT = join(__dirname, "..", "..");
const FOLDERS = ["src", "ios/GroupCal", "ios/GroupCalMessages", "ios/Shared", "docs", "prisma"];
const ROOT_FILES = ["README.md", "ROADMAP.md", "ONBOARDING.md", "prisma.config.ts"];
const EXTENSIONS = [".ts", ".tsx", ".swift", ".md", ".prisma"];

// \u2014 is an em dash and \u2013 an en dash (written as codes, and the
// spaces as [ ], so this line doesn't flag itself).
const SPACED_DASH = / (\u2014|\u2013)|(\u2014|\u2013) |[ ]--[ ]/;
const HYPHEN_AS_DASH = /[A-Za-z0-9.,)\]] - [A-Za-z0-9(\[]/;

function files(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    if (name === "generated" || name === "node_modules" || name === "build" || name === "migrations") return [];
    if (statSync(path).isDirectory()) return files(path);
    return EXTENSIONS.some((ext) => name.endsWith(ext)) ? [path] : [];
  });
}

function breaksStyle(line: string, path: string): boolean {
  if (SPACED_DASH.test(line)) return true;
  return path.endsWith(".md") && HYPHEN_AS_DASH.test(line);
}

describe("dash style", () => {
  it("never puts spaces around dashes", () => {
    const allFiles = [
      ...FOLDERS.flatMap((folder) => files(join(ROOT, folder))),
      ...ROOT_FILES.map((name) => join(ROOT, name)),
    ];
    const offenders = allFiles.flatMap((path) =>
      readFileSync(path, "utf8")
        .split("\n")
        .map((line, i) => ({ line, where: `${relative(ROOT, path)}:${i + 1}` }))
        .filter(({ line }) => breaksStyle(line, path))
        .map(({ line, where }) => `${where}  ${line.trim()}`),
    );
    expect(offenders).toEqual([]);
  });
});
