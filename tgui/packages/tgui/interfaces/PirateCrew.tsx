import { Box, Button, NoticeBox, Section, Stack } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Job = {
  id: string;
  title: string;
  description: string;
  slots: number;
};

type Data = {
  jobs: Job[];
  ranking: string[];
  seconds_left: number;
};

export function PirateCrew() {
  const { act, data } = useBackend<Data>();
  const { jobs, ranking, seconds_left } = data;

  return (
    <Window width={540} height={530}>
      <Window.Content scrollable>
        <NoticeBox danger>
          Вы — ПИРАТ, антагонист станции. Грабьте станцию, добывайте ценности и
          продавайте их через корабельную площадку.
        </NoticeBox>
        <NoticeBox>
          До распределения: {seconds_left} сек. Изменения сохраняются сразу.
        </NoticeBox>
        <Section title="Приоритет корабельных ролей">
          <Box mb={2}>
            Самая желанная роль — сверху. При равном приоритете у нескольких
            игроков победитель выбирается случайно. Чужие приоритеты скрыты.
          </Box>
          <Stack vertical>
            {ranking.map((id, index) => {
              const job = jobs.find((entry) => entry.id === id);
              if (!job) return null;

              return (
                <Stack.Item key={id}>
                  <Section>
                    <Stack align="center">
                      <Stack.Item>{index + 1}.</Stack.Item>
                      <Stack.Item grow>
                        <Box bold>{job.title}</Box>
                        <Box color="label">Мест: {job.slots}</Box>
                      </Stack.Item>
                      <Stack.Item>
                        <Button
                          icon="arrow-up"
                          tooltip="Повысить приоритет"
                          disabled={index === 0 || seconds_left <= 0}
                          onClick={() =>
                            act('move', { index: index + 1, direction: -1 })
                          }
                        />
                        <Button
                          icon="arrow-down"
                          tooltip="Понизить приоритет"
                          disabled={
                            index === ranking.length - 1 || seconds_left <= 0
                          }
                          onClick={() =>
                            act('move', { index: index + 1, direction: 1 })
                          }
                        />
                      </Stack.Item>
                    </Stack>
                    <Box mt={1}>{job.description}</Box>
                  </Section>
                </Stack.Item>
              );
            })}
          </Stack>
        </Section>
      </Window.Content>
    </Window>
  );
}
