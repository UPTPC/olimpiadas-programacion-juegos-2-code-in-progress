import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

// El ruido con semilla fija hace reproducibles los archivos PCM del proyecto.

const root = fileURLToPath(new URL('../assets/audio/', import.meta.url));
const writeAudio = process.argv.includes('--write');
const rate = 22050;
let state = 875612;
const noise = () => {
  state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
  return state / 2147483648 - 1;
};
const wave = (freq, time) => Math.sin(2 * Math.PI * freq * time);
const clamp = (value) => Math.max(-1, Math.min(1, value));
const pulse = (time, start, decay) => time < start ? 0 : Math.exp(-(time - start) * decay) * Math.min(1, (time - start) * 180);
const functions = {
  step: [.38, (t, lo, hi) => pulse(t, 0, 11) * (.65 * wave(66 - 36*t, t) * Math.exp(-14*t) + lo *.73 + hi*.19) + pulse(t,.092,23)*(lo*.47+hi*.12)],
  run: [.41, (t, lo, hi) => pulse(t, 0, 10) * (.72 * wave(59 - 19*t, t) * Math.exp(-13*t) + lo*.88 + hi*.29) + pulse(t,.102,18)*(lo*.48+hi*.24)],
  stalk: [.84, (t, lo, hi) => pulse(t,0,7)*(lo*.83+hi*.25+.64*wave(42-9*t,t)*Math.exp(-10*t)) + pulse(t,.22,6)*(lo*.42+hi*.29)],
  door: [1.18, (t, lo, hi) => pulse(t,0,5)*(lo*.72+wave(59,t)*.45+wave(113,t)*.14) + pulse(t,.39,9)*(hi*.22+lo*.91+wave(45,t)*.54)],
  rumble: [2.5, (t, lo, hi) => Math.sin(Math.PI*t/2.5) * (lo*.41+wave(37,t)*.31+wave(57,t)*.19+wave(63,t)*.11+hi*.095)],
  motor: [.58, (t, lo, hi) => pulse(t,0,7)*(lo*.63+wave(62,t)*.42+wave(125,t)*.18+hi*.20)+pulse(t,.14,9)*(lo*.33+wave(287,t)*.16)],
  wet: [.87, (t, lo, hi) => pulse(t,.03,7)*(lo*.63+hi*.23+wave(178-80*t,t)*.28) + pulse(t,.21,8)*(lo*.55 + wave(84,t)*.23)],
  knot: [.27, (t, lo, hi) => pulse(t,0,24)*(hi*.65+lo*.66+wave(263,t)*.23)],
  pull: [.63, (t, lo, hi) => pulse(t,.04,8)*(hi*.32+lo*.73+wave(110-75*t,t)*.26)+pulse(t,.24,11)*(lo+.23*hi)],
  seam: [.72, (t, lo, hi) => pulse(t,0,6)*(hi*.56+lo*.86+wave(76,t)*.27)*(.69 + .31*wave(28,t))],
  breath: [1.45, (t, lo, hi) => Math.sin(Math.PI*t/1.45)**2 * (lo*.94+hi*.21 + wave(93,t)*.11) * (.64+.31*wave(2.6,t))],
  whisper: [2.25, (t, lo, hi) => Math.sin(Math.PI*t/2.25)**2 * (hi*.57+lo*.49+wave(151+3*wave(2.2,t),t)*.13) * (.56+.4*wave(2.18,t))],
  rip: [.9, (t, lo, hi) => pulse(t,.03,5)*(hi*.61+lo*.64)*(.55+.45*wave(34,t)) + pulse(t,.24,13)*(lo*.8+wave(117,t)*.21)],
  bite: [1.22, (t, lo, hi) => [0,.19,.48].reduce((sum, start) => sum + pulse(t,start,12)*(hi*.44+lo*.72+wave(98 - Math.min(48,t*26),t)*.34),0)],
  key: [.67, (t, lo, hi) => pulse(t,0,6)*(wave(611,t)*.23 + wave(873,t)*.14 + wave(1276,t)*.055) + pulse(t,.11,9)*(wave(699,t)*.19+hi*.18)],
  click: [.24, (t, lo, hi) => pulse(t,0,24)*(hi*.5+wave(350,t)*.21+lo*.39)],
  drip: [.56, (t, lo, hi) => pulse(t,.02,11)*(wave(380+73*Math.exp(-16*t),t)*.44+wave(600-570*t,t)*.22+lo*.22)],
  room: [24, (t, lo, hi) => (.12*wave(41,t)+.13*wave(58,t)+.072*wave(60,t)+.025*wave(116,t)+.014*wave(180,t))*(.67+.12*wave(1/8,t)+.12*wave(1/6,t)) + Math.sin(Math.PI*t/24)**2*(lo*.24+hi*.041) + .09*wave(34,t)*Math.sin(Math.PI*t/12)**2],
};

function wav(duration, sample) {
  const length = Math.round(duration * rate);
  const out = Buffer.alloc(44 + length*2);
  out.write('RIFF');
  out.writeUInt32LE(out.length - 8, 4);
  out.write('WAVEfmt ', 8);
  out.writeUInt32LE(16, 16);
  out.writeUInt16LE(1, 20);
  out.writeUInt16LE(1, 22);
  out.writeUInt32LE(rate, 24);
  out.writeUInt32LE(rate * 2, 28);
  out.writeUInt16LE(2, 32);
  out.writeUInt16LE(16, 34);
  out.write('data', 36);
  out.writeUInt32LE(length * 2, 40);
  let low = 0;
  for (let i = 0; i < length; i++) {
    const n = noise();
    low += (n - low) * .14;
    const t = i / rate;
    out.writeInt16LE(Math.round(clamp(sample(t, low, n - low)) * 32000), 44 + i*2);
  }
  return out;
}
for (const [kind, args] of Object.entries(functions)) {
  const destination = path.join(root, `${kind}.wav`);
  const generated = wav(...args);
  if (writeAudio) {
    await fs.writeFile(destination, generated);
  } else if (!generated.equals(await fs.readFile(destination))) {
    throw new Error(`La muestra generada difiere del archivo ${kind}.wav`);
  }
}
console.log(`${Object.keys(functions).length} WAV ${writeAudio ? 'generados' : 'verificados'}.`);
