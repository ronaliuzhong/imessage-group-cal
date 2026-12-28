import { renderToStaticMarkup } from "react-dom/server";
import { afterEach, describe, expect, it, vi } from "vitest";
import { IPhonePrompt } from "./iphone-prompt";

const { agent } = vi.hoisted(() => ({ agent: vi.fn() }));
vi.mock("next/headers", () => ({ headers: async () => ({ get: agent }) }));

afterEach(() => vi.unstubAllEnvs());

describe("iPhone app prompt", () => {
  it.each([undefined, "", "https://apps.apple.com/", "https://example.org/app/coucal", "javascript:alert(1)"])(
    "keeps the web experience available without a public listing (%s)",
    async (url) => {
      vi.stubEnv("COUCAL_APP_STORE_URL", url);
      agent.mockReturnValue("Mozilla/5.0 (iPhone; CPU iPhone OS)");
      const html = renderToStaticMarkup(await IPhonePrompt());
      expect(html).toContain("in testing");
      expect(html).not.toContain("href=");
    },
  );

  it.each([null, "Android", "Macintosh", "iPad"])("omits the prompt on %s", async (ua) => {
    agent.mockReturnValue(ua);
    expect(await IPhonePrompt()).toBeNull();
  });
});
