import { useMemo, useState } from 'react';
import {
  Box,
  Button,
  Input,
  LabeledList,
  Section,
  Stack,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import {
  type CommandData,
  cargoSupplier,
  type Order,
  wholeNumber,
} from './data';
import { Credits, crewOption, EntrySelect } from './Fields';

export function OrderLine({
  order,
  propose,
}: {
  order: Order;
  propose: (control: HTMLElement) => void;
}) {
  const { act, data } = useBackend<CommandData>();
  const [comment, setComment] = useState('');
  const [enteredCount, setCount] = useState<string>();
  const [pickupId, setPickupId] = useState('');
  const pickups = order.pickups ?? [];
  const pickup =
    pickups.length === 1
      ? pickups[0]
      : pickups.find((entry) => entry.id === pickupId);
  const editable = !data.adjunct;
  const offer = editable && order.canPropose;
  const approvable = editable && order.canApprove;
  const cancelable = editable && order.canCancel;
  const dispatchable = editable && order.canDispatch;
  const receivable = editable && order.canReceive;
  const canAccept = editable && order.canAccept;
  const canDecline = editable && order.canDecline;
  const canFulfill = editable && order.canFulfill;
  const cargoOrder = !order.supplier || order.supplier === cargoSupplier.id;
  const deliverable = pickups.length
    ? (pickup?.remaining ?? 0)
    : order.purchased - order.delivered;
  const acceptable = order.delivered - order.received;
  const count =
    enteredCount ??
    (cargoOrder && !order.stationStock ? '1' : String(Math.max(1, acceptable)));
  const quantity = wholeNumber(count);
  const available = data.budgets?.find(
    (budget) => budget.id === order.departmentId,
  )?.available;
  const insufficient =
    available != null && order.total != null && order.total > available;

  return (
    <Stack vertical>
      {!!(
        order.purchased ||
        order.delivered ||
        order.stationStock ||
        order.rejectionComment
      ) && (
        <Stack.Item>
          <Section
            title={
              order.stationStock ? `${order.title} · со станции` : order.title
            }
          >
            {order.status === 'supplier_declined' &&
              !!order.rejectionComment && (
                <Box mb={1}>Причина отказа: {order.rejectionComment}</Box>
              )}
            <Stack justify="space-between" wrap="wrap">
              {cargoOrder && !order.stationStock && (
                <Stack.Item>
                  Куплено{' '}
                  <Box inline bold>
                    {order.purchased}
                  </Box>
                </Stack.Item>
              )}
              <Stack.Item>
                {cargoOrder && !order.stationStock
                  ? 'Доставлено'
                  : 'Подготовлено'}{' '}
                <Box inline bold>
                  {order.delivered}
                </Box>
              </Stack.Item>
              <Stack.Item>
                Получено{' '}
                <Box inline bold>
                  {order.received}
                </Box>
              </Stack.Item>
            </Stack>
          </Section>
        </Stack.Item>
      )}
      {pickups.length > 0 && (
        <Stack.Item>
          <Section title="Забрать с выходной площадки узла">
            <LabeledList>
              {pickups.map((entry) => (
                <LabeledList.Item key={entry.id} label={entry.hub}>
                  {entry.pack} · {entry.remaining} шт.
                </LabeledList.Item>
              ))}
            </LabeledList>
          </Section>
        </Stack.Item>
      )}
      {!!order.hub && (
        <Stack.Item>
          <Section title="Предложение снабжения">
            <LabeledList>
              <LabeledList.Item label="Торговый узел">
                {order.hub}
              </LabeledList.Item>
              {!!order.pack && (
                <LabeledList.Item label="Позиция">
                  {order.pack}
                </LabeledList.Item>
              )}
              {order.unitPrice != null && (
                <LabeledList.Item label="Цена за единицу">
                  <Credits value={order.unitPrice} />
                </LabeledList.Item>
              )}
              {order.total != null && (
                <LabeledList.Item label="Лимит закупки">
                  <Credits value={order.total} />
                </LabeledList.Item>
              )}
              {!!order.expires && (
                <LabeledList.Item label="Действует до">
                  {order.expires}
                </LabeledList.Item>
              )}
              {!!approvable && available != null && (
                <LabeledList.Item label="Свободно на счёте">
                  <Credits value={available} />
                </LabeledList.Item>
              )}
            </LabeledList>
          </Section>
        </Stack.Item>
      )}
      {!!order.pickupAssignment && (
        <Stack.Item>
          <PickupAssignees
            key={order.pickupAssignment.offerRevision}
            id={order.id}
            assignment={order.pickupAssignment}
          />
        </Stack.Item>
      )}
      {!!(
        offer ||
        approvable ||
        cancelable ||
        dispatchable ||
        receivable ||
        canAccept ||
        canDecline ||
        canFulfill
      ) && (
        <Stack.Item>
          <Section
            title={
              canAccept && offer
                ? 'Способ снабжения'
                : canAccept || canDecline
                  ? 'Ответ исполнителя'
                  : canFulfill
                    ? 'Подготовка к выдаче'
                    : receivable || dispatchable
                      ? 'Передача груза'
                      : approvable || offer
                        ? 'Согласование'
                        : 'Отмена заявки'
            }
          >
            {!!canAccept && (
              <Button
                className="CommandTablet__primary"
                icon={cargoOrder ? 'warehouse' : 'check'}
                onClick={() => act('accept_order', { id: order.id })}
              >
                {cargoOrder ? 'Выдать со станции' : 'Принять в работу'}
              </Button>
            )}
            {!!canFulfill && (
              <Button
                className="CommandTablet__primary"
                icon="box-open"
                onClick={() => act('fulfill_order', { id: order.id })}
              >
                Готово к выдаче · {order.count} шт.
              </Button>
            )}
            {!!offer && (
              <Button
                className={
                  order.status === 'submitted' && !canAccept
                    ? 'CommandTablet__primary'
                    : undefined
                }
                icon="file-invoice"
                id="tablet-prepare-proposal"
                onClick={(event) => propose(event.currentTarget)}
              >
                {canAccept
                  ? 'Закупить в торговом узле'
                  : 'Подготовить предложение'}
              </Button>
            )}
            {!!approvable && (
              <Button.Confirm
                className="CommandTablet__primary"
                icon="check"
                disabled={insufficient}
                confirmContent="Утвердить и зарезервировать"
                onClick={() => act('approve_order', { id: order.id })}
              >
                Утвердить предложение
              </Button.Confirm>
            )}
            {!!approvable && insufficient && (
              <Box color="bad" mt={0.75}>
                На счёте недостаточно свободных средств для резерва.
              </Box>
            )}
            {!!dispatchable && pickups.length > 1 && (
              <EntrySelect
                options={pickups.map((entry) => ({
                  id: entry.id,
                  name: `${entry.hub} · ${entry.pack} · ${entry.remaining} шт.`,
                }))}
                value={pickupId}
                onChange={setPickupId}
                placeholder="Выберите партию для доставки"
              />
            )}
            {!!(dispatchable || receivable) && (
              <Box mt={1}>
                <Box inline mr={1} color="label">
                  Количество, шт.
                </Box>
                <Input width={6} value={count} onChange={setCount} />
                {!!dispatchable && (
                  <Button
                    className={
                      receivable ? undefined : 'CommandTablet__primary'
                    }
                    icon="truck"
                    ml={1}
                    disabled={!quantity || quantity > deliverable}
                    onClick={() =>
                      act('dispatch_order', {
                        id: order.id,
                        count: quantity,
                        pickup: pickup?.id,
                        expectedRevision: pickup?.revision,
                      })
                    }
                  >
                    Отметить доставку
                  </Button>
                )}
                {!!receivable && (
                  <Button
                    className="CommandTablet__primary"
                    icon="box-open"
                    ml={1}
                    disabled={!quantity || quantity > acceptable}
                    onClick={() =>
                      act('receive_order', {
                        id: order.id,
                        count: quantity,
                        expectedReceived: order.received,
                      })
                    }
                  >
                    Подтвердить получение
                  </Button>
                )}
              </Box>
            )}
            {!!(cancelable || approvable || canDecline) && (
              <Box mt={1}>
                <Input
                  width={20}
                  maxWidth="100%"
                  maxLength={400}
                  value={comment}
                  onChange={setComment}
                  placeholder={
                    canDecline
                      ? 'Причина отказа'
                      : 'Причина пересмотра или отмены'
                  }
                />
                {!!canDecline && (
                  <Button.Confirm
                    icon="xmark"
                    ml={1}
                    color="bad"
                    disabled={!comment.trim()}
                    confirmContent="Подтвердить отказ"
                    onClick={() =>
                      act('decline_order', {
                        id: order.id,
                        comment: comment.trim(),
                      })
                    }
                  >
                    Отказать в поставке
                  </Button.Confirm>
                )}
                {!!approvable && (
                  <Button
                    icon="rotate-left"
                    ml={1}
                    disabled={!comment.trim()}
                    onClick={() =>
                      act('return_order', {
                        id: order.id,
                        comment: comment.trim(),
                      })
                    }
                  >
                    Вернуть на согласование
                  </Button>
                )}
                {!!cancelable && (
                  <Button.Confirm
                    icon="xmark"
                    ml={1}
                    color="bad"
                    disabled={!comment.trim()}
                    confirmContent="Подтвердить отмену"
                    onClick={() =>
                      act('cancel_order', {
                        id: order.id,
                        comment: comment.trim(),
                      })
                    }
                  >
                    {cargoOrder && !order.stationStock
                      ? 'Отменить остаток'
                      : 'Отменить позицию'}
                  </Button.Confirm>
                )}
              </Box>
            )}
          </Section>
        </Stack.Item>
      )}
    </Stack>
  );
}

function PickupAssignees({
  id,
  assignment,
}: {
  id: string;
  assignment: NonNullable<Order['pickupAssignment']>;
}) {
  const { act, data } = useBackend<CommandData>();
  const { assignees, offerRevision } = assignment;
  const [target, setTarget] = useState('');
  const candidates = useMemo(
    () =>
      data.crew
        .filter(
          (member) =>
            member.canPickup &&
            !assignees.some((entry) => entry.id === member.id),
        )
        .map(crewOption),
    [data.crew, assignees],
  );

  return (
    <Section title="Приёмка на узле">
      {assignees.length > 0 && (
        <Stack wrap="wrap" mb={1}>
          {assignees.map((member) => (
            <Stack.Item key={member.id}>
              <Button
                icon="xmark"
                tooltip={`Отозвать назначение: ${member.name}`}
                onClick={() =>
                  act('revoke_pickup', { id, target: member.id, offerRevision })
                }
              >
                {member.name}
              </Button>
            </Stack.Item>
          ))}
        </Stack>
      )}
      {candidates.length > 0 && (
        <Stack wrap="wrap" align="center">
          <Stack.Item grow>
            <EntrySelect
              options={candidates}
              value={target}
              onChange={setTarget}
              placeholder="Выберите грузчика"
              search
            />
          </Stack.Item>
          <Stack.Item>
            <Button
              icon="user-plus"
              disabled={!candidates.some((member) => member.id === target)}
              onClick={() => {
                act('assign_pickup', { id, target, offerRevision });
                setTarget('');
              }}
            >
              Назначить на приёмку
            </Button>
          </Stack.Item>
        </Stack>
      )}
      {!assignees.length && !candidates.length && (
        <Box color="label">Нет доступных грузчиков.</Box>
      )}
    </Section>
  );
}
