"use client";

import { useEffect, useRef, useState, type HTMLAttributes, type RefObject } from "react";

// A press on a day column that may turn into a drag. `range` (minutes into
// that day) is set once it does.
type Press = {
  day: number;
  downY: number;
  downMinute: number;
  touch: boolean;
  timer?: number;
  range: { start: number; end: number } | null;
};

const SNAP_MINUTES = 30;
const DRAG_SNAP_MINUTES = 15;
const LONG_PRESS_MS = 450; // phones: hold this long to start a drag
const MOVE_PX = 8; // moving less than this still counts as a click/tap
const DAY_MINUTES = 24 * 60;

// A time on the given day, `minutes` after its midnight.
export function atMinute(day: Date, minutes: number) {
  return new Date(day.getFullYear(), day.getMonth(), day.getDate(), 0, minutes);
}

// The range a press covers with the pointer at `minute`, snapped to 15 minutes.
export function rangeFor(press: Pick<Press, "touch" | "downMinute">, minute: number) {
  const snap = (m: number, round: (x: number) => number) => round(m / DRAG_SNAP_MINUTES) * DRAG_SNAP_MINUTES;
  const latestStart = DAY_MINUTES - DRAG_SNAP_MINUTES;
  if (press.touch) {
    // Phones: holding drops a 1-hour block, then dragging moves its end.
    const start = Math.min(snap(press.downMinute, Math.floor), latestStart);
    const end = snap(start + 60 + minute - press.downMinute, Math.round);
    return { start, end: Math.min(Math.max(end, start + DRAG_SNAP_MINUTES), DAY_MINUTES) };
  }
  // Mouse: from where the button went down to where the pointer is now.
  const start = Math.min(snap(Math.min(press.downMinute, minute), Math.floor), latestStart);
  const end = snap(Math.max(press.downMinute, minute), Math.ceil);
  return { start, end: Math.min(Math.max(end, start + DRAG_SNAP_MINUTES), DAY_MINUTES) };
}

type Options = {
  scrollRef: RefObject<HTMLDivElement | null>;
  minutePx: number;
  onPickRange?: (start: Date, end: Date) => void;
  onPickTime?: (start: Date) => void;
  onTap: (exact: Date, snapped: Date) => boolean;
  onDragStart: () => void;
};

export function useCalendarSelection({ scrollRef, minutePx, onPickRange, onPickTime, onTap, onDragStart }: Options) {
  // Whether the latest press was a finger (vs. a mouse), read when the click lands.
  const touchRef = useRef(false);
  // The press in progress; `drag` mirrors its range so it gets drawn.
  const pressRef = useRef<Press | null>(null);
  const [drag, setDrag] = useState<{ day: number; start: number; end: number } | null>(null);
  // A finished drag also fires a click; this swallows it.
  const suppressClickRef = useRef(false);

  // While dragging with a finger, stop the calendar scrolling underneath it.
  // React only attaches "passive" touch listeners, which can't do this.
  useEffect(() => {
    const box = scrollRef.current;
    const holdStill = (e: TouchEvent) => {
      if (pressRef.current?.range) e.preventDefault();
    };
    box?.addEventListener("touchmove", holdStill, { passive: false });
    return () => {
      box?.removeEventListener("touchmove", holdStill);
      clearTimeout(pressRef.current?.timer);
      pressRef.current = null;
    };
  }, [scrollRef]);

  function updateDrag(press: Press, range: { start: number; end: number }) {
    press.range = range;
    setDrag({ day: press.day, ...range });
  }

  function cancelPress() {
    clearTimeout(pressRef.current?.timer);
    pressRef.current = null;
    setDrag(null);
  }

  // Minutes after midnight at the pointer, within the column it's pressing on.
  function minuteAt(e: React.PointerEvent<HTMLElement>) {
    const offsetPx = e.clientY - e.currentTarget.getBoundingClientRect().top;
    return Math.min(Math.max(offsetPx / minutePx, 0), DAY_MINUTES);
  }

  function columnHandlers(i: number, dayStart: Date): HTMLAttributes<HTMLDivElement> {
    return {
      onPointerDown(e) {
        cancelPress();
        touchRef.current = e.pointerType !== "mouse";
        suppressClickRef.current = false;
        if (!onPickRange || (e.pointerType === "mouse" && e.button !== 0)) return;
        const press: Press = {
          day: i,
          downY: e.clientY,
          downMinute: minuteAt(e),
          touch: touchRef.current,
          range: null,
        };
        if (press.touch) {
          // Only a press held still starts a drag; a quick swipe scrolls.
          press.timer = window.setTimeout(() => {
            onDragStart();
            updateDrag(press, rangeFor(press, press.downMinute));
          }, LONG_PRESS_MS);
        } else {
          // Keep getting moves even if the mouse leaves this column.
          e.currentTarget.setPointerCapture(e.pointerId);
        }
        pressRef.current = press;
      },
      onPointerMove(e) {
        const press = pressRef.current;
        if (!press) return;
        if (!press.range) {
          if (Math.abs(e.clientY - press.downY) < MOVE_PX) return;
          // A finger moving before the hold finishes is scrolling.
          if (press.touch) return cancelPress();
          onDragStart();
        }
        updateDrag(press, rangeFor(press, minuteAt(e)));
      },
      onPointerUp() {
        const press = pressRef.current;
        cancelPress();
        if (!press?.range || !onPickRange) return;
        suppressClickRef.current = true;
        onPickRange(atMinute(dayStart, press.range.start), atMinute(dayStart, press.range.end));
      },
      onPointerCancel: cancelPress,
      // Phones: holding a finger down would otherwise open a menu.
      onContextMenu(e) { if (onPickRange && touchRef.current) e.preventDefault(); },
      onClick(e) {
        if (suppressClickRef.current) {
          suppressClickRef.current = false;
          return;
        }
        // Where in the column was clicked → minutes after midnight.
        const offsetPx = e.clientY - e.currentTarget.getBoundingClientRect().top;
        const exact = offsetPx / minutePx;
        const snapped = Math.floor(exact / SNAP_MINUTES) * SNAP_MINUTES;
        const at = (minutes: number) => atMinute(dayStart, minutes);
        if (touchRef.current && onTap(at(exact), at(snapped))) return;
        onPickTime?.(at(snapped));
      },
    };
  }

  return { drag, columnHandlers };
}
