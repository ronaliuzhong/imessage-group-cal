// A failed request doesn't establish whether the event still exists.
// Preserve the current ID until a replacement or deletion is confirmed.
export type WriteResult = "saved" | "missing" | "failed";

type EventWriter<Body> = {
  insertEvent(userId: string, body: Body): Promise<string | null>;
  replaceEvent(userId: string, id: string, body: Body): Promise<WriteResult>;
};

export async function saveCalendarEvent<Body>(
  writer: EventWriter<Body>,
  userId: string,
  id: string | null,
  body: Body,
  remember: (id: string) => Promise<unknown>,
) {
  if (id) {
    const result = await writer.replaceEvent(userId, id, body);
    if (result === "saved") return id;
    if (result !== "missing") return null;
  }
  const created = await writer.insertEvent(userId, body);
  if (created) await remember(created);
  return created;
}
