// Writes 16 seconds of simple music (kick, bass, hats and chords at 120 beats a minute) for the checks. Usage: node beat.mjs beat.wav
import { writeFileSync } from "node:fs";
const rate = 44100, n = rate * 16, data = Buffer.alloc(44 + n * 4);
data.write("RIFF"); data.writeUInt32LE(36 + n * 4, 4); data.write("WAVEfmt ", 8); data.writeUInt32LE(16, 16); data.writeUInt16LE(1, 20); data.writeUInt16LE(2, 22);
data.writeUInt32LE(rate, 24); data.writeUInt32LE(rate * 4, 28); data.writeUInt16LE(4, 32); data.writeUInt16LE(16, 34); data.write("data", 36); data.writeUInt32LE(n * 4, 40);
const chords = [[220, 261.6, 329.6], [174.6, 220, 261.6], [261.6, 329.6, 392], [196, 246.9, 293.7]];
for (let i = 0; i < n; i++) {
  const t = i / rate, beat = t % 0.5, off = (t + 0.25) % 0.5, chord = chords[Math.floor(t / 2) % 4], sin = (f) => Math.sin(2 * Math.PI * f * t);
  const kick = Math.sin(2 * Math.PI * (45 * beat + 9 * (1 - Math.exp(-beat * 28)))) * Math.exp(-beat * 9) * 0.6;
  const v = kick + sin(chord[0] / 4) * 0.16 + (Math.random() - 0.5) * Math.exp(-off * 60) * 0.3 + chord.reduce((a, f) => a + sin(f) * 0.06, 0);
  const s = Math.round(Math.max(-1, Math.min(1, v)) * 32000);
  data.writeInt16LE(s, 44 + i * 4); data.writeInt16LE(s, 46 + i * 4);
}
writeFileSync(process.argv[2], data);
