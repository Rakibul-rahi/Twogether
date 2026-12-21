import assert from 'node:assert/strict';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';
import { readBundled, readPacks, unsafeChanges, validate } from './validate.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const bundled = readBundled(join(here, '../..'));

test('reads the bundled prompts and words from the app', () => {
  assert.ok(bundled.prompts.wyr.ids.has('w01'));
  assert.ok(bundled.prompts.wyr.texts.has('travel anywhere tomorrow|stay home for a perfect cozy day'));
  assert.ok(bundled.prompts.likely.texts.has('cry at a movie'));
  assert.ok(bundled.prompts.trivia.texts.has('favorite season'));
  assert.ok(!bundled.prompts.trivia.texts.has('spring'), 'options are not topics');
  assert.ok(bundled.prompts.sentence.texts.has("i feel most loved when you…"));
  assert.ok(bundled.words.draw_easy.has('Apple'));
  assert.ok(!bundled.words.draw_easy.has('Heart'), 'bonus words are separate');
});

test('the packs in the repo are valid', () => {
  assert.deepEqual(validate(readPacks(join(here, 'packs')), bundled), []);
});

test('good packs pass', () => {
  assert.deepEqual(
    validate(
      {
        wyr: { prompts: { wr001: { a: 'Stargaze', b: 'Cloud-watch' } }, retired: ['w03'] },
        likely: { prompts: { lr001: { text: 'hum while cooking' } }, retired: [] },
        trivia: { prompts: { tr001: { topic: 'favorite tree', options: ['Oak', 'Pine', 'Palm', 'Willow'] } } },
        sentence: { prompts: { sr001: { text: 'The best part of today was…' } }, retired: ['sr001'] },
        draw_easy: { words: ['Kite'], retired: ['Apple'] },
      },
      bundled,
    ),
    [],
  );
});

test('mistakes are reported', () => {
  const errors = validate(
    {
      wyr: { prompts: { w99: { a: 'x', b: 'y' }, wr001: { a: 'Same', b: 'Same' } } },
      likely: { prompts: { lr001: { text: 'Cry at a movie' }, lr002: { text: ' spaces ' } } },
      trivia: { prompts: { tr001: { topic: 'favorite tree', options: ['a', 'a', 'b', 'c'] } } },
      sentence: { prompts: { sr001: { text: 'No ellipsis', extra: 1 } }, retired: ['s999'] },
      draw_medium: { words: ['Kite', 'kite'], retired: ['Nope'] },
    },
    bundled,
  );
  for (const expected of [
    'wyr: w99: ids look like wr001',
    'wyr: wr001: "a" and "b" are the same',
    'likely: lr001: "Cry at a movie" is already in the app or this pack',
    'likely: lr002: "text" needs text',
    'trivia: tr001: "options" must be 4 different texts',
    'sentence: sr001: unexpected field "extra"',
    'sentence: sr001: a sentence starter ends with "…"',
    'sentence: retired "s999" is not a prompt id of this pack',
    'draw_medium: "kite" is already in the app or this pack',
    'draw_medium: retired "Nope" is not a word of this level',
  ]) {
    assert.ok(errors.some((e) => e.startsWith(expected)), `missing: ${expected}\n${errors.join('\n')}`);
  }
});

test('published prompts and words can only be added to or retired', () => {
  const live = { prompts: { wr001: { a: 'Tea', b: 'Coffee' } }, retired: [] };
  assert.deepEqual(unsafeChanges('wyr', live, { prompts: { wr001: { b: 'Coffee', a: 'Tea' }, wr002: { a: 'x', b: 'y' } } }), []);
  assert.match(unsafeChanges('wyr', live, { prompts: {} })[0], /can't be removed/);
  assert.match(unsafeChanges('wyr', live, { prompts: { wr001: { a: 'Tea', b: 'Juice' } } })[0], /can't be changed/);
  assert.match(unsafeChanges('draw_easy', { words: ['Kite'] }, { words: [] })[0], /can't be removed/);
  assert.deepEqual(unsafeChanges('wyr', null, { prompts: {} }), []);
});
