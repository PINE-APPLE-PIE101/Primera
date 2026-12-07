import { useEffect, useRef, useState } from 'react';
import { useBackend } from 'tgui/backend';
import {
  capturedKeybindAtom,
  store,
  subscribeCapturedKeybind,
} from 'tgui/events/store';
import { focusWindow } from 'tgui/focus';
import { Window } from 'tgui/layouts';
import { setupMouseButtonCapture } from 'tgui/mouseButtons';
import { Box, Button, Section, Stack } from 'tgui-core/components';
import { globalEvents } from 'tgui-core/events';
import { isEscape, KEY } from 'tgui-core/keys';
import type { BooleanLike } from 'tgui-core/react';
import { InputButtons } from './common/InputButtons';
import { Loader } from './common/Loader';

type KeyInputData = {
  init_value: string;
  large_buttons: BooleanLike;
  message: string;
  timeout: number;
  title: string;
};

function isStandardKey(event: KeyboardEvent): boolean {
  return (
    event.key !== KEY.Alt &&
    event.key !== KEY.Control &&
    event.key !== KEY.Shift &&
    !isEscape(event.key)
  );
}

const KEY_CODE_TO_BYOND: Record<string, string> = {
  DEL: 'Delete',
  DOWN: 'South',
  END: 'Southwest',
  HOME: 'Northwest',
  INSERT: 'Insert',
  LEFT: 'West',
  PAGEDOWN: 'Southeast',
  PAGEUP: 'Northeast',
  RIGHT: 'East',
  ' ': 'Space',
  UP: 'North',
};

const DOM_KEY_LOCATION_NUMPAD = 3;

function formatKeyboardEvent(event: KeyboardEvent): string {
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

  if (event.location === DOM_KEY_LOCATION_NUMPAD) {
    text += 'Numpad';
  }

  if (isStandardKey(event)) {
    const key = event.key.toUpperCase();
    text += KEY_CODE_TO_BYOND[key] || key;
  }

  return text;
}

export function KeyComboModal(props) {
  const { act, data } = useBackend<KeyInputData>();
  const { init_value, large_buttons, message = '', title, timeout } = data;
  const [input, setInput] = useState(init_value);
  const [binding, setBinding] = useState(true);
  const bindingRef = useRef(binding);
  bindingRef.current = binding;
  const inputRef = useRef(input);
  inputRef.current = input;
  const initValueRef = useRef(init_value);
  initValueRef.current = init_value;
  const focusRef = useRef<HTMLDivElement | null>(null);

  function setValue(value: string) {
    if (value === inputRef.current) {
      return;
    }
    setInput(value);
  }

  useEffect(() => {
    Byond.sendMessage('keybind/capturing', { capturing: binding });
  }, [binding]);

  useEffect(() => {
    return () => {
      Byond.sendMessage('keybind/capturing', { capturing: false });
    };
  }, []);

  useEffect(() => {
    const focusModal = () => {
      if (bindingRef.current) {
        focusRef.current?.focus();
      }
    };
    const handleGeometryFinished = () => {
      if (bindingRef.current) {
        focusWindow();
        focusModal();
      }
    };
    globalEvents.on('window-geometry-finished', handleGeometryFinished);
    globalEvents.on('window-focus', focusModal);
    return () => {
      globalEvents.off('window-geometry-finished', handleGeometryFinished);
      globalEvents.off('window-focus', focusModal);
    };
  }, []);

  useEffect(() => {
    if (!binding) {
      return;
    }
    focusRef.current?.focus();
    const timer = setTimeout(() => {
      if (bindingRef.current) {
        focusRef.current?.focus();
      }
    }, 1);
    return () => clearTimeout(timer);
  }, [binding]);

  const completeCapture = (value: string) => {
    bindingRef.current = false;
    setValue(value);
    setBinding(false);
  };

  useEffect(() => {
    const isCapturing = () => bindingRef.current;
    const cleanupStore = subscribeCapturedKeybind(isCapturing, completeCapture);
    const cleanupMouse = setupMouseButtonCapture(isCapturing, completeCapture);
    return () => {
      cleanupStore();
      cleanupMouse();
    };
  }, []);

  useEffect(() => {
    const handleKeyDown = (event: KeyboardEvent) => {
      if (!bindingRef.current) {
        if (event.key === KEY.Enter) {
          event.preventDefault();
          act('submit', { entry: inputRef.current });
        }
        if (isEscape(event.key)) {
          event.preventDefault();
          act('cancel');
        }
        return;
      }

      event.preventDefault();

      if (isStandardKey(event)) {
        completeCapture(formatKeyboardEvent(event));
        return;
      }

      if (isEscape(event.key)) {
        completeCapture(initValueRef.current);
      }
    };

    document.addEventListener('keydown', handleKeyDown, true);
    return () => {
      document.removeEventListener('keydown', handleKeyDown, true);
    };
  }, [act]);

  // Dynamically changes the window height based on the message.
  const windowHeight =
    130 +
    (message.length > 30 ? Math.ceil(message.length / 3) : 0) +
    (message.length && large_buttons ? 5 : 0);

  return (
    <Window title={title} width={240} height={windowHeight}>
      {timeout && <Loader value={timeout} />}
      <Window.Content>
        <Section fill>
          <div ref={focusRef} tabIndex={-1} />
          <Stack fill vertical>
            <Stack.Item grow>
              <Box color="label">{message}</Box>
            </Stack.Item>
            <Stack.Item>
              <Button
                disabled={binding}
                fluid
                textAlign="center"
                onClick={() => {
                  store.set(capturedKeybindAtom, null);
                  bindingRef.current = true;
                  setValue(init_value);
                  setBinding(true);
                }}
              >
                {binding ? 'Ожидание ввода...' : `${input}`}
              </Button>
            </Stack.Item>
            <Stack.Item>
              <InputButtons input={input} />
            </Stack.Item>
          </Stack>
        </Section>
      </Window.Content>
    </Window>
  );
}
