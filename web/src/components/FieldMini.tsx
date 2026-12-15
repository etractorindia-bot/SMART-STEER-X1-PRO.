import type { FieldSetup } from '../lib/types';

/** Pass centre lines, same rule as the Android planner (even spacing edge to edge). */
export function passLines(f: FieldSetup): number[] {
  const usable = f.width - 2 * f.headland - f.implementWidth;
  const nominal = f.implementWidth * (1 - f.overlapPercent / 100);
  if (!(usable > 1e-9) || !(nominal > 0)) return [f.headland + f.implementWidth / 2];
  const n = Math.min(2000, Math.ceil(usable / nominal - 1e-9) + 1);
  const spacing = usable / (n - 1);
  return Array.from({ length: n }, (_, k) => f.headland + f.implementWidth / 2 + k * spacing);
}

interface Props {
  field?: FieldSetup;
  /** Passes fully done (0-based count). */
  passesDone?: number;
  x?: number;
  y?: number;
  heading?: number;
  working?: boolean;
}

/** Small to-scale field map with worked swaths and the tractor. */
export default function FieldMini({ field, passesDone = 0, x, y, heading = Math.PI / 2, working }: Props) {
  if (!field || !(field.width > 0) || !(field.length > 0)) {
    return (
      <svg viewBox="0 0 100 60" role="img" aria-label="No field">
        <text x="50" y="32" textAnchor="middle" fill="#8ea6c3" fontSize="6">No field loaded</text>
      </svg>
    );
  }
  const { width: W, length: L, headland: h, implementWidth: iw } = field;
  const pad = Math.max(W, L) * 0.04;
  const lines = passLines(field);
  const unit = Math.max(W, L) / 100; // ~1% of field, for strokes and tractor size
  const fy = (v: number) => L - v; // flip so y grows upwards like the app
  const hasPos = typeof x === 'number' && typeof y === 'number';
  const fx = Math.cos(heading);
  const fyh = Math.sin(heading);
  const s = unit * 7;
  const tractor = hasPos
    ? [
        [x! + fx * s * 0.6, y! + fyh * s * 0.6],
        [x! - fx * s * 0.4 + fyh * s * 0.32, y! - fyh * s * 0.4 - fx * s * 0.32],
        [x! - fx * s * 0.25, y! - fyh * s * 0.25],
        [x! - fx * s * 0.4 - fyh * s * 0.32, y! - fyh * s * 0.4 + fx * s * 0.32],
      ]
        .map(([a, b]) => `${a},${fy(b)}`)
        .join(' ')
    : '';

  // Long fields are drawn sideways so they fill a landscape card.
  const turn = L > W;
  return (
    <svg
      viewBox={turn ? `${-pad} ${-pad} ${L + 2 * pad} ${W + 2 * pad}` : `${-pad} ${-pad} ${W + 2 * pad} ${L + 2 * pad}`}
      preserveAspectRatio="xMidYMid meet"
      role="img"
      aria-label={`Field ${W} by ${L} metres`}
    >
      <g transform={turn ? 'matrix(0,1,1,0,0,0)' : undefined}>
      <rect x={0} y={0} width={W} height={L} fill="#24452a" stroke="#cfd8e3" strokeWidth={unit * 0.4} />
      <rect x={h} y={h} width={Math.max(0, W - 2 * h)} height={Math.max(0, L - 2 * h)} fill="#2e5b34" />
      {lines.map((lx, i) => (
        <g key={i}>
          {i < passesDone && (
            <rect x={lx - iw / 2} y={h} width={iw} height={Math.max(0, L - 2 * h)} fill="rgba(155,225,93,.5)" />
          )}
          {lines.length <= 300 && (
            <line x1={lx} x2={lx} y1={h} y2={L - h} stroke="rgba(255,255,255,.28)" strokeWidth={unit * 0.15} />
          )}
        </g>
      ))}
      {hasPos && (
        <polygon points={tractor} fill={working ? '#9be15d' : '#ffb300'} stroke="#000" strokeWidth={unit * 0.2} />
      )}
      </g>
    </svg>
  );
}
