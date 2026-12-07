const lineSelect = document.querySelector("#recording-line");
const lineText = document.querySelector("#recording-text");
const recordButton = document.querySelector("#record-button");
const saveButton = document.querySelector("#save-recording");
const playback = document.querySelector("#recording-playback");
const status = document.querySelector("#recording-status");

let lines = [];
let recorder = null;
let stream = null;
let chunks = [];
let wavBlob = null;
let playbackUrl = null;
let timer = null;
let startedAt = 0;

function selectedLine() {
  return lines[Number(lineSelect.value || 0)];
}

function clearRecording() {
  if (playbackUrl) URL.revokeObjectURL(playbackUrl);
  playbackUrl = null;
  wavBlob = null;
  playback.hidden = true;
  playback.removeAttribute("src");
  playback.load();
  saveButton.disabled = true;
}

function showLine() {
  if (recorder?.state === "recording") return;
  clearRecording();
  const line = selectedLine();
  lineText.textContent = line ? `„${line.text}”` : "Nie znaleziono kwestii poborcy.";
  status.textContent = "Gotowy do nagrania. Mikrofon zostanie uruchomiony dopiero po kliknięciu.";
}

function updateTimer() {
  const seconds = (performance.now() - startedAt) / 1000;
  status.textContent = `Nagrywanie… ${seconds.toFixed(1)} s. Kliknij „Zatrzymaj”, gdy skończysz.`;
  if (seconds >= 60 && recorder?.state === "recording") recorder.stop();
}

function encodeWav(buffer) {
  const channels = [];
  const mono = new Float32Array(buffer.length);
  for (let channel = 0; channel < buffer.numberOfChannels; channel++) {
    channels.push(buffer.getChannelData(channel));
  }
  for (let index = 0; index < mono.length; index++) {
    for (const samples of channels) mono[index] += samples[index] / channels.length;
  }
  const output = new ArrayBuffer(44 + mono.length * 2);
  const view = new DataView(output);
  const writeText = (offset, text) => {
    for (let index = 0; index < text.length; index++) view.setUint8(offset + index, text.charCodeAt(index));
  };
  writeText(0, "RIFF");
  view.setUint32(4, 36 + mono.length * 2, true);
  writeText(8, "WAVE");
  writeText(12, "fmt ");
  view.setUint32(16, 16, true);
  view.setUint16(20, 1, true);
  view.setUint16(22, 1, true);
  view.setUint32(24, buffer.sampleRate, true);
  view.setUint32(28, buffer.sampleRate * 2, true);
  view.setUint16(32, 2, true);
  view.setUint16(34, 16, true);
  writeText(36, "data");
  view.setUint32(40, mono.length * 2, true);
  for (let index = 0; index < mono.length; index++) {
    const sample = Math.max(-1, Math.min(1, mono[index]));
    view.setInt16(44 + index * 2, sample < 0 ? sample * 32768 : sample * 32767, true);
  }
  return new Blob([output], { type: "audio/wav" });
}

async function startRecording() {
  if (!navigator.mediaDevices?.getUserMedia || !window.MediaRecorder) {
    status.textContent = "Ta przeglądarka nie obsługuje nagrywania dźwięku.";
    return;
  }
  clearRecording();
  recordButton.disabled = true;
  status.textContent = "Oczekiwanie na zgodę na użycie mikrofonu…";
  try {
    stream = await navigator.mediaDevices.getUserMedia({
      audio: { noiseSuppression: false, echoCancellation: false, autoGainControl: false },
    });
    chunks = [];
    recorder = new MediaRecorder(stream);
    recorder.addEventListener("dataavailable", event => {
      if (event.data.size) chunks.push(event.data);
    });
    recorder.addEventListener("stop", async () => {
      clearInterval(timer);
      stream?.getTracks().forEach(track => track.stop());
      stream = null;
      lineSelect.disabled = false;
      recordButton.dataset.recording = "false";
      recordButton.textContent = "Nagraj ponownie";
      recordButton.disabled = false;
      status.textContent = "Przetwarzam nagranie do WAV…";
      try {
        const encoded = new Blob(chunks, { type: recorder.mimeType });
        const audioContext = new AudioContext();
        const decoded = await audioContext.decodeAudioData(await encoded.arrayBuffer());
        await audioContext.close();
        wavBlob = encodeWav(decoded);
        playbackUrl = URL.createObjectURL(wavBlob);
        playback.src = playbackUrl;
        playback.hidden = false;
        saveButton.disabled = false;
        status.textContent = `Gotowe: ${decoded.duration.toFixed(1)} s. Odsłuchaj nagranie albo zapisz WAV.`;
      } catch {
        status.textContent = "Nie udało się przetworzyć nagrania. Spróbuj nagrać je ponownie.";
      }
    });
    recorder.start(250);
    lineSelect.disabled = true;
    recordButton.disabled = false;
    recordButton.dataset.recording = "true";
    recordButton.textContent = "Zatrzymaj nagrywanie";
    startedAt = performance.now();
    timer = setInterval(updateTimer, 100);
    updateTimer();
  } catch {
    stream?.getTracks().forEach(track => track.stop());
    stream = null;
    recorder = null;
    recordButton.disabled = false;
    status.textContent = "Brak dostępu do mikrofonu. Zezwól na jego użycie dla tej strony i spróbuj ponownie.";
  }
}

recordButton.addEventListener("click", () => {
  if (recorder?.state === "recording") {
    recordButton.disabled = true;
    recorder.stop();
  } else {
    startRecording();
  }
});

lineSelect.addEventListener("change", showLine);

saveButton.addEventListener("click", async () => {
  if (!wavBlob) return;
  saveButton.disabled = true;
  recordButton.disabled = true;
  status.textContent = "Zapisuję nagranie na dysku…";
  try {
    const response = await fetch(`/api/save-recording?key=${encodeURIComponent(selectedLine().key)}`, {
      method: "POST", headers: { "Content-Type": "audio/wav" }, body: wavBlob,
    });
    const result = await response.json();
    if (!response.ok) throw new Error(result.error || "Save failed");
    status.textContent = `Zapisano: packs/voice-comparison/recordings/${result.file}`;
  } catch {
    const link = document.createElement("a");
    const url = URL.createObjectURL(wavBlob);
    link.href = url;
    link.download = `${selectedLine().key}.wav`;
    document.body.append(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
    status.textContent = `Zapisano przez pobranie pliku ${selectedLine().key}.wav. Sprawdź folder Pobrane.`;
  } finally {
    saveButton.disabled = false;
    recordButton.disabled = false;
  }
});

try {
  const polish = await fetch("/lang/pl.txt").then(response => {
    if (!response.ok) throw new Error("Language file unavailable");
    return response.text();
  });
  lines = polish.split(/\r?\n/).flatMap(row => {
    const match = row.match(/^(shout\.collector(?:_taunt|_spin)?_\d+)\s*=\s*(.+)$/);
    return match ? [{ key: match[1], text: match[2].trim() }] : [];
  });
  for (const [index, line] of lines.entries()) {
    const option = document.createElement("option");
    option.value = String(index);
    option.textContent = `${index + 1}. ${line.text}`;
    lineSelect.append(option);
  }
  showLine();
} catch {
  recordButton.disabled = true;
  status.textContent = "Nie udało się wczytać polskich kwestii poborcy.";
}
