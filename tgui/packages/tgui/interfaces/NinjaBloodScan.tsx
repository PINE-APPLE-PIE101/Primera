import { Button, LabeledList, NoticeBox, Section } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../backend';
import { Window } from '../layouts';

type Data = {
  samples: { ref: string; donor: string }[];
  required: number;
  scanning: BooleanLike;
  processed: number;
  complete: BooleanLike;
  message?: string;
};

export const NinjaBloodScan = () => {
  const { act, data } = useBackend<Data>();
  const { samples, required, scanning, processed, complete, message } = data;
  return (
    <Window width={450} height={260} title="Анализатор крови клана Паука">
      <Window.Content scrollable>
        <Section
          title={`Образцы (${samples.length}/${required})`}
          buttons={
            scanning ? (
              <Button icon="stop" onClick={() => act('cancel')}>
                Прервать
              </Button>
            ) : (
              <Button
                icon="microscope"
                disabled={!!complete || samples.length !== required}
                onClick={() => act('start')}
              >
                Начать анализ
              </Button>
            )
          }
        >
          {!samples.length && !complete && 'Вставьте ёмкости с чистой кровью.'}
          <LabeledList>
            {samples.map((sample, index) => (
              <LabeledList.Item
                key={sample.ref}
                label={`Ячейка ${index + 1}`}
                buttons={
                  <Button
                    icon="eject"
                    disabled={!!scanning}
                    onClick={() => act('eject', { ref: sample.ref })}
                  >
                    Извлечь
                  </Button>
                }
              >
                {sample.donor}
              </LabeledList.Item>
            ))}
          </LabeledList>
        </Section>
        {!!scanning && (
          <NoticeBox info>
            {processed === required
              ? 'Сверяем сигнатуры доноров…'
              : `Анализ образца ${processed + 1} из ${required}…`}
          </NoticeBox>
        )}
        {message && <NoticeBox success={!!complete}>{message}</NoticeBox>}
      </Window.Content>
    </Window>
  );
};
