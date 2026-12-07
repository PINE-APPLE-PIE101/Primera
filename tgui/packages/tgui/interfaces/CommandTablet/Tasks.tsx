import { useMemo, useState } from 'react';
import {
  Box,
  Button,
  Icon,
  Input,
  LabeledList,
  Section,
  Stack,
  TextArea,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import {
  type CommandData,
  type CrewMember,
  type Entry,
  type Task,
  taskStates,
  wholeNumber,
} from './data';
import { crewOption, EntrySelect, Status } from './Fields';
import { useReturnScroll } from './useReturnScroll';

const taskFilters = [
  { id: '', name: 'Все состояния' },
  { id: 'decision', name: 'Ждут проверки' },
  ...Object.entries(taskStates).map(([id, [name]]) => ({ id, name })),
];

export function Tasks(props: {
  employee: boolean;
  reference?: string;
  decisionOnly?: boolean;
}) {
  const { employee, reference, decisionOnly } = props;
  const { data } = useBackend<CommandData>();
  const { tasks = [] } = data;
  const [filter, setFilter] = useState(decisionOnly ? 'decision' : '');
  const [query, setQuery] = useState('');
  const [selected, setSelected] = useState(reference ?? '');
  const [creating, setCreating] = useState(false);
  const canCreate = !employee && !!data.canWrite && !data.adjunct;
  const visible = useMemo(() => {
    const term = query.trim().toLowerCase();
    return tasks
      .filter((task) => {
        if (
          filter === 'decision' &&
          !(task.status === 'review' && task.canClose)
        )
          return false;
        if (filter && filter !== 'decision' && task.status !== filter)
          return false;
        return (
          !term ||
          [task.title, task.author, task.target, `№${task.id}`].some((value) =>
            value.toLowerCase().includes(term),
          )
        );
      })
      .reverse();
  }, [tasks, filter, query]);
  const task = tasks.find((task) => task.id === selected);
  const savePosition = useReturnScroll(
    creating && canCreate ? 'create' : task?.id,
  );

  if (creating && canCreate) {
    return <TaskForm close={() => setCreating(false)} />;
  }
  if (task) {
    return (
      <TaskDetail key={task.id} task={task} close={() => setSelected('')} />
    );
  }

  return (
    <Section
      title={employee ? 'Мои поручения' : 'Поручения отдела'}
      buttons={
        canCreate && (
          <Button
            className="CommandTablet__primary"
            icon="plus"
            id="tablet-create-task"
            onClick={(event) => {
              savePosition(event.currentTarget);
              setCreating(true);
            }}
          >
            Новое поручение
          </Button>
        )
      }
    >
      {tasks.length > 0 && (
        <div className="CommandTabletRecords__tools">
          <Input
            fluid
            value={query}
            onChange={setQuery}
            aria-label="Поиск поручений"
            placeholder="Название, исполнитель, автор или номер"
          />
          <EntrySelect
            options={
              employee
                ? taskFilters.filter((entry) => entry.id !== 'decision')
                : taskFilters
            }
            value={filter}
            onChange={setFilter}
            placeholder="Все состояния"
          />
        </div>
      )}
      {!visible.length ? (
        <Box color="label">
          {filter || query
            ? 'Подходящих поручений нет.'
            : 'Поручений за смену пока нет.'}
          {!!(filter || query) && (
            <Button
              ml={1}
              onClick={() => {
                setFilter('');
                setQuery('');
              }}
            >
              Сбросить фильтры
            </Button>
          )}
        </Box>
      ) : (
        <div>
          {visible.map((row) => (
            <button
              type="button"
              key={row.id}
              className="CommandTabletRecords__task"
              id={`tablet-task-${row.id}`}
              onClick={(event) => {
                savePosition(event.currentTarget);
                setSelected(row.id);
              }}
            >
              <span>
                <strong>{row.title}</strong>
                <span className="CommandTabletRecords__meta">
                  №{row.id} · {employee ? `От ${row.author}` : row.target}
                  {employee &&
                    (row.assignees?.length ?? 0) > 1 &&
                    ` · ${row.target}`}
                </span>
              </span>
              <span>
                <Status value={row.status} states={taskStates} />
                {(row.priority === 'urgent' || row.deadline) && (
                  <span className="CommandTabletRecords__meta">
                    {[row.priority === 'urgent' && 'Срочное', row.deadline]
                      .filter(Boolean)
                      .join(' · ')}
                  </span>
                )}
              </span>
              <Icon color="label" name="chevron-right" aria-hidden="true" />
            </button>
          ))}
        </div>
      )}
    </Section>
  );
}

function AssigneePicker(props: {
  crew: CrewMember[];
  selected: Entry[];
  onChange: (selected: Entry[]) => void;
}) {
  const { crew, selected, onChange } = props;
  const [query, setQuery] = useState('');
  const visible = useMemo(() => {
    const term = query.trim().toLowerCase();
    return crew.filter((entry) =>
      crewOption(entry).name.toLowerCase().includes(term),
    );
  }, [crew, query]);

  const remove = (id: string) =>
    onChange(selected.filter((entry) => entry.id !== id));

  return (
    <Stack vertical>
      {selected.length > 0 && (
        <Stack.Item>
          <Stack wrap="wrap">
            {selected.map((entry) => (
              <Stack.Item key={entry.id}>
                <Button
                  compact
                  icon="xmark"
                  tooltip={`Убрать ${entry.name} из исполнителей`}
                  onClick={() => remove(entry.id)}
                >
                  {entry.name}
                </Button>
              </Stack.Item>
            ))}
          </Stack>
        </Stack.Item>
      )}
      <Stack.Item>
        <Input
          fluid
          value={query}
          onChange={setQuery}
          placeholder="Поиск по имени или должности"
        />
      </Stack.Item>
      <Stack.Item>
        <Box maxHeight={8} style={{ overflowY: 'auto' }}>
          {visible.map((entry) => {
            const checked = selected.some((member) => member.id === entry.id);
            return (
              <Button.Checkbox
                key={entry.id}
                fluid
                checked={checked}
                onClick={() =>
                  checked ? remove(entry.id) : onChange([...selected, entry])
                }
              >
                {crewOption(entry).name}
              </Button.Checkbox>
            );
          })}
          {!visible.length && (
            <Box color="label">
              {crew.length
                ? 'Сотрудники не найдены.'
                : 'Нет доступных сотрудников.'}
            </Box>
          )}
        </Box>
      </Stack.Item>
    </Stack>
  );
}

function TaskForm(props: { close: () => void }) {
  const { act, data } = useBackend<CommandData>();
  const [title, setTitle] = useState('');
  const [description, setDescription] = useState('');
  const [assignees, setAssignees] = useState<Entry[]>([]);
  const [role, setRole] = useState('');
  const [assignRole, setAssignRole] = useState(false);
  const [priority, setPriority] = useState('');
  const [deadline, setDeadline] = useState('');
  const crew = (data.crew ?? []).filter(
    (entry) => entry.canTask == null || entry.canTask,
  );
  const roles = (data.roles ?? []).filter(
    (entry) => entry.id !== 'adjunct' && entry.id !== 'captain',
  );
  const validAssignees =
    assignees.length > 0 &&
    assignees.every((entry) =>
      crew.some((candidate) => candidate.id === entry.id),
    );
  const validRole = data.canAdmin && roles.some((entry) => entry.id === role);
  const minutes = wholeNumber(deadline);

  return (
    <Section
      title="Новое поручение"
      buttons={
        <Button icon="arrow-left" onClick={props.close}>
          К поручениям
        </Button>
      }
    >
      <LabeledList>
        <LabeledList.Item label="Название">
          <Input
            autoFocus
            fluid
            maxLength={120}
            value={title}
            onChange={setTitle}
            placeholder="Какой результат нужен"
          />
        </LabeledList.Item>
        <LabeledList.Item label="Описание">
          <TextArea
            fluid
            height="5rem"
            maxLength={1000}
            value={description}
            onChange={setDescription}
            placeholder="Подробности, если нужны"
          />
        </LabeledList.Item>
        <LabeledList.Item label="Кому">
          {!!data.canAdmin && roles.length > 0 && (
            <Box mb={0.75}>
              <Button
                selected={!assignRole}
                onClick={() => setAssignRole(false)}
              >
                Сотрудникам
              </Button>
              <Button selected={assignRole} onClick={() => setAssignRole(true)}>
                По должности
              </Button>
            </Box>
          )}
          {assignRole ? (
            <EntrySelect
              options={roles}
              value={role}
              placeholder="Выберите должность главы"
              onChange={setRole}
            />
          ) : (
            <AssigneePicker
              crew={crew}
              selected={assignees}
              onChange={setAssignees}
            />
          )}
        </LabeledList.Item>
        <LabeledList.Item label="Приоритет">
          <EntrySelect
            options={[
              { id: 'normal', name: 'Обычный' },
              { id: 'urgent', name: 'Срочный' },
            ]}
            value={priority || 'normal'}
            onChange={setPriority}
            placeholder="Обычный"
          />
        </LabeledList.Item>
        <LabeledList.Item label="Срок, мин.">
          <Input
            width={16}
            value={deadline}
            onChange={setDeadline}
            placeholder="Без срока"
          />
        </LabeledList.Item>
      </LabeledList>
      <Box mt={1}>
        <Button
          className="CommandTablet__primary"
          icon="check"
          disabled={
            !title.trim() ||
            (assignRole ? !validRole : !validAssignees) ||
            (!!deadline && !minutes)
          }
          onClick={() => {
            act('create_task', {
              title: title.trim(),
              description: description.trim(),
              targets: assignRole
                ? undefined
                : assignees.map((entry) => entry.id),
              role: assignRole ? role : undefined,
              priority: priority || undefined,
              deadline: minutes ? `${minutes} мин.` : undefined,
            });
            props.close();
          }}
        >
          Назначить поручение
        </Button>
      </Box>
    </Section>
  );
}

function TaskDetail(props: { task: Task; close: () => void }) {
  const { task, close } = props;
  const { act, data } = useBackend<CommandData>();
  const [comment, setComment] = useState('');
  const [assignees, setAssignees] = useState<Entry[]>();
  const active = task.status !== 'closed' && task.status !== 'canceled';
  const report = active && !!task.canReport && !data.adjunct;
  const manage = active && !!task.canClose && !data.adjunct;
  const crew = (data.crew ?? []).filter(
    (entry) => entry.canTask == null || entry.canTask,
  );
  const currentAssignees = task.assignees ?? [];
  const changedAssignees =
    assignees?.length !== currentAssignees.length ||
    assignees.some(
      (entry) => !currentAssignees.some((current) => current.id === entry.id),
    );
  const update = (status: string) => {
    act('update_task', { id: task.id, status, comment: comment.trim() });
    setComment('');
  };

  return (
    <Section
      title={task.title}
      buttons={
        <Button icon="arrow-left" onClick={close}>
          К поручениям
        </Button>
      }
    >
      <LabeledList>
        <LabeledList.Item label="Состояние">
          <Status value={task.status} states={taskStates} />
        </LabeledList.Item>
        <LabeledList.Item label="Автор">{task.author}</LabeledList.Item>
        <LabeledList.Item label="Исполнители">
          <Box style={{ overflowWrap: 'anywhere' }}>{task.target}</Box>
        </LabeledList.Item>
        {task.priority && (
          <LabeledList.Item label="Приоритет">
            {task.priority === 'urgent'
              ? 'Срочный'
              : task.priority === 'normal'
                ? 'Обычный'
                : task.priority}
          </LabeledList.Item>
        )}
        {task.deadline && (
          <LabeledList.Item label="Срок">{task.deadline}</LabeledList.Item>
        )}
      </LabeledList>
      {(!!task.description || !!task.comment) && (
        <dl className="CommandTabletRecords__notes">
          {!!task.description && (
            <>
              <dt>Описание</dt>
              <dd>{task.description}</dd>
            </>
          )}
          {!!task.comment && (
            <>
              <dt>Последний комментарий</dt>
              <dd>{task.comment}</dd>
            </>
          )}
        </dl>
      )}
      {(report || manage) && (
        <Box mt={2}>
          <TextArea
            fluid
            height="4rem"
            maxLength={600}
            value={comment}
            onChange={setComment}
            aria-label="Комментарий к поручению"
            placeholder="Результат, препятствие или причина изменения"
          />
          <Box mt={1}>
            {report && (task.status === 'new' || task.status === 'blocked') && (
              <Button
                className="CommandTablet__primary"
                icon="play"
                onClick={() => update('working')}
              >
                Взять в работу
              </Button>
            )}
            {report && task.status === 'working' && (
              <>
                <Button
                  className="CommandTablet__primary"
                  icon="check"
                  onClick={() => update('review')}
                >
                  Сдать на проверку
                </Button>
                <Button
                  icon="triangle-exclamation"
                  disabled={!comment.trim()}
                  onClick={() => update('blocked')}
                >
                  Сообщить о препятствии
                </Button>
              </>
            )}
            {manage && task.status === 'review' && (
              <>
                <Button
                  className="CommandTablet__primary"
                  icon="check"
                  onClick={() => update('closed')}
                >
                  Принять результат
                </Button>
                <Button
                  icon="rotate-left"
                  disabled={!comment.trim()}
                  onClick={() => update('working')}
                >
                  Вернуть на доработку
                </Button>
              </>
            )}
            {manage && (
              <Button.Confirm
                color="bad"
                icon="xmark"
                disabled={!comment.trim()}
                confirmContent="Подтвердить отмену"
                onClick={() => update('canceled')}
              >
                Отменить поручение
              </Button.Confirm>
            )}
          </Box>
          {manage && crew.length > 0 && (
            <Box mt={1}>
              {assignees ? (
                <>
                  <AssigneePicker
                    crew={crew}
                    selected={assignees}
                    onChange={setAssignees}
                  />
                  <Box mt={1}>
                    <Button
                      className="CommandTablet__primary"
                      icon="check"
                      disabled={
                        !changedAssignees ||
                        !assignees.length ||
                        assignees.some(
                          (entry) =>
                            !crew.some(
                              (candidate) => candidate.id === entry.id,
                            ),
                        )
                      }
                      onClick={() => {
                        act('update_task', {
                          id: task.id,
                          targets: assignees.map((entry) => entry.id),
                          comment: comment.trim(),
                        });
                        setAssignees(undefined);
                        setComment('');
                      }}
                    >
                      Сохранить исполнителей
                    </Button>
                    <Button onClick={() => setAssignees(undefined)}>
                      Свернуть
                    </Button>
                  </Box>
                </>
              ) : (
                <Button
                  icon="user-pen"
                  onClick={() => setAssignees(currentAssignees)}
                >
                  Изменить исполнителей
                </Button>
              )}
            </Box>
          )}
        </Box>
      )}
      {!!task.history?.length && (
        <Box mt={2}>
          <Box bold mb={1}>
            Ход поручения
          </Box>
          <Stack vertical>
            {task.history.map((entry, index) => (
              <Stack.Item
                key={entry.id ?? index}
                className="candystripe"
                p={0.75}
              >
                <Box color="label">
                  {entry.time} · {entry.actor}
                </Box>
                <Status value={entry.type} states={taskStates} />
                {!!entry.reason && (
                  <Box style={{ overflowWrap: 'anywhere' }}>{entry.reason}</Box>
                )}
              </Stack.Item>
            ))}
          </Stack>
        </Box>
      )}
    </Section>
  );
}
