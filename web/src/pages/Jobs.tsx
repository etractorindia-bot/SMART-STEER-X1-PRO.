import { useState } from 'react';
import { useScoped } from '../lib/useCollection';
import { acres, dateTime, km, pct } from '../lib/format';
import type { Job } from '../lib/types';
import { Empty, Loading, Modal, Progress, StateBadge } from '../components/ui';
import FieldMini from '../components/FieldMini';

function toCsv(jobs: Job[]): string {
  const head = ['Started', 'Field', 'Length m', 'Width m', 'Implement m', 'Passes', 'State', 'Progress %', 'Distance m', 'Worked acres', 'Speed km/h'];
  const rows = jobs.map((j) => [
    j.startedAt?.toDate().toISOString() ?? '',
    j.fieldName,
    j.field?.length,
    j.field?.width,
    j.field?.implementWidth,
    j.passCount,
    j.state,
    ((j.progress ?? 0) * 100).toFixed(1),
    (j.distance ?? 0).toFixed(0),
    ((j.workedAreaM2 ?? 0) / 4046.8564224).toFixed(3),
    j.speedKmh,
  ]);
  return [head, ...rows]
    .map((r) => r.map((cell) => {
      let value = String(cell ?? '');
      if (typeof cell === 'string' && /^[\t\r\n ]*[=+\-@]/.test(value)) value = `'${value}`;
      return `"${value.replace(/"/g, '""')}"`;
    }).join(','))
    .join('\n');
}

export default function Jobs() {
  const { items, loading, error } = useScoped<Job>('jobs');
  const [open, setOpen] = useState<Job | null>(null);
  const [filter, setFilter] = useState('');
  const jobs = [...items]
    .filter((j) => !filter || j.fieldName?.toLowerCase().includes(filter.toLowerCase()))
    .sort((a, b) => (b.startedAt?.toMillis() ?? 0) - (a.startedAt?.toMillis() ?? 0));

  function download() {
    const blob = new Blob([toCsv(jobs)], { type: 'text/csv' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = `x1pro-jobs-${new Date().toISOString().slice(0, 10)}.csv`;
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 0);
  }

  return (
    <>
      <header>
        <h1>Jobs &amp; reports</h1>
        <div className="spacer" />
        <input placeholder="Search field…" value={filter} onChange={(e) => setFilter(e.target.value)} style={{ maxWidth: 220 }} />
        <button className="btn ghost small" onClick={download} disabled={!jobs.length}>Export CSV</button>
      </header>
      {error && <div className="error">{error}</div>}
      {loading ? (
        <Loading />
      ) : jobs.length === 0 ? (
        <Empty>No jobs yet. A job is recorded each time a tractor starts a plan.</Empty>
      ) : (
        <div className="card table-wrap">
          <table>
            <thead>
              <tr><th>Started</th><th>Field</th><th>Status</th><th>Progress</th><th>Worked</th><th>Distance</th></tr>
            </thead>
            <tbody>
              {jobs.map((j) => (
                <tr key={j.id} className="click" onClick={() => setOpen(j)}>
                  <td>{dateTime(j.startedAt)}</td>
                  <td><b>{j.fieldName}</b></td>
                  <td><StateBadge state={j.state} /></td>
                  <td style={{ minWidth: 140 }}>
                    <div className="row" style={{ gap: 8 }}>
                      <div style={{ flex: 1 }}><Progress value={j.progress} /></div>
                      {pct(j.progress)}
                    </div>
                  </td>
                  <td>{acres(j.workedAreaM2)}</td>
                  <td>{km(j.distance)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {open && (
        <Modal title={open.fieldName} onClose={() => setOpen(null)}>
          <div className="device">
            <FieldMini field={open.field} passesDone={open.state === 'completed' ? open.passCount : Math.floor((open.progress ?? 0) * open.passCount)} />
          </div>
          <pre className="report">{open.report || 'No report text.'}</pre>
          <button
            className="btn small"
            onClick={() => navigator.clipboard.writeText(open.report || '')}
            disabled={!open.report}
          >
            Copy report
          </button>
        </Modal>
      )}
    </>
  );
}
