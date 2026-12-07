import { useEffect, useMemo, useRef, useState } from 'react';
import {
  Box,
  Button,
  Input,
  Section,
  Stack,
  Table,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import type { CommandData } from './data';
import { Credits, EntrySelect } from './Fields';

const operationReference = (entry: CommandData['history'][number]) =>
  entry.reference ?? (entry.type === 'purchase' ? entry.id : undefined);

const pageSize = 50;
const timeFormat = /^([01]\d|2[0-3]):[0-5]\d$/;
const emptyFilters = { type: '', account: '', since: '', query: '' };

export function History(props: {
  reference?: string;
  openAll: () => void;
  openTask: (reference: string) => void;
  openOrder: (reference: string) => void;
}) {
  const { act, data } = useBackend<CommandData>();
  const {
    budgets = [],
    orders = [],
    tasks = [],
    history = [],
    historyTotal: total = 0,
    historyMatches: matches = 0,
    historyPage: currentPage = 0,
  } = data;
  const typeNames: Record<string, string> =
    data.historyTypes && !Array.isArray(data.historyTypes)
      ? data.historyTypes
      : {};
  const [filters, setFilters] = useState(emptyFilters);
  const { type, account, since, query } = filters;
  const { reference } = props;
  const [filtersOpen, setFiltersOpen] = useState(false);
  const pageStart = useRef<HTMLDivElement>(null);
  const sendTimer = useRef<number | undefined>(undefined);
  useEffect(() => () => window.clearTimeout(sendTimer.current), []);

  const accountFilter = !!data.historyAccounts && budgets.length > 0;
  const timeValid = !since || timeFormat.test(since);
  const lastPage = Math.max(0, Math.ceil(matches / pageSize) - 1);
  const first = currentPage * pageSize;
  const showMoney = !!data.historyMoney;
  const activeFilters = [type, account, since].filter(Boolean).length;
  const links = useMemo(
    () => ({
      orders: new Set(orders.map((order) => order.groupId ?? order.id)),
      tasks: new Set(tasks.map((task) => task.id)),
    }),
    [orders, tasks],
  );

  function requestHistory(page: number, next = filters, debounce = false) {
    window.clearTimeout(sendTimer.current);
    const send = () =>
      act('history_filter', {
        ...next,
        since: timeFormat.test(next.since) ? next.since : '',
        reference: reference ?? '',
        page,
      });
    if (debounce) {
      sendTimer.current = window.setTimeout(send, 200);
    } else {
      send();
    }
  }

  function updateFilter(key: keyof typeof filters, value: string) {
    const next = { ...filters, [key]: value };
    setFilters(next);
    requestHistory(0, next, key === 'query' || key === 'since');
  }

  function changePage(next: number) {
    requestHistory(next);
    pageStart.current?.scrollIntoView({ block: 'nearest' });
  }

  const pagination = lastPage > 0 && (
    <Stack align="center" justify="space-between" my={0.75}>
      <Stack.Item color="label">
        Записи {first + 1}–{first + history.length} из {matches}
      </Stack.Item>
      <Stack.Item>
        <Button
          icon="chevron-left"
          disabled={currentPage === 0}
          onClick={() => changePage(currentPage - 1)}
        >
          Назад
        </Button>
        <Button
          icon="chevron-right"
          iconPosition="right"
          disabled={currentPage === lastPage}
          onClick={() => changePage(currentPage + 1)}
        >
          Далее
        </Button>
      </Stack.Item>
    </Stack>
  );

  return (
    <Section
      title={reference ? `Журнал заявки №${reference}` : 'Журнал смены'}
      buttons={
        reference && (
          <>
            <Button
              icon="arrow-left"
              onClick={() => props.openOrder(reference)}
            >
              К заявке
            </Button>
            <Button color="transparent" onClick={props.openAll}>
              Весь журнал
            </Button>
          </>
        )
      }
    >
      {!reference && total > 0 && (
        <>
          <div className="CommandTabletRecords__target">
            <Input
              fluid
              maxLength={1024}
              value={query}
              aria-label="Поиск по журналу"
              aria-description="Операция, участник, основание или номер"
              onChange={(value) => updateFilter('query', value)}
              placeholder="Поиск по журналу"
            />
            <Button
              icon="sliders"
              selected={filtersOpen}
              aria-expanded={filtersOpen}
              onClick={() => setFiltersOpen(!filtersOpen)}
            >
              Фильтры{activeFilters > 0 && ` · ${activeFilters}`}
            </Button>
          </div>
          {filtersOpen && (
            <div className="CommandTabletRecords__filters">
              <div>
                <Box color="label" mb={0.25}>
                  Вид записи
                </Box>
                <EntrySelect
                  options={[
                    { id: '', name: 'Все записи' },
                    ...Object.entries(typeNames).map(([id, name]) => ({
                      id,
                      name,
                    })),
                  ]}
                  value={type}
                  onChange={(value) => updateFilter('type', value)}
                  placeholder="Все записи"
                />
              </div>
              {accountFilter && (
                <div>
                  <Box color="label" mb={0.25}>
                    Счёт
                  </Box>
                  <EntrySelect
                    options={[{ id: '', name: 'Все счета' }, ...budgets]}
                    value={account}
                    onChange={(value) => updateFilter('account', value)}
                    placeholder="Все счета"
                  />
                </div>
              )}
              <div>
                <Box color="label" mb={0.25}>
                  Начиная с
                </Box>
                <Input
                  fluid
                  value={since}
                  aria-label="Начиная с указанного времени"
                  maxLength={5}
                  onChange={(value) => updateFilter('since', value)}
                  placeholder="ЧЧ:ММ"
                />
                {!timeValid && (
                  <Box color="average" mt={0.25}>
                    Введите время в формате ЧЧ:ММ.
                  </Box>
                )}
              </div>
            </div>
          )}
          {(activeFilters > 0 || query) && (
            <Box mt={0.5} color="label">
              {matches} из {total}
              <Button
                color="transparent"
                ml={0.5}
                icon="xmark"
                onClick={() => {
                  setFilters(emptyFilters);
                  requestHistory(0, emptyFilters);
                }}
              >
                Сбросить
              </Button>
            </Box>
          )}
        </>
      )}
      {pagination && <div ref={pageStart}>{pagination}</div>}
      {!history.length ? (
        <Box color="label" mt={total ? 1 : 0}>
          {reference
            ? 'У этой заявки пока нет записей.'
            : total
              ? 'Записей по этим условиям нет.'
              : 'Записей за смену пока нет.'}
        </Box>
      ) : (
        <Table mt={1} className="CommandTabletRecords__history">
          <Table.Row header>
            <Table.Cell header color="label" pb={0.75}>
              Время
            </Table.Cell>
            <Table.Cell header color="label" pb={0.75}>
              Операция
            </Table.Cell>
            {showMoney && (
              <Table.Cell
                header
                className="CommandTabletRecords__moneyHeader"
                color="label"
                pb={0.75}
                textAlign="right"
              >
                Сумма
              </Table.Cell>
            )}
            {showMoney && (
              <Table.Cell
                header
                className="CommandTabletRecords__moneyHeader"
                color="label"
                pb={0.75}
                textAlign="right"
              >
                Остаток
              </Table.Cell>
            )}
          </Table.Row>
          {history.map((entry, index) => {
            const entryReference = !reference && operationReference(entry);
            const link =
              entryReference &&
              (links.orders.has(entryReference)
                ? props.openOrder
                : links.tasks.has(entryReference) && props.openTask);
            return (
              <Table.Row
                key={`${entry.id ?? ''}:${entry.account ?? ''}:${index}`}
                className="candystripe"
              >
                <Table.Cell collapsing color="label">
                  {entry.time}
                </Table.Cell>
                <Table.Cell className="CommandTabletRecords__event">
                  <div className="CommandTabletRecords__eventTitle">
                    <strong>{typeNames[entry.type] ?? entry.type}</strong>
                    {entryReference &&
                      (link ? (
                        <Button
                          compact
                          color="transparent"
                          onClick={() => link(entryReference)}
                        >
                          {links.orders.has(entryReference)
                            ? 'Заявка'
                            : 'Поручение'}{' '}
                          №{entryReference}
                        </Button>
                      ) : (
                        <Box color="label">{entryReference}</Box>
                      ))}
                  </div>
                  {!!entry.reason && <Box>{entry.reason}</Box>}
                  {(entry.actor || entry.from || entry.to) && (
                    <Stack wrap="wrap" color="label">
                      {entry.actor && <Stack.Item>{entry.actor}</Stack.Item>}
                      {(entry.from || entry.to) && (
                        <Stack.Item>
                          {[entry.from, entry.to].filter(Boolean).join(' → ')}
                        </Stack.Item>
                      )}
                    </Stack>
                  )}
                </Table.Cell>
                {showMoney && (
                  <Table.Cell
                    collapsing
                    className={
                      entry.amount == null
                        ? 'CommandTabletRecords__emptyMoney'
                        : 'CommandTabletRecords__money'
                    }
                    color={
                      entry.amount != null && entry.amount > 0
                        ? 'good'
                        : undefined
                    }
                  >
                    {entry.amount != null && (
                      <>
                        <span className="CommandTabletRecords__moneyLabel">
                          Сумма
                        </span>
                        <Credits value={entry.amount} signed />
                      </>
                    )}
                  </Table.Cell>
                )}
                {showMoney && (
                  <Table.Cell
                    collapsing
                    className={
                      entry.balance == null
                        ? 'CommandTabletRecords__emptyMoney'
                        : 'CommandTabletRecords__money'
                    }
                  >
                    {entry.balance != null && (
                      <>
                        <span className="CommandTabletRecords__moneyLabel">
                          Остаток
                        </span>
                        <Credits value={entry.balance} />
                      </>
                    )}
                  </Table.Cell>
                )}
              </Table.Row>
            );
          })}
        </Table>
      )}
      {pagination}
    </Section>
  );
}
