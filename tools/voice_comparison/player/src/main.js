const names = {
  piper: "Piper — obecna wersja gry",
  elevenlabs: "ElevenLabs",
  azure: "Azure AI Speech",
  google: "Google Chirp 3 HD",
  supertonic: "Supertonic 3 — lokalnie",
  refined: "Supertonic 3 — 16 kroków",
  "narrator-m3-low": "Narrator M3 — ton obniżony",
  "narrator-m4-low": "Narrator M4 — ton obniżony",
  "narrator-m5-low": "Narrator M5 — ton obniżony",
  "collector-m1-low": "Poborca M1 — niski",
  "collector-m2-low": "Poborca M2 — niski",
  "collector-m3-low": "Poborca M3 — niski",
  "collector-m5-low": "Poborca M5 — niski",
  "collector-m2-deep": "Poborca M2 — bardzo niski",
  "collector-m5-deep": "Poborca M5 — bardzo niski",
  "collector-m3-hard": "Poborca M3 — szybki i twardy",
  "collector-performance-original": "Twoje nagranie — oryginał",
  "collector-performance-heavy": "Twoja interpretacja — mocna i agresywna",
};
const speakers = {
  narrator: "Narrator", elder: "Starszy", monk: "Mnich",
  merchant: "Kupiec", smith: "Kowal", hunter: "Łowczyni", collector: "Poborca",
};

const [lines, availability] = await Promise.all([
  fetch("/tools/voice_comparison/lines.json").then(response => {
    if (!response.ok) throw new Error("Nie można wczytać zestawu kwestii");
    return response.json();
  }),
  fetch("/tools/voice_comparison/availability.json").then(response => {
    if (!response.ok) throw new Error("Nie można wczytać listy nagrań");
    return response.json();
  }),
]);

const select = document.querySelector("#line-select");
const text = document.querySelector("#line-text");
const direction = document.querySelector("#line-direction");
const audio = document.querySelector("#audio");
const status = document.querySelector("#status");
const providerName = document.querySelector("#provider-name");
const voiceSelect = document.querySelector("#voice-select");
const voiceLabel = document.querySelector("#voice-label");
const buttons = [...document.querySelectorAll("[data-provider]")];
let provider = "collector-performance-heavy";

for (const [index, line] of lines.entries()) {
  const option = document.createElement("option");
  option.value = String(index);
  option.textContent = `${speakers[line.speaker]} — ${line.text.slice(0, 72)}…`;
  select.append(option);
}
select.value = String(lines.findIndex(line => line.speaker === "collector"));

function sourceFor(line, engine) {
  if (engine === "piper") return `/assets/voices/pl/${line.key}.wav`;
  if (engine === "supertonic") {
    return `/packs/voice-comparison/supertonic/${voiceSelect.value}/${line.key}.wav`;
  }
  if (engine === "refined") {
    return `/packs/voice-comparison/supertonic-refined/${line.key}.wav`;
  }
  if (engine === "collector-performance-original") {
    return `/packs/voice-comparison/recordings/${line.key}.wav`;
  }
  if (engine.startsWith("narrator-") || engine.startsWith("collector-")) {
    return `/packs/voice-comparison/${engine}/${line.key}.wav`;
  }
  return `/packs/voice-comparison/${engine}/${line.key}.wav`;
}

function update() {
  const line = lines[Number(select.value || 0)];
  if (provider.startsWith("narrator-") && line.speaker !== "narrator") provider = "piper";
  if (provider.startsWith("collector-") && line.speaker !== "collector") provider = "piper";
  text.textContent = `„${line.text}”`;
  direction.textContent = `Interpretacja: ${line.direction}`;
  voiceLabel.hidden = provider !== "supertonic";
  providerName.textContent = provider === "supertonic"
    ? `${names[provider]} — ${voiceSelect.value}`
    : names[provider];
  status.textContent = "";
  audio.src = sourceFor(line, provider);
  audio.load();
  for (const button of buttons) {
    const engine = button.dataset.provider;
    const available = availability[line.key]?.[engine];
    const enabled = engine === "supertonic"
      ? Object.values(available || {}).some(Boolean)
      : available === true;
    button.disabled = !enabled;
    button.title = enabled ? `Odtwórz: ${names[engine]}` : "Próbka nie została jeszcze wygenerowana";
    button.setAttribute("aria-pressed", String(engine === provider));
    if (button.classList.contains("narrator-choice")) {
      button.hidden = line.speaker !== "narrator";
    }
    if (button.classList.contains("collector-choice")) {
      button.hidden = line.speaker !== "collector";
    }
  }
}

select.addEventListener("change", update);
voiceSelect.addEventListener("change", async () => {
  update();
  try { await audio.play(); } catch { status.textContent = "Naciśnij odtwarzanie, aby rozpocząć."; }
});
for (const button of buttons) {
  button.addEventListener("click", async () => {
    provider = button.dataset.provider;
    update();
    try {
      await audio.play();
    } catch {
      status.textContent = "Użyj przycisku odtwarzania, aby rozpocząć nagranie.";
    }
  });
}
audio.addEventListener("error", () => {
  status.textContent = "Nie udało się odtworzyć tej próbki.";
});
update();
