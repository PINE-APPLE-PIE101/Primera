import { atom, createStore } from 'jotai';
import type { Config } from './types';

export const chunkingAtom = atom<Record<string, any>>({});
export const configAtom = atom<Config>({} as Config);
export const capturedKeybindAtom = atom<{ combo: string; id: number } | null>(
  null,
);
export const debugLayoutAtom = atom(false);
export const gameDataAtom = atom<Record<string, any>>({});
export const gameStaticDataAtom = atom<Record<string, any>>({});
export const kitchenSinkAtom = atom(false);
export const sharedAtom = atom<Record<string, any>>({});
export const suspendedAtom = atom<number | false>(Date.now()); // Start as suspended
export const suspendingAtom = atom(false);

export const backendStateAtom = atom((get) => ({
  config: get(configAtom),
  data: {
    ...get(gameDataAtom),
    ...get(gameStaticDataAtom),
  },
  debug: {
    debugLayout: get(debugLayoutAtom),
    kitchenSink: get(kitchenSinkAtom),
  },
  outgoingPayloadQueues: get(chunkingAtom),
  shared: get(sharedAtom),
  staticData: get(gameStaticDataAtom),
  suspended: get(suspendedAtom),
  suspending: get(suspendingAtom),
}));

export const store = createStore();

export function subscribeCapturedKeybind(
  isCapturing: () => boolean,
  onCapture: (combo: string) => void,
) {
  const applyCaptured = () => {
    const captured = store.get(capturedKeybindAtom);
    if (!captured || !isCapturing()) {
      return;
    }
    store.set(capturedKeybindAtom, null);
    onCapture(captured.combo);
  };
  applyCaptured();
  return store.sub(capturedKeybindAtom, applyCaptured);
}

export function resetStore() {
  store.set(capturedKeybindAtom, null);
  store.set(gameDataAtom, {});
  store.set(gameStaticDataAtom, {});
  store.set(sharedAtom, {});
}
