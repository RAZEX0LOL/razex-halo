const ru =
  (new URLSearchParams(location.search).get("lang") ||
    navigator.language.split("-")[0]) === "ru";
document.documentElement.lang = ru ? "ru" : "en";
if (ru) {
  document.title = "RazexHalo — верхняя панель для Mac";
  document
    .querySelectorAll("[data-ru]")
    .forEach((el) => (el.textContent = el.dataset.ru));
}
document
  .querySelector('.langs [lang="' + document.documentElement.lang + '"]')
  .setAttribute("aria-current", "page");
const language = document.documentElement.lang;
const labels = {
  actions: [
    "Image conversion in the top panel",
    "Конвертация фото на верхней панели",
  ],
  music: [
    "Music controls in the top panel",
    "Управление музыкой в верхней панели",
  ],
  shelf: [
    "Temporary shelf with three sample files",
    "Временная полка с тремя тестовыми файлами",
  ],
  image: ["Radial menu for a PNG image", "Кольцо действий для изображения PNG"],
  pdf: ["Radial menu for a PDF", "Кольцо действий для PDF"],
  video: ["Radial menu for a video", "Кольцо действий для видео"],
  panel: [
    "Recording of the panel opening, switching tabs and closing",
    "Запись раскрытия панели, переключения вкладок и сворачивания",
  ],
};

for (const gallery of document.querySelectorAll("[data-gallery]")) {
  const capture = gallery.querySelector(".capture");
  const choices = gallery.querySelectorAll("[data-shot]");
  const play = gallery.querySelector(".play");
  const playLabel = play?.textContent;
  let selected = gallery.querySelector('[aria-pressed="true"]').dataset.shot;
  let replayURL;
  let timer;
  let request;
  function show(shot) {
    selected = shot;
    clearTimeout(timer);
    request?.abort();
    if (replayURL) URL.revokeObjectURL(replayURL);
    replayURL = undefined;
    if (play) {
      play.textContent = playLabel;
      play.disabled = false;
    }
    capture.src = `media/${language}-${shot}.png`;
    capture.alt = labels[shot][Number(ru)];
    for (const button of choices)
      button.setAttribute("aria-pressed", button.dataset.shot === shot);
  }
  show(selected);
  for (const button of choices)
    button.onclick = () => show(button.dataset.shot);
  if (!play) continue;
  play.onclick = async () => {
    if (replayURL) {
      show(selected);
      return;
    }
    play.disabled = true;
    const control = (request = new AbortController());
    try {
      const response = await fetch(`media/${language}-panel.webp`, {
        signal: control.signal,
      });
      if (!response.ok) throw Error(response.statusText);
      const blob = await response.blob();
      if (control.signal.aborted) return;
      replayURL = URL.createObjectURL(blob);
      capture.src = replayURL;
      capture.alt = labels.panel[Number(ru)];
      for (const button of choices)
        button.setAttribute("aria-pressed", "false");
      play.disabled = false;
      play.textContent = ru ? "■ Остановить" : "■ Stop";
      timer = setTimeout(() => show(selected), 6450);
    } catch (error) {
      if (control.signal.aborted) return;
      show(selected);
      play.textContent = ru ? "Повторить" : "Retry";
    }
  };
}
