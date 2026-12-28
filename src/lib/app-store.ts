// Set COUCAL_APP_STORE_URL only after the public iPhone listing is live.
// Accept a direct Apple listing, never a search, TestFlight or redirect URL.
export function appStoreListing(value?: string): string | null {
  const url = value?.trim();
  return url && /^https:\/\/apps\.apple\.com\/(?:[a-z]{2}\/)?app\/(?:[\w-]+\/)?id[1-9]\d*\/?$/.test(url) ? url : null;
}
