import { useLayoutEffect, useRef } from 'react';

/** Restore the list position and the originating control when a subpage closes. */
export function useReturnScroll(subpage?: string) {
  const origin = useRef<{
    pane: HTMLElement;
    top: number;
    controlId: string;
  } | null>(null);

  useLayoutEffect(() => {
    const saved = origin.current;
    if (!saved) return;
    saved.pane.scrollTop = subpage ? 0 : saved.top;
    if (!subpage) {
      document.getElementById(saved.controlId)?.focus({ preventScroll: true });
      origin.current = null;
    }
  }, [subpage]);

  return (control: HTMLElement) => {
    const pane = control.closest<HTMLElement>('.CommandTablet__body');
    if (pane)
      origin.current = { pane, top: pane.scrollTop, controlId: control.id };
  };
}
