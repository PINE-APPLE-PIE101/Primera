import { useEffect, useMemo, useState } from 'react';
import {
  Box,
  Button,
  Divider,
  Icon,
  Input,
  Section,
  Stack,
  Tabs,
} from 'tgui-core/components';
import { type BooleanLike, classes } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type ActionTone = 'neutral' | 'friendly' | 'aggressive' | 'species';

type ActionCategory =
  | 'friendly'
  | 'gesture'
  | 'contact'
  | 'aggressive'
  | 'species';

type FilterCategory = 'all' | ActionCategory;

type InteractionAction = {
  id: string;
  label: string;
  description?: string;
  category: ActionCategory;
  tone: ActionTone;
  icon: string;
  contact: BooleanLike;
  available?: BooleanLike;
  disabled_reason?: string;
};

type InteractionPanelData = {
  target_name: string;
  target_obscured: BooleanLike;
  target_species: string | null;
  adjacent: BooleanLike;
  distance: number;
  user_species: string;
  auto_close: BooleanLike;
  favorites?: string[];
  /** Dynamic per-action block reasons keyed by action id (sent in ui_data). */
  disabled_reasons?: Record<string, string>;
  /** Static action catalog (sent once in ui_static_data). */
  actions: InteractionAction[];
};

const CATEGORY_ORDER: ActionCategory[] = [
  'friendly',
  'gesture',
  'contact',
  'aggressive',
  'species',
];

const CATEGORY_META: Record<FilterCategory, { label: string; icon: string }> =
  {
    all: { label: 'Все', icon: 'sliders' },
    friendly: { label: 'Дружба', icon: 'heart' },
    gesture: { label: 'Жесты', icon: 'hand-peace' },
    contact: { label: 'Контакт', icon: 'handshake' },
    aggressive: { label: 'Агрессия', icon: 'bolt' },
    species: { label: 'Видовые', icon: 'paw' },
  };

const matchesCategory = (
  action: InteractionAction,
  category: FilterCategory,
): boolean => {
  if (category === 'all') {
    return true;
  }
  if (category === 'contact') {
    return Boolean(action.contact);
  }
  return action.category === category;
};

const resolveAvailability = (
  action: InteractionAction,
  disabledReasons?: Record<string, string>,
): { available: boolean; reason?: string } => {
  if (disabledReasons && action.id in disabledReasons) {
    return { available: false, reason: disabledReasons[action.id] };
  }
  if (disabledReasons) {
    return { available: true };
  }
  return {
    available: Boolean(action.available),
    reason: action.disabled_reason,
  };
};

const ActionCard = (props: {
  action: InteractionAction;
  available: boolean;
  disabledReason?: string;
  isFavorite: boolean;
  onTrigger: (id: string) => void;
  onToggleFavorite: (id: string) => void;
}) => {
  const {
    action,
    available,
    disabledReason,
    isFavorite,
    onTrigger,
    onToggleFavorite,
  } = props;
  const contact = Boolean(action.contact);
  const subtitle = available
    ? action.description || (contact ? 'Вплотную' : 'На расстоянии')
    : disabledReason || 'Недоступно';

  return (
    <Stack align="stretch" g={0.35} className="InteractionPanel__cardRow">
      <Stack.Item grow>
        <Button
          fluid
          disabled={!available}
          tooltip={
            available ? undefined : disabledReason || 'Действие недоступно'
          }
          className={classes([
            'InteractionPanel__actionBtn',
            `InteractionPanel__actionBtn--${action.tone}`,
          ])}
          onClick={() => available && onTrigger(action.id)}
        >
          <Stack align="center" g={0.8}>
            <Stack.Item>
              <Box className="InteractionPanel__iconBadge">
                <Icon name={action.icon} />
              </Box>
            </Stack.Item>
            <Stack.Item grow className="InteractionPanel__cardText">
              <Box className="InteractionPanel__cardLabel">{action.label}</Box>
              <Box className="InteractionPanel__cardMeta">{subtitle}</Box>
            </Stack.Item>
            {!available ? (
              <Stack.Item>
                <Icon name="lock" className="InteractionPanel__cardFlag" />
              </Stack.Item>
            ) : contact ? (
              <Stack.Item>
                <Icon name="hand" className="InteractionPanel__cardFlag" />
              </Stack.Item>
            ) : null}
          </Stack>
        </Button>
      </Stack.Item>

      <Stack.Item>
        <Button
          color="transparent"
          icon="star"
          verticalAlignContent="middle"
          iconColor={isFavorite ? 'yellow' : undefined}
          className={classes([
            'InteractionPanel__favBtn',
            isFavorite && 'InteractionPanel__favBtn--active',
          ])}
          onClick={() => onToggleFavorite(action.id)}
        />
      </Stack.Item>
    </Stack>
  );
};

