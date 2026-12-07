import { useMemo, useState } from 'react';
import { Box, Button, Icon, Input, Section, Stack } from 'tgui-core/components';
import { useBackend } from '../../backend';
import type { CommandData, Role } from './data';
import { crewOption, EntrySelect } from './Fields';

function holders(role: Role) {
  return (
    role.members ??
    (role.holder
      ? [{ id: role.holder, name: role.holderName || role.holder }]
      : [])
  );
}

export function Access() {
  const { act, data } = useBackend<CommandData>();
  const { roles = [], crew = [], devices = [] } = data;
  const [devicesOpen, setDevicesOpen] = useState(false);
  const [selected, setSelected] = useState('');
  const [target, setTarget] = useState('');
  const [query, setQuery] = useState('');
  const currentRole = roles.find((role) => role.id === selected);
  const candidates = useMemo(() => {
    const currentMembers = new Set(
      currentRole && holders(currentRole).map((member) => member.id),
    );
    return crew
      .filter(
        (member) =>
          member.id !== data.memberId && !currentMembers.has(member.id),
      )
      .map(crewOption);
  }, [crew, currentRole, data.memberId]);
  const matchingDevices = useMemo(() => {
    const term = query.trim().toLowerCase();
    return devices.filter(
      (device) =>
        !term ||
        [device.name, device.owner, device.id].some((value) =>
          value?.toLowerCase().includes(term),
        ),
    );
  }, [devices, query]);

  if (!data.canAdmin || data.adjunct) return null;

  return (
    <Section title="Управление доступом">
      <div className="CommandTabletRecords__switch">
        <Button
          selected={!devicesOpen}
          aria-pressed={!devicesOpen}
          icon="user-shield"
          onClick={() => setDevicesOpen(false)}
        >
          Назначения
        </Button>
        <Button
          selected={devicesOpen}
          aria-pressed={devicesOpen}
          icon="tablet-screen-button"
          onClick={() => setDevicesOpen(true)}
        >
          Планшеты
        </Button>
      </div>
      {devicesOpen ? (
        <>
          {(devices.length > 1 || query) && (
            <Input
              mb={1}
              fluid
              value={query}
              onChange={setQuery}
              aria-label="Поиск планшетов"
              placeholder="Поиск по номеру или последнему владельцу"
            />
          )}
          {matchingDevices.map((device) => (
            <div className="CommandTabletRecords__device" key={device.id}>
              <div>
                <Box bold>
                  {device.name}
                  {device.id === data.deviceId && ' · Ваш планшет'}
                </Box>
                <Box color="label">
                  {device.owner
                    ? `Последний владелец — ${device.owner}`
                    : 'Владелец неизвестен'}
                </Box>
              </div>
              <Box color={device.frozen ? 'bad' : 'label'}>
                {device.frozen ? 'Заблокирован' : 'Доступен'}
              </Box>
              <Button.Confirm
                confirmColor={device.frozen ? 'default' : 'bad'}
                icon={device.frozen ? 'unlock' : 'lock'}
                confirmContent={
                  device.frozen ? 'Вернуть доступ' : 'Подтвердить блокировку'
                }
                onClick={() =>
                  act(device.frozen ? 'unfreeze' : 'freeze', {
                    id: device.id,
                  })
                }
              >
                {device.frozen ? 'Разблокировать' : 'Заблокировать'}
              </Button.Confirm>
            </div>
          ))}
          {!matchingDevices.length && (
            <Box color="label">
              {devices.length
                ? 'Планшет не найден.'
                : 'Нет зарегистрированных планшетов.'}
              {!!query && (
                <Button
                  ml={0.5}
                  color="transparent"
                  onClick={() => setQuery('')}
                >
                  Сбросить поиск
                </Button>
              )}
            </Box>
          )}
        </>
      ) : (
        <>
          {roles.map((role) => {
            const members = holders(role);
            const canAssign = role.canAssign ?? role.id !== 'captain';
            const editing = canAssign && selected === role.id;
            const memberNames = members.map((member) => member.name).join(', ');
            return (
              <div key={role.id}>
                <button
                  className="CommandTabletRecords__assignment"
                  type="button"
                  disabled={!canAssign}
                  aria-expanded={!!editing}
                  onClick={() => {
                    setSelected(editing ? '' : role.id);
                    setTarget('');
                  }}
                >
                  <strong>{role.name}</strong>
                  <Box as="span" color={memberNames ? 'label' : 'average'}>
                    {memberNames || 'Вакантна'}
                  </Box>
                  {!!canAssign && (
                    <Icon
                      name={editing ? 'chevron-up' : 'chevron-down'}
                      color="label"
                      aria-hidden="true"
                    />
                  )}
                </button>
                {!!editing && (
                  <div className="CommandTabletRecords__editor">
                    {members.map((member) => (
                      <Stack key={member.id} align="center" wrap="wrap">
                        <Stack.Item grow>{member.name}</Stack.Item>
                        <Stack.Item>
                          <Button.Confirm
                            icon="user-minus"
                            color="bad"
                            confirmContent="Подтвердить снятие"
                            onClick={() =>
                              act('revoke', {
                                role: role.id,
                                target: member.id,
                              })
                            }
                          >
                            Снять роль
                          </Button.Confirm>
                        </Stack.Item>
                      </Stack>
                    ))}
                    <Box bold>
                      {members.length && role.id !== 'adjunct'
                        ? 'Новый руководитель'
                        : 'Назначить сотрудника'}
                    </Box>
                    <div className="CommandTabletRecords__target">
                      <EntrySelect
                        options={candidates}
                        value={target}
                        onChange={setTarget}
                        placeholder={
                          candidates.length
                            ? 'Выберите сотрудника'
                            : 'Нет доступных сотрудников'
                        }
                        search
                      />
                      <Button.Confirm
                        key={target}
                        className="CommandTablet__primary"
                        disabled={
                          !candidates.some((entry) => entry.id === target)
                        }
                        icon="user-plus"
                        confirmContent="Подтвердить"
                        onClick={() => {
                          act('grant', { role: role.id, target });
                          setTarget('');
                        }}
                      >
                        {members.length && role.id !== 'adjunct'
                          ? 'Заменить'
                          : 'Назначить'}
                      </Button.Confirm>
                    </div>
                  </div>
                )}
              </div>
            );
          })}
          {!roles.length && (
            <Box color="label">Роли для назначения отсутствуют.</Box>
          )}
        </>
      )}
    </Section>
  );
}
