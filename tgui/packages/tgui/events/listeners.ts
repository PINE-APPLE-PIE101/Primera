import { loadStyleSheet } from 'common/assets';
import { EventBus } from 'tgui-core/eventbus';
import { setWindowPosition, storeWindowGeometry } from '../drag';
import { handleLoadAssets } from './handlers/assets';
import {
  acknowledgePayloadChunk,
  oversizePayloadResponse,
} from './handlers/chunking';
import { ping } from './handlers/ping';
import { suspend } from './handlers/suspense';
import { update } from './handlers/update';
import { capturedKeybindAtom, store } from './store';

let keybindCaptureSeq = 0;

function handleKeybindCapture(payload: { combo?: string }): void {
  if (!payload?.combo) {
    return;
  }
  store.set(capturedKeybindAtom, {
    combo: payload.combo,
    id: ++keybindCaptureSeq,
  });
}

/**
 * A string/handler map.
 * Ideally, these reference a function named after the respective event type.
 */
const listeners = {
  // Assets
  'asset/mappings': handleLoadAssets,
  'asset/stylesheet': loadStyleSheet,
  // Keybinds
  'keybind/capture': handleKeybindCapture,
  // Standard window events
  ping,
  resetposition: () => {
    setWindowPosition([0, 0]);
    storeWindowGeometry();
  },
  suspend,
  update,
  // Chunking
  oversizePayloadResponse,
  acknowledgePayloadChunk,
} as const;

export const bus = new EventBus(listeners);
