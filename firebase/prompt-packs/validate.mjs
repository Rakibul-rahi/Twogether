// Checks the prompt packs in ./packs before they are published to Firestore `gamePacks/{packId}`.
// The app applies the same limits when it reads them (lib/features/play/domain/game_packs.dart) and skips
// anything that fails; this catches mistakes before anyone's phone has to.
// No dependencies, so `node publish.mjs --check` runs without `npm install`.

import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

export const PROMPT_PACKS = {
  wyr: { prefix: 'wr', bundled: 'wyr_prompts.dart' },
  likely: { prefix: 'lr', bundled: 'likely_prompts.dart' },
  trivia: { prefix: 'tr', bundled: 'trivia_prompts.dart' },
  sentence: { prefix: 'sr', bundled: 'sentence_prompts.dart' },
};
// Bonus words are never published: both phones and Wrapped score a bonus from the bundled list.
export const WORD_PACKS = {
  draw_easy: 'drawEasyWords',
  draw_medium: 'drawMediumWords',
  draw_hard: 'drawHardWords',
};
export const PACK_IDS = [...Object.keys(PROMPT_PACKS), ...Object.keys(WORD_PACKS)];

const MAX_TEXT = 120;
const MAX_TOPIC = 60;
const MAX_OPTION = 40;
const MAX_WORD = 40;

