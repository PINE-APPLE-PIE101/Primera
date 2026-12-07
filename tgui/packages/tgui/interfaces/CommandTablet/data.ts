import type { BooleanLike } from 'tgui-core/react';

export type Entry = {
  id: string;
  name: string;
};

export const cargoSupplier = { id: 'CAR', name: 'Снабжение' };

export type OrderSource = Entry & { supplierRole?: string };

export type Budget = OrderSource & {
  balance: number;
  reserved: number;
  available: number;
  canSpend: BooleanLike;
};

export type CrewMember = Entry & {
  rank: string;
  canTask?: BooleanLike;
  canPickup?: BooleanLike;
};

export type Role = Entry & {
  canAssign?: BooleanLike;
  holder?: string;
  holderName?: string;
  members?: Entry[];
};

export type Device = Entry & {
  owner: string;
  frozen: BooleanLike;
};

export type Task = {
  id: string;
  title: string;
  description: string;
  status: string;
  author: string;
  target: string;
  assignees?: Entry[];
  comment?: string;
  priority?: string;
  deadline?: string;
  history?: HistoryEntry[];
  canReport: BooleanLike;
  canClose: BooleanLike;
};

export type Order = {
  id: string;
  groupId?: string;
  title: string;
  count: number;
  purchased: number;
  delivered: number;
  received: number;
  status: string;
  department: string;
  departmentId: string;
  supplier?: string;
  supplierName?: string;
  stationStock?: BooleanLike;
  destination: string;
  recipientName?: string;
  requesterName?: string;
  rejectionComment?: string;
  reason?: string;
  hub?: string;
  pack?: string;
  unitPrice?: number;
  total?: number;
  expires?: string;
  pickups?: OrderPickup[];
  pickupAssignment?: { offerRevision: number; assignees: Entry[] };
  canReview?: BooleanLike;
  canAccept?: BooleanLike;
  canDecline?: BooleanLike;
  canFulfill?: BooleanLike;
  canPropose: BooleanLike;
  canApprove: BooleanLike;
  canCancel: BooleanLike;
  canDispatch: BooleanLike;
  canReceive: BooleanLike;
};

export type OrderPickup = {
  id: string;
  hub: string;
  pack: string;
  remaining: number;
  revision: number;
};

export function orderActionLabel(order: Order) {
  if (order.canReview) return 'Согласовать заявку';
  if (order.canAccept && order.canPropose) return 'Выбрать способ снабжения';
  if (order.canAccept) return 'Рассмотреть заявку';
  if (order.canFulfill) return 'Отметить готовность';
  if (order.canReceive) return 'Подтвердить получение';
  if (order.canApprove) return 'Утвердить цену';
  if (order.canPropose && order.status === 'submitted')
    return 'Подобрать товар';
  if (order.canDispatch) return 'Отметить доставку';
}

export type OrderGroup = { id: string; items: Order[] };

export function groupOrders(rows: Order[]): OrderGroup[] {
  const groups = new Map<string, OrderGroup>();
  for (const row of rows) {
    const id = row.groupId ?? row.id;
    const group = groups.get(id);
    if (group) group.items.push(row);
    else groups.set(id, { id, items: [row] });
  }
  return [...groups.values()];
}

export function orderGroupTitle({ items }: OrderGroup) {
  const title = items
    .slice(0, 2)
    .map((item) => item.title)
    .join(', ');
  return items.length > 2 ? `${title} и ещё ${items.length - 2}` : title;
}

export function orderGroupActionLabel({ items }: OrderGroup) {
  for (const item of items) {
    const action = orderActionLabel(item);
    if (action) return action;
  }
}

export type HistoryEntry = {
  id?: string;
  time: string;
  type: string;
  amount?: number;
  reason: string;
  balance?: number;
  actor?: string;
  from?: string;
  to?: string;
  account?: string;
  reference?: string;
};

export type CommandData = {
  viewPage?: string;
  deviceId?: string;
  memberId?: string;
  pda: BooleanLike;
  portable: BooleanLike;
  frozen: BooleanLike;
  authenticated: BooleanLike;
  canUseActingCode?: BooleanLike;
  role?: string;
  roleLabel?: string;
  canWrite: BooleanLike;
  canAdmin: BooleanLike;
  canCargo: BooleanLike;
  cargoLogistics?: BooleanLike;
  adjunct: BooleanLike;
  notice?: string;
  noticeKind?: 'bad' | 'good';
  budgets: Budget[];
  transferBudgets?: Entry[];
  requestDepartments?: OrderSource[];
  suppliers?: Entry[];
  orderReply?: { requestId: string; orderId?: string | null };
  crew: CrewMember[];
  roles: Role[];
  devices: Device[];
  tasks: Task[];
  orders: Order[];
  history: HistoryEntry[];
  historyPage?: number;
  historyMatches?: number;
  historyTotal?: number;
  historyTypes?: Record<string, string> | [];
  historyAccounts?: BooleanLike;
  historyMoney?: BooleanLike;
  catalog?: Entry[];
  catalogHub?: string;
  hubs?: Entry[];
};

export const taskStates: Record<string, [string, string?]> = {
  new: ['Назначено', 'label'],
  working: ['В работе', 'primary'],
  blocked: ['Есть препятствие', 'bad'],
  review: ['На проверке', 'average'],
  closed: ['Закрыто', 'good'],
  canceled: ['Отменено', 'label'],
};

export const orderStates: Record<string, [string, string?]> = {
  department_review: ['На согласовании у главы', 'average'],
  awaiting_supplier: ['Ожидает исполнителя', 'average'],
  in_progress: ['В работе', 'primary'],
  submitted: ['Отправлена', 'label'],
  proposed: ['На согласовании цены', 'average'],
  approved: ['Согласована', 'good'],
  purchased: ['Закупается', 'primary'],
  ready: ['Готова к выдаче', 'primary'],
  received: ['Выдана', 'good'],
  rejected: ['Отклонена', 'bad'],
  supplier_declined: ['Отказ исполнителя', 'bad'],
  canceled: ['Отменена', 'label'],
};

export function wholeNumber(value: string, max = 10_000_000) {
  const parsed = Number(value);
  return /^\d+$/.test(value) && parsed >= 1 && parsed <= max
    ? parsed
    : undefined;
}
