import test from 'node:test';
import assert from 'node:assert/strict';
import { csvCell } from '../src/lib/csv.ts';

test('quotes user text and escapes embedded quotes', () => {
  assert.equal(csvCell('Field, "North"'), '"Field, ""North"""');
  assert.equal(csvCell('First\nSecond'), '"First\nSecond"');
});
test('neutralizes formula-like strings and leading whitespace', () => {
  for (const payload of ['=1+1', '+123', '-1+1', '@SUM(A1)', '  =1+1', '\ttext', '\rfoo']) {
    assert.equal(csvCell(payload), '"\'' + payload + '"');
  }
});
test('preserves ordinary numeric values and blanks', () => {
  assert.equal(csvCell(-12), '"-12"');
  assert.equal(csvCell(1.25), '"1.25"');
  assert.equal(csvCell(null), '""');
});
