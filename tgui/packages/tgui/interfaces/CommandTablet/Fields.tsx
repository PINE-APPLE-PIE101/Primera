import { Box, Dropdown } from 'tgui-core/components';
import { formatMoney } from 'tgui-core/format';
import type { CrewMember, Entry } from './data';

export const crewOption = ({ id, name, rank }: CrewMember): Entry => ({
  id,
  name: rank ? `${name} · ${rank}` : name,
});

export function EntrySelect(props: {
  options: Entry[];
  value: string;
  onChange: (value: string) => void;
  placeholder: string;
  search?: boolean;
}) {
  const { options, value, onChange, placeholder, search } = props;
  const selected = options.find((entry) => entry.id === value);
  if (!search || options.length <= 8) {
    return (
      <select
        className="CommandTablet__select"
        aria-label={placeholder}
        disabled={!options.length}
        value={selected?.id ?? ''}
        onChange={(event) => onChange(event.currentTarget.value)}
      >
        {!options.some((entry) => entry.id === '') && (
          <option value="" disabled>
            {placeholder}
          </option>
        )}
        {options.map((entry) => (
          <option key={entry.id} value={entry.id}>
            {entry.name}
          </option>
        ))}
      </select>
    );
  }
  return (
    <Dropdown
      displayText={selected?.name}
      fluid
      options={options.map((entry) => ({
        value: entry.id,
        displayText: entry.name,
      }))}
      selected={value || null}
      onSelected={onChange}
      placeholder={placeholder}
      searchInput
      width="100%"
    />
  );
}

export function Credits(props: { value: number; signed?: boolean }) {
  const { value, signed } = props;
  return (
    <Box as="span" nowrap style={{ fontVariantNumeric: 'tabular-nums' }}>
      {signed && value > 0 ? '+' : ''}
      {formatMoney(value)} кр.
    </Box>
  );
}

export function Status(props: {
  value: string;
  states: Record<string, [string, string?]>;
}) {
  const { value, states } = props;
  const [label, color] = states[value] ?? [value, 'label'];
  return (
    <Box as="span" color={color}>
      {label}
    </Box>
  );
}
