// "?week=2" in the URL means two weeks from now. Anything odd becomes 0, and
// we cap it so nobody can make us query Google for the year 3000.
export function parseWeekOffset(value: string | string[] | undefined): number {
  const n = Number(Array.isArray(value) ? value[0] : value);
  return Number.isInteger(n) && n >= 0 && n <= 52 ? n : 0;
}

// The browser displays Sunday through Saturday in its own timezone. The
// server only knows the current instant. Allow a full week either side
// plus a day for clock changes across the requested week offset.
export function fetchWindow(weekOffset: number, now = new Date()) {
  const day = 24 * 60 * 60 * 1000;
  const anchor = now.getTime() + weekOffset * 7 * day;
  return { timeMin: new Date(anchor - 8 * day), timeMax: new Date(anchor + 8 * day) };
}
