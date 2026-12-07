type CommandSender = (command: string) => void;

type MouseButtonTargets = {
  targetDocument?: Document;
  targetWindow?: Window;
};

type MouseButtonPassthroughOptions = MouseButtonTargets & {
  command?: CommandSender;
};

type MouseModifiers = {
  altKey: boolean;
  ctrlKey: boolean;
  shiftKey: boolean;
};

const SIDE_BUTTONS: Record<number, string> = {
  3: 'Mouse4',
  4: 'Mouse5',
};

const MOUSE_BUTTON_CAPTURE_EVENTS = [
  'mousedown',
  'mouseup',
  'auxclick',
] as const;

const MODIFIER_ALT = 1 << 0;
const MODIFIER_CTRL = 1 << 1;
const MODIFIER_SHIFT = 1 << 2;

/**
 * Side mouse button as a BYOND keybinding key, same names the map sends.
 */
export const mouseButtonToByond = (button: number): string | undefined =>
  SIDE_BUTTONS[button];

/**
 * Formats a BYOND key name with held keyboard modifiers in BYOND's order.
 */
export const formatMouseButtonEvent = (
  key: string,
  event: MouseModifiers,
): string => {
  let text = '';

  if (event.altKey) {
    text += 'Alt';
  }
  if (event.ctrlKey) {
    text += 'Ctrl';
  }
  if (event.shiftKey) {
    text += 'Shift';
  }

  return `${text}${key}`;
};

/**
 * Encodes held modifier keys as a bitmask matching KEYBIND_MOD_* in DM.
 */
export const getMouseModifierFlags = (event: Partial<MouseModifiers>): number =>
  (event.altKey ? MODIFIER_ALT : 0) |
  (event.ctrlKey ? MODIFIER_CTRL : 0) |
  (event.shiftKey ? MODIFIER_SHIFT : 0);

const defaultCommand: CommandSender = (command) => Byond.command(command);

/**
 * Captures a side mouse button press while rebinding and suppresses its matching
 * release/auxclick events so passthrough and browser navigation do not fire.
 */
export const setupMouseButtonCapture = (
  isCapturing: () => boolean,
  onCapture: (combo: string) => void,
  options: MouseButtonTargets = {},
) => {
  const targetDocument = options.targetDocument || document;
  const targetWindow = options.targetWindow || window;
  let cancelNextButton: number | undefined;
  let cancelNextTimer: ReturnType<typeof setTimeout> | undefined;

  const clearCancelNext = () => {
    if (cancelNextTimer !== undefined) {
      clearTimeout(cancelNextTimer);
      cancelNextTimer = undefined;
    }
    cancelNextButton = undefined;
  };

  const handleMouse = (event: MouseEvent) => {
    const key = mouseButtonToByond(event.button);
    if (!key) {
      return;
    }
    if (cancelNextButton === event.button && event.type !== 'mousedown') {
      event.preventDefault();
      event.stopPropagation();
      if (event.type === 'mouseup') {
        if (cancelNextTimer !== undefined) {
          clearTimeout(cancelNextTimer);
        }
        cancelNextTimer = setTimeout(clearCancelNext, 0);
      } else if (event.type === 'auxclick') {
        clearCancelNext();
      }
      return;
    }
    if (!isCapturing()) {
      if (event.type === 'mousedown' && cancelNextButton === event.button) {
        clearCancelNext();
      }
      return;
    }
    event.preventDefault();
    event.stopPropagation();
    if (event.type === 'mousedown') {
      clearCancelNext();
      cancelNextButton = event.button;
      onCapture(formatMouseButtonEvent(key, event));
    }
  };

  for (const type of MOUSE_BUTTON_CAPTURE_EVENTS) {
    targetDocument.addEventListener(type, handleMouse, true);
  }
  targetWindow.addEventListener('blur', clearCancelNext);

  return () => {
    clearCancelNext();
    for (const type of MOUSE_BUTTON_CAPTURE_EVENTS) {
      targetDocument.removeEventListener(type, handleMouse, true);
    }
    targetWindow.removeEventListener('blur', clearCancelNext);
  };
};

/**
 * Side mouse buttons over a TGUI window act like keys and do not navigate
 * the browser back or forward.
 */
export const setupMouseButtonPassthrough = (
  options: MouseButtonPassthroughOptions = {},
) => {
  const command = options.command || defaultCommand;
  const targetDocument = options.targetDocument || document;
  const targetWindow = options.targetWindow || window;
  const held: Record<string, boolean> = {};

  const release = (key: string) => {
    if (held[key]) {
      held[key] = false;
      command(`KeyUp "${key}" 0 0 0 0`);
    }
  };

  const handleDown = (event: MouseEvent) => {
    const key = mouseButtonToByond(event.button);
    if (!key || event.defaultPrevented) {
      return;
    }
    event.preventDefault();
    release(key);
    held[key] = true;
    const modFlags = getMouseModifierFlags(event);
    command(
      modFlags
        ? `KeyDown "${key}" 0 0 0 0 ${modFlags}`
        : `KeyDown "${key}" 0 0 0 0`,
    );
  };

  // The press may have started outside this window: the server ignores a release of a key it does not hold.
  const handleUp = (event: MouseEvent) => {
    const key = mouseButtonToByond(event.button);
    if (!key) {
      return;
    }
    event.preventDefault();
    held[key] = false;
    command(`KeyUp "${key}" 0 0 0 0`);
  };

  const swallow = (event: MouseEvent) => {
    if (mouseButtonToByond(event.button)) {
      event.preventDefault();
    }
  };

  const releaseAll = () => {
    for (const key of Object.keys(held)) {
      release(key);
    }
  };

  targetDocument.addEventListener('mousedown', handleDown);
  targetDocument.addEventListener('mouseup', handleUp);
  targetDocument.addEventListener('auxclick', swallow);
  targetWindow.addEventListener('blur', releaseAll);

  return () => {
    targetDocument.removeEventListener('mousedown', handleDown);
    targetDocument.removeEventListener('mouseup', handleUp);
    targetDocument.removeEventListener('auxclick', swallow);
    targetWindow.removeEventListener('blur', releaseAll);
  };
};
