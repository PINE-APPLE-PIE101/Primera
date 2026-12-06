import {
  Box,
  Button,
  Image,
  LabeledList,
  NoticeBox,
  Section,
  Stack,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../backend';
import { Window } from '../layouts';

type Data = {
  patient: string | null;
  health: number | null;
  portrait: string | null;
  scanning: BooleanLike;
  completed: BooleanLike;
  records: string[];
};

export const NinjaMindScan = () => {
  const { act, data } = useBackend<Data>();
  const { patient, health, portrait, scanning, completed, records } = data;
  return (
    <Window width={440} height={390} theme="hackerman">
      <Window.Content scrollable>
        <Section title="Пациент">
          {patient ? (
            <Stack align="center">
              {portrait && (
                <Stack.Item>
                  <Image
                    src={`data:image/png;base64,${portrait}`}
                    width="64px"
                    height="64px"
                  />
                </Stack.Item>
              )}
              <Stack.Item grow>
                <LabeledList>
                  <LabeledList.Item label="Имя">{patient}</LabeledList.Item>
                  <LabeledList.Item label="Здоровье">{health}</LabeledList.Item>
                </LabeledList>
              </Stack.Item>
            </Stack>
          ) : (
            <Box color="label">Камера пуста.</Box>
          )}
          {!!scanning && <NoticeBox info>Идёт анализ памяти.</NoticeBox>}
          {!!completed && <NoticeBox success>Контракт выполнен.</NoticeBox>}
          <Stack mt={1} wrap="wrap">
            <Stack.Item>
              <Button
                icon="brain"
                disabled={!patient || !!scanning || !!completed}
                onClick={() => act('scan')}
              >
                Сканировать
              </Button>
            </Stack.Item>
            <Stack.Item>
              <Button
                icon="door-open"
                disabled={!patient}
                onClick={() => act('release')}
              >
                Открыть
              </Button>
            </Stack.Item>
            <Stack.Item>
              <Button
                icon="satellite-dish"
                disabled={!patient}
                onClick={() => act('return')}
              >
                Вернуть на станцию
              </Button>
            </Stack.Item>
          </Stack>
        </Section>
        <Section title="Журнал сканирований">
          {records?.length ? (
            records.map((name, index) => (
              <Box key={`${index}-${name}`}>{name}</Box>
            ))
          ) : (
            <Box color="label">Записей пока нет.</Box>
          )}
        </Section>
      </Window.Content>
    </Window>
  );
};