/** Reads the bundled prompt ids and texts, and the draw words, from the app's Dart sources. */
export function readBundled(repoRoot) {
  const dataDir = join(repoRoot, 'lib/features/play/data');
  const unescape = (s) => s.replace(/\\'/g, "'");
  const prompts = {};
  for (const [pack, { bundled }] of Object.entries(PROMPT_PACKS)) {
    const src = readFileSync(join(dataDir, bundled), 'utf8');
    const str = `'((?:[^'\\\\]|\\\\.)*)'`;
    const texts =
      pack === 'wyr'
        ? [...src.matchAll(new RegExp(`a: ${str},\\s*b: ${str}`, 'g'))].map((m) => `${unescape(m[1])}|${unescape(m[2])}`)
        : [...src.matchAll(new RegExp(`${pack === 'trivia' ? 'topic' : 'text'}: ${str}`, 'g'))].map((m) => unescape(m[1]));
    prompts[pack] = {
      ids: new Set([...src.matchAll(/id: '([^']+)'/g)].map((m) => m[1])),
      // what counts as the same prompt (as the app sees it), lowercased
      texts: new Set(texts.map((t) => t.toLowerCase())),
    };
  }
  const drawSrc = readFileSync(join(dataDir, 'draw_words.dart'), 'utf8');
  const words = {};
  for (const [pack, constName] of Object.entries(WORD_PACKS)) {
    const block = drawSrc.match(new RegExp(`const ${constName} = <String>\\[([\\s\\S]*?)\\];`));
    if (!block) throw new Error(`Couldn't find ${constName} in draw_words.dart`);
    words[pack] = new Set([...block[1].matchAll(/'((?:[^'\\]|\\.)*)'/g)].map((m) => unescape(m[1])));
  }
  return { prompts, words };
}

/** Loads ./packs/<packId>.json for every pack. */
export function readPacks(packsDir) {
  const files = readdirSync(packsDir).filter((f) => f.endsWith('.json'));
  const unknown = files.map((f) => f.slice(0, -5)).filter((id) => !PACK_IDS.includes(id));
  if (unknown.length) throw new Error(`Unknown pack file(s): ${unknown.join(', ')} (expected ${PACK_IDS.join(', ')})`);
  return Object.fromEntries(
    files.map((f) => [f.slice(0, -5), JSON.parse(readFileSync(join(packsDir, f), 'utf8'))]),
  );
}

const isText = (v, max) => typeof v === 'string' && v.trim() === v && v.length > 0 && v.length <= max;

/** Every problem with [packs] (an empty list means they can be published). */
export function validate(packs, bundled) {
  const errors = [];
  const err = (pack, msg) => errors.push(`${pack}: ${msg}`);
  for (const [pack, doc] of Object.entries(packs)) {
    const retired = doc.retired ?? [];
    if (!Array.isArray(retired) || retired.some((r) => typeof r !== 'string')) {
      err(pack, '"retired" must be a list of strings');
      continue;
    }
    if (PROMPT_PACKS[pack]) {
      const { prefix } = PROMPT_PACKS[pack];
      const allowed = new Set(['prompts', 'retired']);
      for (const k of Object.keys(doc)) if (!allowed.has(k)) err(pack, `unexpected field "${k}"`);
      const prompts = doc.prompts ?? {};
      if (typeof prompts !== 'object' || Array.isArray(prompts)) {
        err(pack, '"prompts" must be an object of id → prompt');
        continue;
      }
      const seen = new Set(bundled.prompts[pack].texts);
      const dupe = (id, text) => {
        const k = text.toLowerCase();
        if (seen.has(k)) err(pack, `${id}: "${text}" is already in the app or this pack`);
        seen.add(k);
      };
      for (const [id, p] of Object.entries(prompts)) {
        if (!new RegExp(`^${prefix}\\d{3,}$`).test(id)) err(pack, `${id}: ids look like ${prefix}001`);
        if (typeof p !== 'object' || p === null || Array.isArray(p)) {
          err(pack, `${id}: must be an object`);
          continue;
        }
        const keys = Object.keys(p);
        const only = (...names) => keys.filter((k) => !names.includes(k)).forEach((k) => err(pack, `${id}: unexpected field "${k}"`));
        if (pack === 'wyr') {
          only('a', 'b');
          if (!isText(p.a, MAX_TEXT) || !isText(p.b, MAX_TEXT)) err(pack, `${id}: "a" and "b" need text (≤ ${MAX_TEXT} chars, no spaces at the ends)`);
          else if (p.a === p.b) err(pack, `${id}: "a" and "b" are the same`);
          else dupe(id, `${p.a}|${p.b}`);
        } else if (pack === 'trivia') {
          only('topic', 'options');
          if (!isText(p.topic, MAX_TOPIC)) err(pack, `${id}: "topic" needs text (≤ ${MAX_TOPIC} chars)`);
          else dupe(id, p.topic);
          const o = p.options;
          if (!Array.isArray(o) || o.length !== 4 || o.some((x) => !isText(x, MAX_OPTION)) || new Set(o).size !== 4) {
            err(pack, `${id}: "options" must be 4 different texts (≤ ${MAX_OPTION} chars each)`);
          }
        } else {
          only('text');
          if (!isText(p.text, MAX_TEXT)) err(pack, `${id}: "text" needs text (≤ ${MAX_TEXT} chars)`);
          else if (pack === 'sentence' && !p.text.endsWith('…')) err(pack, `${id}: a sentence starter ends with "…"`);
          else dupe(id, p.text);
        }
      }
      const known = new Set([...bundled.prompts[pack].ids, ...Object.keys(prompts)]);
      for (const r of retired) if (!known.has(r)) err(pack, `retired "${r}" is not a prompt id of this pack`);
    } else if (WORD_PACKS[pack]) {
      const allowed = new Set(['words', 'retired']);
      for (const k of Object.keys(doc)) if (!allowed.has(k)) err(pack, `unexpected field "${k}"`);
      const words = doc.words ?? [];
      if (!Array.isArray(words)) {
        err(pack, '"words" must be a list');
        continue;
      }
      const seen = new Set([...bundled.words[pack]].map((w) => w.toLowerCase()));
      for (const w of words) {
        if (!isText(w, MAX_WORD)) err(pack, `"${w}" needs text (≤ ${MAX_WORD} chars)`);
        else if (seen.has(w.toLowerCase())) err(pack, `"${w}" is already in the app or this pack`);
        else seen.add(w.toLowerCase());
      }
      const known = new Set([...bundled.words[pack], ...words]);
      for (const r of retired) if (!known.has(r)) err(pack, `retired "${r}" is not a word of this level`);
    } else {
      err(pack, 'unknown pack');
    }
  }
  return errors;
}

/**
 * Problems with replacing [live] (what Firestore holds now) by [next]: a published prompt may never be
 * reworded or removed and a published word never removed, because games store prompt ids (retire instead).
 */
export function unsafeChanges(packId, live, next) {
  const errors = [];
  if (!live) return errors;
  if (PROMPT_PACKS[packId]) {
    for (const [id, p] of Object.entries(live.prompts ?? {})) {
      const n = next.prompts?.[id];
      if (!n) errors.push(`${packId}: ${id} is published and can't be removed (add it to "retired" instead)`);
      else if (JSON.stringify(sortKeys(n)) !== JSON.stringify(sortKeys(p))) {
        errors.push(`${packId}: ${id} is published and can't be changed (retire it and add a new id)`);
      }
    }
  } else {
    for (const w of live.words ?? []) {
      if (!(next.words ?? []).includes(w)) errors.push(`${packId}: "${w}" is published and can't be removed (add it to "retired" instead)`);
    }
  }
  return errors;
}

export function sortKeys(v) {
  if (Array.isArray(v)) return v.map(sortKeys);
  if (v && typeof v === 'object') return Object.fromEntries(Object.keys(v).sort().map((k) => [k, sortKeys(v[k])]));
  return v;
}
