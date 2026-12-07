import { LabeledList, ProgressBar, Section } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

const statusLabels = {
  ready: 'Готов',
  unpowered: 'Нет питания',
  maintenance: 'Панель обслуживания открыта',
  broken: 'Неисправен',
  unmounted: 'Не установлен на корабле',
};

const directions: Record<number, string> = {
  1: 'Север',
  2: 'Юг',
  4: 'Восток',
  8: 'Запад',
};

type Data = {
  status: keyof typeof statusLabels;
  integrity: number;
  max_integrity: number;
  direction: number;
};

export function ManeuveringThruster() {
  const { data } = useBackend<Data>();
  const { status, integrity, max_integrity, direction } = data;
  return (
    <Window width={310} height={150}>
      <Window.Content>
        <Section>
          <LabeledList>
            <LabeledList.Item
              label="Состояние"
              color={status === 'ready' ? 'good' : 'bad'}
            >
              {statusLabels[status]}
            </LabeledList.Item>
            <LabeledList.Item label="Целостность">
              <ProgressBar value={integrity} maxValue={max_integrity} />
            </LabeledList.Item>
            <LabeledList.Item label="Выхлоп">
              {directions[direction] || '—'}
            </LabeledList.Item>
          </LabeledList>
        </Section>
      </Window.Content>
    </Window>
  );
}
