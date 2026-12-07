import { type FuelGauge, fuelShare } from './types';

function dialPoint(fraction: number, radius: number) {
  const angle = ((140 + fraction * 260) * Math.PI) / 180;
  return {
    x: 60 + radius * Math.cos(angle),
    y: 60 + radius * Math.sin(angle),
  };
}

function signedReading(value: number) {
  if (value < 0) return `−${-value}`;
  if (value > 0) return `+${value}`;
  return '0';
}

const thrustTicks = (rating: number) =>
  Array.from({ length: 21 }, (_, i) => {
    const fraction = i / 20;
    const major = i % 5 === 0;
    const from = dialPoint(fraction, major ? 38 : 42);
    const to = dialPoint(fraction, 46);
    const labelAt = dialPoint(fraction, 29);
    return (
      <g key={i}>
        <line
          className="dial-tick"
          x1={from.x}
          y1={from.y}
          x2={to.x}
          y2={to.y}
        />
        {major && (
          <text x={labelAt.x} y={labelAt.y + 2.5} textAnchor="middle">
            {signedReading(rating * (2 * fraction - 1))}
          </text>
        )}
      </g>
    );
  });

export function ThrustDial({
  label,
  caption,
  value,
  rating,
}: {
  label: string;
  caption: string;
  value: number;
  rating: number;
}) {
  return (
    <AnalogDial
      label={label}
      caption={caption}
      value={value}
      signed
      rating={rating}
    />
  );
}

function AnalogDial({
  label,
  caption,
  value,
  title,
  signed = false,
  rating = 100,
}: {
  label: string;
  caption: string;
  value: number;
  title?: string;
  signed?: boolean;
  rating?: number;
}) {
  const min = signed ? -rating : 0;
  const max = rating;
  const reading = Math.min(max, Math.max(min, value));
  const needle = dialPoint((reading - min) / (max - min), signed ? 38 : 34);
  const readout = `${signed ? signedReading(value) : reading}%`;
  return (
    <div
      className={`SpaceNavigation__dial${signed ? '' : ' SpaceNavigation__dial--fuel'}`}
      role="meter"
      aria-label={label}
      aria-valuemin={min}
      aria-valuemax={max}
      aria-valuenow={reading}
      aria-valuetext={title ?? readout}
      title={title}
    >
      <svg viewBox="0 0 120 120" aria-hidden="true">
        <circle className="dial-rim" cx="60" cy="60" r="57" />
        <circle className="dial-face" cx="60" cy="60" r="52" />
        {signed && thrustTicks(rating)}
        <line
          className="dial-needle-shadow"
          x1="61"
          y1="62"
          x2={needle.x + 1}
          y2={needle.y + 2}
        />
        <line
          className="dial-needle"
          x1="60"
          y1="60"
          x2={needle.x}
          y2={needle.y}
        />
        <circle className="dial-hub" cx="60" cy="60" r="5" />
      </svg>
      <span className="dial-value" aria-hidden="true">
        {readout}
      </span>
      <span className="dial-caption" aria-hidden="true">
        {caption}
      </span>
    </div>
  );
}

export function FuelGauges({ gauges }: { gauges: FuelGauge[] }) {
  return (
    <div className="SpaceNavigation__fuel">
      {gauges.map((gauge) => {
        const level = Math.round(fuelShare(gauge) * 100);
        return (
          <AnalogDial
            key={gauge.name}
            label={
              gauges.length === 1
                ? 'Запас топлива'
                : `Запас топлива · ${gauge.name}`
            }
            caption="ТОПЛ"
            value={level}
            title={`${gauge.name} · ${level}%, ${gauge.amount} моль`}
          />
        );
      })}
    </div>
  );
}
