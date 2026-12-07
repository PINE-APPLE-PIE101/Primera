import { useMemo, useState } from 'react';
import {
  Box,
  Button,
  Icon,
  Input,
  LabeledList,
  Section,
  Stack,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import {
  type CommandData,
  cargoSupplier as cargo,
  groupOrders,
  type OrderGroup,
  orderActionLabel,
  orderGroupActionLabel,
  orderGroupTitle,
  orderStates,
} from './data';
import { EntrySelect, Status } from './Fields';
import { OrderForm, ProposalForm } from './OrderForms';
import { OrderLine } from './OrderLine';
import { useReturnScroll } from './useReturnScroll';

const orderFilters = [
  { id: '', name: 'Все состояния' },
  ...Object.entries(orderStates).map(([id, [name]]) => ({ id, name })),
];
const cargoOrderFilters = [
  orderFilters[0],
  { id: 'to_buy', name: 'К закупке' },
  { id: 'to_deliver', name: 'К доставке' },
  ...orderFilters.slice(1),
];
const queueLabels = {
  all: 'Все',
  incoming: 'Входящие',
  outgoing: 'Исходящие',
  pending: 'Требуют решения',
};
type Queue = keyof typeof queueLabels;
const emptyQueues: Record<Queue, string> = {
  all: 'Заявок за смену пока нет.',
  incoming: 'Вашему отделу пока ничего не заказали.',
  outgoing: 'Ваш отдел пока не отправлял заявок.',
  pending: 'Сейчас ни одна заявка не требует вашего решения.',
};

export function Orders(props: {
  reference?: string;
  decisionOnly?: boolean;
  create?: boolean;
  openHistory?: (reference: string) => void;
}) {
  const { data } = useBackend<CommandData>();
  const { orders = [], budgets = [], pda, requestDepartments } = data;
  const cargoView = !!(data.canCargo || data.cargoLogistics);
  const [filter, setFilter] = useState('');
  const [queue, setQueue] = useState<Queue>(
    props.decisionOnly ? 'pending' : 'all',
  );
  const [search, setSearch] = useState('');
  const [selected, setSelected] = useState(props.reference ?? '');
  const [creating, setCreating] = useState(!!props.create);
  const sources = useMemo(
    () =>
      pda
        ? (requestDepartments ?? [])
        : budgets.filter((budget) => budget.canSpend),
    [pda, requestDepartments, budgets],
  );
  const queues = useMemo(() => {
    const accounts = new Set(sources.map((source) => source.id));
    const all = groupOrders(orders).sort((a, b) => Number(b.id) - Number(a.id));
    return {
      all,
      incoming: all.filter(
        ({ items }) =>
          (items[0].supplier || cargo.id) === data.role &&
          items.some(
            (row) =>
              row.status !== 'department_review' && row.status !== 'rejected',
          ),
      ),
      outgoing: all.filter(({ items }) => accounts.has(items[0].departmentId)),
      pending: all.filter(orderGroupActionLabel),
    };
  }, [orders, data.role, sources]);
  const visible = useMemo(() => {
    const query = search.trim().toLowerCase();
    return queues[queue].flatMap((group) => {
      const matches = group.items.filter((row) => {
        if (
          query &&
          ![
            `№${group.id}`,
            row.title,
            row.department,
            row.supplierName || cargo.name,
          ].some((value) => value.toLowerCase().includes(query))
        )
          return false;
        switch (filter) {
          case 'to_buy':
            return row.status === 'approved' && row.purchased < row.count;
          case 'to_deliver':
            return row.purchased > row.delivered;
          default:
            return !filter || row.status === filter;
        }
      });
      if (!matches.length) return [];
      return [{ group, match: matches.find(orderActionLabel) ?? matches[0] }];
    });
  }, [queues, queue, filter, search]);
  const group = queues.all.find(
    (entry) =>
      entry.id === selected || entry.items.some((item) => item.id === selected),
  );
  const canCreate =
    !!(pda || data.canWrite) && !data.adjunct && sources.length > 0;
  const savePosition = useReturnScroll(
    creating && canCreate ? 'create' : group?.id,
  );
  const availableQueues: Queue[] = ['all'];
  if (!data.adjunct) availableQueues.push('pending');
  if (!pda && !data.adjunct) {
    if (data.suppliers?.some((supplier) => supplier.id === data.role)) {
      availableQueues.push('incoming');
    }
    if (sources.length) availableQueues.push('outgoing');
  }

  if (creating && canCreate) {
    return (
      <OrderForm
        sources={sources}
        close={() => setCreating(false)}
        openOrder={setSelected}
      />
    );
  }
  if (group) {
    return (
      <OrderDetail
        key={group.id}
        group={group}
        selected={selected}
        close={() => setSelected('')}
        openHistory={props.openHistory}
      />
    );
  }

  return (
    <Section
      title={pda && !cargoView ? 'Мои заявки и грузы' : 'Заявки отделов'}
      buttons={
        canCreate && (
          <Button
            className="CommandTablet__primary"
            icon="plus"
            id="tablet-create-order"
            onClick={(event) => {
              savePosition(event.currentTarget);
              setCreating(true);
            }}
          >
            Новая заявка
          </Button>
        )
      }
    >
      {availableQueues.length > 1 && (
        <Box mb={1}>
          {availableQueues.map((key) => (
            <Button
              key={key}
              icon={
                key === 'pending' && queues.pending.length > 0
                  ? 'clock'
                  : undefined
              }
              selected={queue === key}
              onClick={() => setQueue(key)}
            >
              {queueLabels[key]} · {queues[key].length}
            </Button>
          ))}
        </Box>
      )}
      {orders.length > 0 && (
        <Stack mb={1} align="center" wrap="wrap">
          <Stack.Item grow basis="16rem">
            <Input
              fluid
              aria-label="Поиск заявок"
              placeholder="Название, номер или отдел"
              value={search}
              onChange={setSearch}
            />
          </Stack.Item>
          <Stack.Item width={16} maxWidth="100%">
            <EntrySelect
              options={cargoView ? cargoOrderFilters : orderFilters}
              value={filter}
              onChange={setFilter}
              placeholder="Все состояния"
            />
          </Stack.Item>
        </Stack>
      )}
      {!visible.length ? (
        <Box color="label">
          {filter || search.trim()
            ? 'По заданным условиям заявок нет.'
            : emptyQueues[queue]}
          {!!(filter || search.trim()) && (
            <Button
              ml={1}
              onClick={() => {
                setFilter('');
                setSearch('');
              }}
            >
              Сбросить поиск и статус
            </Button>
          )}
        </Box>
      ) : (
        <Box>
          {visible.map(({ group, match }) => {
            const row = group.items[0];
            const title = orderGroupTitle(group);
            return (
              <button
                type="button"
                key={group.id}
                className="CommandTabletOps__orderRow candystripe"
                aria-label={`Открыть заявку №${group.id} · ${title}`}
                id={`tablet-order-${group.id}`}
                onClick={(event) => {
                  savePosition(event.currentTarget);
                  setSelected(match.id);
                }}
              >
                <span className="CommandTabletOps__orderInfo">
                  <strong>
                    {title}
                    {group.items.length === 1 && ` · ${row.count} шт.`}
                  </strong>
                  <span className="CommandTabletOps__orderMeta">
                    №{group.id} · {row.department} <Icon name="arrow-right" />{' '}
                    {row.supplierName || cargo.name}
                  </span>
                  {cargoView &&
                    (!row.supplier || row.supplier === cargo.id) && (
                      <CargoRoute group={group} />
                    )}
                </span>
                <span>
                  <GroupStatus group={group} />
                  <span className="CommandTabletOps__orderMeta">
                    {orderGroupActionLabel(group)}
                  </span>
                </span>
                <Icon name="chevron-right" color="label" aria-hidden="true" />
              </button>
            );
          })}
        </Box>
      )}
    </Section>
  );
}

function GroupStatus({ group }: { group: OrderGroup }) {
  const { items } = group;
  if (items.every((item) => item.status === items[0].status))
    return <Status value={items[0].status} states={orderStates} />;
  const received = items.filter((item) => item.status === 'received').length;
  return (
    <span>
      Выдано {received} из {items.length} поз.
    </span>
  );
}

function CargoRoute({ group }: { group: OrderGroup }) {
  const order = group.items[0];
  return (
    <span className="CommandTabletOps__pickup">
      {group.items.map((item) => (
        <span key={item.id}>
          {item.status === 'approved' &&
            !!item.hub &&
            item.count > item.purchased && (
              <span>
                Закупить {item.count - item.purchased} шт. · {item.pack} ·{' '}
                {item.hub}
              </span>
            )}
          {item.pickups?.map((pickup) => (
            <span key={pickup.id}>
              Забрать {pickup.remaining} шт. · {pickup.pack} · {pickup.hub}
            </span>
          ))}
          {!!item.stationStock && item.status === 'in_progress' && (
            <span>
              Со станции · {item.title} · {item.count} шт.
            </span>
          )}
        </span>
      ))}
      <span className="CommandTabletOps__orderMeta">
        Выдача · {order.destination}
        {order.recipientName && ` · ${order.recipientName}`}
      </span>
    </span>
  );
}

function OrderDetail(props: {
  group: OrderGroup;
  selected: string;
  close: () => void;
  openHistory?: (reference: string) => void;
}) {
  const { group, selected, close, openHistory } = props;
  const { data } = useBackend<CommandData>();
  const { items } = group;
  const first = items[0];
  const [lineId, setLineId] = useState(selected);
  const order = items.find((item) => item.id === lineId) ?? first;
  const [proposing, setProposing] = useState(false);
  const showProposal = proposing && !data.adjunct && !!order.canPropose;
  const savePosition = useReturnScroll(showProposal ? 'proposal' : undefined);
  if (showProposal) {
    return <ProposalForm order={order} close={() => setProposing(false)} />;
  }
  const awaitingReview = first.status === 'department_review';
  return (
    <Stack vertical>
      <Stack.Item>
        <Section
          title={`Заявка №${group.id}`}
          buttons={
            <>
              {openHistory && (
                <Button
                  icon="clock-rotate-left"
                  onClick={() => openHistory(group.id)}
                >
                  Журнал
                </Button>
              )}
              <Button icon="arrow-left" onClick={close}>
                К заявкам
              </Button>
            </>
          }
        >
          <Stack align="baseline" wrap="wrap" mb={1}>
            <Stack.Item grow basis="16rem">
              <Box bold fontSize="1.35rem" style={{ overflowWrap: 'anywhere' }}>
                {items.length === 1
                  ? `${first.title} · ${first.count} шт.`
                  : `Позиций в заявке · ${items.length}`}
              </Box>
            </Stack.Item>
            <Stack.Item>
              <GroupStatus group={group} />
            </Stack.Item>
          </Stack>
          <Box className="CommandTabletOps__route" mb={1}>
            <Box>
              <Box color="label">Заказчик</Box>
              {first.department}
            </Box>
            <Icon name="arrow-right" color="label" />
            <Box>
              <Box color="label">Исполнитель</Box>
              {first.supplierName || cargo.name}
            </Box>
          </Box>
          <LabeledList>
            {!!first.requesterName && (
              <LabeledList.Item label="Заявитель">
                {first.requesterName}
              </LabeledList.Item>
            )}
            <LabeledList.Item label="Место выдачи">
              {first.destination}
            </LabeledList.Item>
            {!!first.recipientName && (
              <LabeledList.Item label="Получатель">
                {first.recipientName}
              </LabeledList.Item>
            )}
            {!!first.reason && (
              <LabeledList.Item label="Основание">
                {first.reason}
              </LabeledList.Item>
            )}
            {first.status === 'rejected' && !!first.rejectionComment && (
              <LabeledList.Item label="Причина отказа">
                {first.rejectionComment}
              </LabeledList.Item>
            )}
          </LabeledList>
          {items.length > 1 && (
            <div
              className="CommandTabletOps__lineList"
              role="group"
              aria-label="Состав заявки"
            >
              {items.map((item) => {
                const content = (
                  <>
                    <strong>
                      {item.title} · {item.count} шт.
                    </strong>
                    <Status value={item.status} states={orderStates} />
                  </>
                );
                return awaitingReview || first.status === 'rejected' ? (
                  <div key={item.id} className="CommandTabletOps__lineRow">
                    {content}
                  </div>
                ) : (
                  <button
                    key={item.id}
                    className="CommandTabletOps__lineRow"
                    type="button"
                    aria-pressed={item.id === order.id}
                    onClick={() => {
                      setProposing(false);
                      setLineId(item.id);
                    }}
                  >
                    {content}
                  </button>
                );
              })}
            </div>
          )}
        </Section>
      </Stack.Item>
      {!data.adjunct && !!first.canReview && (
        <Stack.Item>
          <ReviewOrder id={group.id} />
        </Stack.Item>
      )}
      {!awaitingReview && first.status !== 'rejected' && (
        <Stack.Item>
          <OrderLine
            key={order.id}
            order={order}
            propose={(control) => {
              savePosition(control);
              setProposing(true);
            }}
          />
        </Stack.Item>
      )}
    </Stack>
  );
}

function ReviewOrder({ id }: { id: string }) {
  const { act } = useBackend<CommandData>();
  const [comment, setComment] = useState('');
  return (
    <Section title="Согласование заявки">
      <Button
        className="CommandTablet__primary"
        icon="check"
        onClick={() => act('review_order', { id, approve: true })}
      >
        Согласовать и отправить исполнителю
      </Button>
      <Box mt={1}>
        <Input
          width={20}
          maxWidth="100%"
          maxLength={400}
          value={comment}
          onChange={setComment}
          placeholder="Причина отказа"
        />
        <Button.Confirm
          color="bad"
          icon="xmark"
          ml={1}
          disabled={!comment.trim()}
          confirmContent="Подтвердить отказ"
          onClick={() =>
            act('review_order', { id, approve: false, comment: comment.trim() })
          }
        >
          Отклонить заявку
        </Button.Confirm>
      </Box>
    </Section>
  );
}
