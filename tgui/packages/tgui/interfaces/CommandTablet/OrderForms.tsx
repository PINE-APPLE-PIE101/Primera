import { useEffect, useMemo, useRef, useState } from 'react';
import {
  Box,
  Button,
  Icon,
  Input,
  LabeledList,
  Section,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import {
  type CommandData,
  cargoSupplier,
  type Entry,
  type Order,
  type OrderSource,
  wholeNumber,
} from './data';
import { crewOption, EntrySelect } from './Fields';

export function OrderForm(props: {
  sources: OrderSource[];
  close: () => void;
  openOrder: (id: string) => void;
}) {
  const { act, data } = useBackend<CommandData>();
  const { crew = [], pda, orderReply } = data;
  const { sources, close, openOrder } = props;
  const [department, setDepartment] = useState(sources[0]?.id ?? '');
  const [supplier, setSupplier] = useState(cargoSupplier.id);
  const [rows, setRows] = useState([{ key: 0, title: '', count: '1' }]);
  const nextRow = useRef(1);
  const [destination, setDestination] = useState('');
  const [reason, setReason] = useState('');
  const [recipient, setRecipient] = useState('');
  const [requestId, setRequestId] = useState('');
  const items = rows.map((row) => ({
    title: row.title.trim(),
    count: wholeNumber(row.count, 100),
  }));
  function editRow(key: number, change: { title?: string; count?: string }) {
    setRows((current) =>
      current.map((row) => (row.key === key ? { ...row, ...change } : row)),
    );
  }
  const source = sources.find((entry) => entry.id === department);
  const suppliers = (data.suppliers ?? [cargoSupplier]).filter(
    (entry) =>
      entry.id === cargoSupplier.id || entry.id !== source?.supplierRole,
  );
  const recipients = crew.filter((entry) => entry.canTask).map(crewOption);
  const waiting = !!requestId && requestId !== orderReply?.requestId;
  const cargoOrder = supplier === cargoSupplier.id;

  useEffect(() => {
    if (
      requestId &&
      requestId === orderReply?.requestId &&
      orderReply.orderId
    ) {
      openOrder(orderReply.orderId);
      close();
    }
  }, [requestId, orderReply, openOrder, close]);

  return (
    <Section
      title="Новая заявка"
      buttons={
        <Button icon="arrow-left" onClick={props.close}>
          К заявкам
        </Button>
      }
    >
      <LabeledList>
        <LabeledList.Item label="Заказчик">
          {sources.length === 1 ? (
            cargoOrder ? (
              source?.name
            ) : (
              (data.suppliers?.find(
                (entry) => entry.id === source?.supplierRole,
              )?.name ?? source?.name)
            )
          ) : (
            <EntrySelect
              options={sources}
              value={department}
              onChange={(id) => {
                setDepartment(id);
                if (
                  sources.find((entry) => entry.id === id)?.supplierRole ===
                  supplier
                ) {
                  setSupplier(cargoSupplier.id);
                }
              }}
              placeholder="Выберите отдел заказчика"
            />
          )}
        </LabeledList.Item>
        <LabeledList.Item label="Исполнитель">
          <EntrySelect
            options={suppliers}
            value={supplier}
            onChange={setSupplier}
            placeholder="Выберите отдел-исполнитель"
          />
          <Box color="label" mt={0.5} mb={0.5}>
            {cargoOrder
              ? 'Снабжение может выдать товар со станции или предложить закупку в торговом узле.'
              : 'Отдел изготовит или выдаст товар из своих запасов. Оплата не требуется.'}
          </Box>
        </LabeledList.Item>
        <LabeledList.Item label="Состав заявки">
          {rows.map((row, index) => (
            <div className="CommandTabletOps__orderInputs" key={row.key}>
              <Input
                autoFocus
                alwaysUpdate
                fluid
                aria-label={`Название позиции ${index + 1}`}
                maxLength={120}
                value={row.title}
                onChange={(title) => editRow(row.key, { title })}
                placeholder="Название товара"
              />
              <Input
                alwaysUpdate
                fluid
                aria-label={`Количество позиции ${index + 1}, от 1 до 100`}
                value={row.count}
                onChange={(count) => editRow(row.key, { count })}
              />
              <span>шт.</span>
              {rows.length > 1 && (
                <button
                  type="button"
                  className="CommandTabletOps__editLine"
                  aria-label={`Убрать позицию ${index + 1}`}
                  title="Убрать позицию"
                  onClick={() =>
                    setRows((current) =>
                      current.filter((entry) => entry.key !== row.key),
                    )
                  }
                >
                  <Icon name="xmark" aria-hidden="true" />
                </button>
              )}
            </div>
          ))}
          <button
            type="button"
            className="CommandTabletOps__editLine"
            disabled={rows.length >= 20}
            onClick={() => {
              const row = { key: nextRow.current++, title: '', count: '1' };
              setRows((current) => [...current, row]);
            }}
          >
            <Icon name="plus" aria-hidden="true" /> Добавить позицию
          </button>
        </LabeledList.Item>
        <LabeledList.Item label="Место выдачи">
          <Input
            alwaysUpdate
            fluid
            maxLength={120}
            value={destination}
            onChange={setDestination}
            placeholder="Где получить заказ"
          />
        </LabeledList.Item>
        <LabeledList.Item label="Основание">
          <Input
            fluid
            maxLength={400}
            value={reason}
            onChange={setReason}
            placeholder="Для какой работы нужен товар (необязательно)"
          />
        </LabeledList.Item>
        {!pda && recipients.length > 0 && (
          <LabeledList.Item label="Получатель">
            <EntrySelect
              options={[{ id: '', name: 'Без назначения' }, ...recipients]}
              value={recipient}
              onChange={setRecipient}
              placeholder="Без назначения"
              search
            />
          </LabeledList.Item>
        )}
      </LabeledList>
      <Box mt={1}>
        <Button
          className="CommandTablet__primary"
          icon="paper-plane"
          disabled={
            items.some((item) => !item.title || !item.count) ||
            !destination.trim() ||
            !source ||
            !suppliers.some((entry) => entry.id === supplier) ||
            waiting
          }
          onClick={() => {
            const id = `${Date.now()}-${Math.random().toString(36).slice(2)}`;
            setRequestId(id);
            act('create_order', {
              requestId: id,
              items,
              destination: destination.trim(),
              reason: reason.trim(),
              department,
              supplier,
              recipient: recipient || undefined,
            });
          }}
        >
          {waiting
            ? 'Отправляем…'
            : pda
              ? 'На согласование главе'
              : 'Отправить заявку'}
        </Button>
      </Box>
    </Section>
  );
}

export function ProposalForm(props: { order: Order; close: () => void }) {
  const { order, close } = props;
  const { act, data } = useBackend<CommandData>();
  const { hubs = [] } = data;
  const [hub, setHub] = useState('');
  const [pack, setPack] = useState('');
  const [price, setPrice] = useState('');
  const [duration, setDuration] = useState('10');
  const hasHub = hubs.some((entry) => entry.id === hub);
  const catalogReady = hasHub && data.catalogHub === hub;
  const catalog = catalogReady ? (data.catalog ?? []) : [];
  const unitPrice = wholeNumber(price);
  const minutes = wholeNumber(duration, 60);
  const valid =
    catalog.some((entry) => entry.id === pack) &&
    unitPrice !== undefined &&
    !!minutes;

  return (
    <Section
      title={`Предложение по заявке №${order.groupId ?? order.id}`}
      buttons={
        <Button icon="arrow-left" onClick={close}>
          К заявке
        </Button>
      }
    >
      <Box bold mb={1}>
        {order.title} · {order.count - order.purchased} шт. к закупке
      </Box>
      <LabeledList>
        <LabeledList.Item label="Торговый узел">
          <EntrySelect
            options={hubs}
            value={hub}
            onChange={(nextHub) => {
              if (nextHub !== hub) {
                setHub(nextHub);
                setPack('');
              }
              act('select_catalog_hub', { hub: nextHub });
            }}
            placeholder={hubs.length ? 'Выберите узел' : 'Нет доступных узлов'}
          />
        </LabeledList.Item>
        <LabeledList.Item label="Позиция каталога">
          {catalog.length ? (
            <CatalogSelect
              key={hub}
              options={catalog}
              value={pack}
              onChange={setPack}
            />
          ) : (
            <Box color="label">
              <span role="status">
                {!hasHub
                  ? 'Выберите торговый узел'
                  : catalogReady
                    ? 'В этом узле нет доступных товаров'
                    : 'Загружаем каталог узла…'}
              </span>
            </Box>
          )}
        </LabeledList.Item>
        <LabeledList.Item label="Лимит за единицу, кр.">
          <Input width={12} value={price} onChange={setPrice} />
        </LabeledList.Item>
        <LabeledList.Item label="Срок действия, мин.">
          <Input
            width={12}
            value={duration}
            onChange={setDuration}
            placeholder="До 60 минут"
          />
        </LabeledList.Item>
      </LabeledList>
      <Box mt={1}>
        <Button
          className="CommandTablet__primary"
          icon="paper-plane"
          disabled={!valid}
          onClick={() => {
            act('propose_order', {
              id: order.id,
              hub,
              pack,
              unitPrice,
              minutes,
            });
            close();
          }}
        >
          Отправить на согласование
        </Button>
      </Box>
    </Section>
  );
}

function CatalogSelect(props: {
  options: Entry[];
  value: string;
  onChange: (value: string) => void;
}) {
  const { options, value, onChange } = props;
  const inputRef = useRef<HTMLInputElement>(null);
  const [searching, setSearching] = useState(false);
  const [query, setQuery] = useState('');
  const selected = options.find((entry) => entry.id === value);
  const results = useMemo(() => {
    const term = query.trim().toLowerCase();
    return options.filter((entry) => entry.name.toLowerCase().includes(term));
  }, [options, query]);

  function closeSearch() {
    setSearching(false);
    setQuery('');
  }

  function choose(entry: Entry) {
    onChange(entry.id);
    closeSearch();
  }

  return (
    <div
      onBlur={(event) => {
        if (!event.currentTarget.contains(event.relatedTarget)) {
          closeSearch();
        }
      }}
      onFocus={(event) => {
        if (event.target === inputRef.current) {
          setSearching(true);
        }
      }}
    >
      <Input
        ref={inputRef}
        aria-label="Поиск по каталогу узла"
        alwaysUpdate
        fluid
        placeholder={selected?.name ?? 'Найти товар'}
        value={searching ? query : (selected?.name ?? '')}
        onChange={setQuery}
        onEnter={() => {
          if (searching && results[0]) {
            choose(results[0]);
          }
        }}
      />
      {searching && (
        <Box
          mt={0.5}
          height={Math.min(options.length, 5) * 1.8}
          style={{ overflowY: 'auto' }}
        >
          {results.length ? (
            results.map((entry) => (
              <Button
                key={entry.id}
                fluid
                compact
                selected={entry.id === value}
                onClick={() => choose(entry)}
              >
                {entry.name}
              </Button>
            ))
          ) : (
            <Box color="label">
              <span role="status">По вашему запросу ничего не найдено</span>
            </Box>
          )}
        </Box>
      )}
    </div>
  );
}
