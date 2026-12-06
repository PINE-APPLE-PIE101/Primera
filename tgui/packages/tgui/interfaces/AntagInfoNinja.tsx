import { Icon, Section, Stack } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import {
  type Objective,
  ObjectivePrintout,
  ReplaceObjectivesButton,
} from './common/Objectives';

const ninja_emphasis = {
  color: 'red',
};

type NinjaInfo = {
  objectives: Objective[];
  can_change_objective: BooleanLike;
  mission_name?: string;
};

export const AntagInfoNinja = (props) => {
  const { data } = useBackend<NinjaInfo>();
  const { objectives, can_change_objective } = data;
  return (
    <Window width={550} height={450} theme="hackerman">
      <Window.Content>
        <Icon
          size={30}
          name="spider"
          color="#003300"
          position="absolute"
          top="10%"
          left="10%"
        />
        <Section scrollable fill>
          <Stack vertical textColor="green">
            <Stack.Item textAlign="center" fontSize="20px">
              Я элитный наёмник клана Паука.
              <br />
              <span style={ninja_emphasis}> КОСМИЧЕСКИЙ НИНДЗЯ</span>!
            </Stack.Item>
            <Stack.Item textAlign="center" italic>
              Неожиданность - мое оружие. Тень - моя броня. Без них, Я - ничто.
            </Stack.Item>
            <Stack.Item>
              <Section
                fill
                title={data.mission_name && `Контракт · ${data.mission_name}`}
              >
                Откройте панель MOD-костюма и выберите в SpiderOS по одной
                программе из каждого ряда. Затем разверните и включите костюм.
                На вкладке «Костюм» можно закрепить модули на панели действий.
                <br />
                «Омбра» доставит вас со скрытой базы к станции. Управлять
                перелётом можно с борта и через SpiderOS.
                <br />
                ПКМ пустой рукой по ЛКП заряжает костюм. Тем же способом
                перчатки взламывают шлюзы и станционные консоли.
              </Section>
            </Stack.Item>
            <Stack.Item>
              <ObjectivePrintout
                objectives={objectives}
                objectiveFollowup={
                  <ReplaceObjectivesButton
                    can_change_objective={can_change_objective}
                    button_title={'Адаптировать параметры миссии'}
                    button_colour={'green'}
                  />
                }
              />
            </Stack.Item>
          </Stack>
        </Section>
      </Window.Content>
    </Window>
  );
};