export const InteractionPanel = () => {
  const { act, data } = useBackend<InteractionPanelData>();
  const {
    target_name,
    target_obscured,
    target_species,
    adjacent,
    distance,
    user_species,
    auto_close,
    favorites,
    disabled_reasons,
    actions = [],
  } = data;

  const [category, setCategory] = useState<FilterCategory>('all');
  const [searchQuery, setSearchQuery] = useState('');
  const [onlyAvailable, setOnlyAvailable] = useState(false);
  const [onlyFavorites, setOnlyFavorites] = useState(false);

  // Optimistic overrides keep toggles responsive both in BYOND and offline preview.
  const [autoCloseOverride, setAutoCloseOverride] = useState<boolean | null>(
    null,
  );
  const [favoritesOverride, setFavoritesOverride] = useState<string[] | null>(
    null,
  );

  useEffect(() => {
    setAutoCloseOverride(null);
  }, [auto_close]);

  useEffect(() => {
    setFavoritesOverride(null);
  }, [favorites]);

  const effectiveAutoClose = autoCloseOverride ?? Boolean(auto_close);
  const effectiveFavorites = favoritesOverride ?? favorites ?? [];
  const favoriteSet = useMemo(
    () => new Set(effectiveFavorites),
    [effectiveFavorites],
  );

  const handleToggleAutoClose = () => {
    const next = !effectiveAutoClose;
    setAutoCloseOverride(next);
    act('toggle_auto_close', { enabled: next });
  };

  const handleToggleFavorite = (id: string) => {
    const next = favoriteSet.has(id)
      ? effectiveFavorites.filter((item) => item !== id)
      : [...effectiveFavorites, id];
    setFavoritesOverride(next);
    act('toggle_favorite', { id });
  };

  const resolvedActions = useMemo(
    () =>
      actions.map((action) => {
        const status = resolveAvailability(action, disabled_reasons);
        return {
          action,
          available: status.available,
          disabledReason: status.reason,
        };
      }),
    [actions, disabled_reasons],
  );

  const hasSpeciesActions = useMemo(
    () => actions.some((action) => action.category === 'species'),
    [actions],
  );

  const visibleTabs = useMemo<FilterCategory[]>(() => {
    const base: FilterCategory[] = [
      'all',
      'friendly',
      'gesture',
      'contact',
      'aggressive',
    ];
    if (hasSpeciesActions || category === 'species') {
      base.push('species');
    }
    return base;
  }, [hasSpeciesActions, category]);

  const tabCounts = useMemo(() => {
    const counts: Record<FilterCategory, number> = {
      all: actions.length,
      friendly: 0,
      gesture: 0,
      contact: 0,
      aggressive: 0,
      species: 0,
    };
    for (const action of actions) {
      counts[action.category] += 1;
      if (action.contact && action.category !== 'contact') {
        counts.contact += 1;
      }
    }
    return counts;
  }, [actions]);

  const filteredActions = useMemo(() => {
    const query = searchQuery.trim().toLowerCase();
    return resolvedActions.filter((entry) => {
      const { action, available } = entry;
      if (!matchesCategory(action, category)) {
        return false;
      }
      if (onlyAvailable && !available) {
        return false;
      }
      if (onlyFavorites && !favoriteSet.has(action.id)) {
        return false;
      }
      if (query) {
        const labelMatch = action.label.toLowerCase().includes(query);
        const descMatch =
          action.description?.toLowerCase().includes(query) ?? false;
        if (!labelMatch && !descMatch) {
          return false;
        }
      }
      return true;
    });
  }, [
    resolvedActions,
    category,
    onlyAvailable,
    onlyFavorites,
    favoriteSet,
    searchQuery,
  ]);

  const groupedSections = useMemo(() => {
    const groups: {
      category: ActionCategory;
      items: typeof filteredActions;
    }[] = [];
    for (const cat of CATEGORY_ORDER) {
      const items = filteredActions.filter(
        (entry) => entry.action.category === cat,
      );
      if (items.length > 0) {
        groups.push({ category: cat, items });
      }
    }
    return groups;
  }, [filteredActions]);

  const availableCount = useMemo(
    () => resolvedActions.filter((entry) => entry.available).length,
    [resolvedActions],
  );

  const showGrouped = category === 'all' && searchQuery.trim().length === 0;
  const speciesLabel = target_obscured
    ? 'Личность скрыта'
    : target_species || 'Гуманоид';

  return (
    <Window
      width={660}
      height={620}
      title="Взаимодействие с персонажем"
      theme="ss220"
    >
      <Window.Content className="InteractionPanel">
        <Stack vertical fill g={1}>
          <Stack.Item>
            <Section className="InteractionPanel__hero">
              <Stack align="center" g={1.2}>
                <Stack.Item grow>
                  <Stack vertical g={0.4}>
                    <Stack.Item>
                      <Stack align="center" g={0.8}>
                        <Stack.Item>
                          <Box className="InteractionPanel__targetName">
                            {target_name}
                          </Box>
                        </Stack.Item>
                        <Stack.Item>
                          <Box
                            px={0.8}
                            py={0.2}
                            className={classes([
                              'InteractionPanel__speciesBadge',
                              Boolean(target_obscured) &&
                                'InteractionPanel__speciesBadge--obscured',
                            ])}
                          >
                            {target_obscured ? (
                              <Icon name="user-secret" mr={0.5} />
                            ) : null}
                            {speciesLabel}
                          </Box>
                        </Stack.Item>
                      </Stack>
                    </Stack.Item>
                    <Stack.Item>
                      <Stack
                        align="center"
                        g={0.6}
                        className={classes([
                          'InteractionPanel__distanceRow',
                          adjacent
                            ? 'InteractionPanel__distanceRow--near'
                            : 'InteractionPanel__distanceRow--far',
                        ])}
                      >
                        <Stack.Item>
                          <Icon name="location-dot" />
                        </Stack.Item>
                        <Stack.Item>
                          {adjacent
                            ? 'Вплотную (1 тайл) — доступны все действия'
                            : `Дистанция: ${distance} т. — контактные действия заблокированы`}
                        </Stack.Item>
                      </Stack>
                    </Stack.Item>
                  </Stack>
                </Stack.Item>

                <Stack.Item>
                  <Button
                    icon={effectiveAutoClose ? 'check' : 'times'}
                    selected={effectiveAutoClose}
                    tooltip="Автоматически закрывать меню после выбора действия"
                    onClick={handleToggleAutoClose}
                  >
                    Автозакрытие
                  </Button>
                </Stack.Item>
              </Stack>
            </Section>
          </Stack.Item>

          <Stack.Item>
            <Tabs fluid className="InteractionPanel__tabs">
              {visibleTabs.map((tabId) => {
                const meta = CATEGORY_META[tabId];
                return (
                  <Tabs.Tab
                    key={tabId}
                    icon={meta.icon}
                    selected={category === tabId}
                    rightSlot={
                      <Box as="span" className="InteractionPanel__tabCount">
                        {tabCounts[tabId]}
                      </Box>
                    }
                    onClick={() => setCategory(tabId)}
                  >
                    {meta.label}
                  </Tabs.Tab>
                );
              })}
            </Tabs>
          </Stack.Item>

          <Stack.Item>
            <Section className="InteractionPanel__filterBar">
              <Stack align="center" g={0.8}>
                <Stack.Item>
                  <Icon
                    name="search"
                    className="InteractionPanel__searchIcon"
                  />
                </Stack.Item>
                <Stack.Item grow>
                  <Input
                    autoFocus
                    fluid
                    value={searchQuery}
                    placeholder="Поиск действия..."
                    onChange={setSearchQuery}
                  />
                </Stack.Item>
                {searchQuery.length > 0 && (
                  <Stack.Item>
                    <Button
                      icon="times"
                      tooltip="Очистить поиск"
                      onClick={() => setSearchQuery('')}
                    />
                  </Stack.Item>
                )}
                <Stack.Item>
                  <Button
                    icon="eye"
                    selected={onlyAvailable}
                    px={0.75}
                    tooltip={
                      onlyAvailable
                        ? 'Показать все действия (включая недоступные)'
                        : 'Только доступные сейчас'
                    }
                    onClick={() => setOnlyAvailable(!onlyAvailable)}
                  />
                </Stack.Item>
                <Stack.Item>
                  <Button
                    icon="star"
                    selected={onlyFavorites}
                    iconColor={onlyFavorites ? 'yellow' : undefined}
                    px={0.75}
                    tooltip={
                      onlyFavorites
                        ? 'Показать все действия'
                        : 'Только избранные'
                    }
                    onClick={() => setOnlyFavorites(!onlyFavorites)}
                  />
                </Stack.Item>
              </Stack>
            </Section>
          </Stack.Item>

          <Stack.Item grow>
            <Section fill scrollable className="InteractionPanel__section">
              {filteredActions.length === 0 ? (
                <Box className="InteractionPanel__empty">
                  <Icon name="search" size={2.2} mb={1} />
                  <Box bold mb={0.5}>
                    Нет подходящих взаимодействий
                  </Box>
                  <Box color="label" mb={1.5}>
                    Попробуйте изменить категорию, фильтры или поисковый запрос.
                  </Box>
                  <Button
                    icon="times"
                    onClick={() => {
                      setCategory('all');
                      setSearchQuery('');
                      setOnlyAvailable(false);
                      setOnlyFavorites(false);
                    }}
                  >
                    Сбросить фильтры
                  </Button>
                </Box>
              ) : showGrouped ? (
                <Stack vertical g={1.2}>
                  {groupedSections.map((group) => (
                    <Stack.Item key={group.category}>
                      <Stack
                        align="center"
                        g={0.6}
                        mb={0.6}
                        className="InteractionPanel__groupHeader"
                      >
                        <Stack.Item>
                          <Icon name={CATEGORY_META[group.category].icon} />
                        </Stack.Item>
                        <Stack.Item>
                          <Box>{CATEGORY_META[group.category].label}</Box>
                        </Stack.Item>
                        <Stack.Item grow>
                          <Divider />
                        </Stack.Item>
                      </Stack>
                      <Box className="InteractionPanel__grid">
                        {group.items.map((entry) => (
                          <ActionCard
                            key={entry.action.id}
                            action={entry.action}
                            available={entry.available}
                            disabledReason={entry.disabledReason}
                            isFavorite={favoriteSet.has(entry.action.id)}
                            onTrigger={(id) => act('interact', { id })}
                            onToggleFavorite={handleToggleFavorite}
                          />
                        ))}
                      </Box>
                    </Stack.Item>
                  ))}
                </Stack>
              ) : (
                <Box className="InteractionPanel__grid">
                  {filteredActions.map((entry) => (
                    <ActionCard
                      key={entry.action.id}
                      action={entry.action}
                      available={entry.available}
                      disabledReason={entry.disabledReason}
                      isFavorite={favoriteSet.has(entry.action.id)}
                      onTrigger={(id) => act('interact', { id })}
                      onToggleFavorite={handleToggleFavorite}
                    />
                  ))}
                </Box>
              )}
            </Section>
          </Stack.Item>

          <Stack.Item>
            <Stack
              align="center"
              justify="space-between"
              className="InteractionPanel__footer"
            >
              <Stack.Item>
                Вы: <strong>{user_species}</strong>
              </Stack.Item>
              <Stack.Item>
                Доступно сейчас:{' '}
                <strong>
                  {availableCount} из {actions.length}
                </strong>
              </Stack.Item>
            </Stack>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};
