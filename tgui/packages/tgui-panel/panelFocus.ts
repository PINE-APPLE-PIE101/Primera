/**
 * Basically, hacks from goonchat which try to keep the map focused at all
 * times, except for when some meaningful action happens o
 *
 * @file
 * @copyright 2020 Aleksej Komarov
 * @license MIT
 */

import { focusMap } from 'tgui/focus';
import {
  mouseButtonToByond,
  setupMouseButtonPassthrough,
} from 'tgui/mouseButtons';
import { canStealFocus, globalEvents } from 'tgui-core/events';
import { vecLength, vecSubtract } from 'tgui-core/vector';

// Empyrically determined number for the smallest possible
// text you can select with the mouse.
const MIN_SELECTION_DISTANCE = 10;

function deferredFocusMap(): void {
  setTimeout(focusMap);
}

export function setupPanelFocusHacks(): () => void {
  let focusStolen = false;
  let clickStartPos: number[] | null = null;

  const handleFocusIn = (e: FocusEvent) => {
    focusStolen = canStealFocus(e.target as HTMLElement);
  };

  const handleMouseDown = (e: MouseEvent) => {
    if (mouseButtonToByond(e.button)) {
      return;
    }
    clickStartPos = [e.screenX, e.screenY];
  };

  const handleMouseUp = (e: MouseEvent) => {
    if (mouseButtonToByond(e.button)) {
      return;
    }
    if (clickStartPos) {
      const clickEndPos = [e.screenX, e.screenY];
      const dist = vecLength(vecSubtract(clickEndPos, clickStartPos));
      if (dist >= MIN_SELECTION_DISTANCE) {
        focusStolen = true;
      }
      if (document.activeElement?.className.includes('Button')) {
        focusStolen = true;
      }
    }
    if (!focusStolen) {
      deferredFocusMap();
    }
  };

  const handleKeyDown = (key: { isModifierKey: () => boolean }) => {
    if (key.isModifierKey()) {
      return;
    }
    deferredFocusMap();
  };

  window.addEventListener('focusin', handleFocusIn);
  window.addEventListener('mousedown', handleMouseDown);
  window.addEventListener('mouseup', handleMouseUp);
  globalEvents.on('keydown', handleKeyDown);

  const cleanupMouseButtons = setupMouseButtonPassthrough();

  return () => {
    window.removeEventListener('focusin', handleFocusIn);
    window.removeEventListener('mousedown', handleMouseDown);
    window.removeEventListener('mouseup', handleMouseUp);
    globalEvents.off('keydown', handleKeyDown);
    cleanupMouseButtons();
  };
}
