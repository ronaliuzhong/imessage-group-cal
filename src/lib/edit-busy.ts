import { localDate } from "./recurrence";

// Only for events on the calendar Coucal created. Never request personal
// event metadata or accept Google event IDs from the client.
export type EditExclusion = {
  calendarId: string;
  eventId: string | null;
  standaloneId: string | null;
  originalStart: Date;
};

type EventTime = { dateTime?: string; date?: string };
export type BusyEvent = {
  id: string;
  recurringEventId?: string;
  originalStartTime?: EventTime;
  start?: EventTime;
  end?: EventTime;
  transparency?: string;
  status?: string;
};

export function conflicts(event: BusyEvent, skip: EditExclusion, start: Date, end: Date, zone: string) {
  if (event.status === "cancelled" || event.transparency === "transparent") return false;
  if (event.id === skip.eventId || event.id === skip.standaloneId) return false;
  if (skip.eventId && event.recurringEventId === skip.eventId &&
      Date.parse(event.originalStartTime?.dateTime ?? "") === skip.originalStart.getTime()) return false;
  if (event.start?.date && event.end?.date) {
    return event.start.date <= localDate(new Date(end.getTime() - 1), zone) &&
      event.end.date > localDate(start, zone);
  }
  const a = Date.parse(event.start?.dateTime ?? "");
  const b = Date.parse(event.end?.dateTime ?? "");
  if (!Number.isFinite(a) || !Number.isFinite(b)) throw new Error("Missing calendar event times");
  return a < end.getTime() && b > start.getTime();
}

// Preserve personal conflicts even if the app calendar lookup fails.
export async function editBusyBlocks(
  calendars: Record<string, { busy?: { start: string; end: string }[]; errors?: unknown[] }>,
  expected: number,
  skip: EditExclusion | undefined,
  hasOtherEvent: (skip: EditExclusion) => Promise<boolean>,
) {
  const entries = Object.entries(calendars);
  const other = entries.flatMap(([id, c]) => id === skip?.calendarId ? [] : c.busy ?? []);
  if (other.length) return other;
  if (entries.length !== expected || entries.some(([, c]) => c.errors?.length || !c.busy)) {
    throw new Error("Incomplete calendar availability");
  }
  if (!skip) return [];
  const app = calendars[skip.calendarId]?.busy ?? [];
  return app.length && await hasOtherEvent(skip) ? app : [];
}
