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
const paths = {
  image:
    "M3 4H21V20H3Z M3 16L9 10L15 16L18 13L21 16 M17 8a1.5 1.5 0 1 1-3 0a1.5 1.5 0 1 1 3 0",
  pdf: "M5 2H14L19 7V22H5Z M14 2V7H19 M9 12H15 M9 16H13",
  video: "M2 5H15V19H2Z M15 10L22 6V18L15 14",
  zip: "M5 2H19V22H5Z M10 3V5H12V7H10V9H12V11H10 M10 14H14V18H10Z",
  path: "M10 14a5 5 0 0 0 7 0l4-4a5 5 0 0 0-7-7l-2 2 M14 10a5 5 0 0 0-7 0l-4 4a5 5 0 0 0 7 7l2-2",
  compress: "M3 3L10 10M4 10H10V4 M21 21L14 14M20 14H14V20",
  resize: "M3 10V3H10 M3 3L10 10M21 14V21H14 M21 21L14 14",
  copy: "M8 8H21V21H8Z M4 16H3V3H16V4",
  rotate: "M4 8a9 9 0 1 1 0 8 M4 2V8H10",
  text: "M3 5H21M3 10H16M3 15H21M3 20H13",
  sound: "M3 9V15M7 6V18M12 2V22M17 7V17M21 9V15",
  info: "M22 12a10 10 0 1 1-20 0a10 10 0 1 1 20 0 M12 11V17 M12 7V7.5",
};
const zip = ["zip", "Zip", "Архив"],
  path = ["path", "Copy path", "Путь"];
const sets = {
  image: [
    "Lake.heic",
    ["image", "JPEG"],
    ["copy", "PNG"],
    ["resize", "Resize", "Размер"],
    zip,
    path,
    ["compress", "Compress", "Сжать"],
  ],
  pdf: [
    "Notes.pdf",
    ["rotate", "Rotate", "Поворот"],
    ["image", "First page", "Обложка"],
    ["text", "Copy text", "Текст"],
    zip,
    path,
    ["copy", "Duplicate", "Копия"],
  ],
  video: [
    "Forest.mov",
    ["video", "MP4"],
    ["sound", "M4A"],
    ["resize", "720p"],
    zip,
    path,
    ["info", "Get info", "Сведения"],
  ],
};
const ring = document.querySelector("#ring");
function select(mode) {
  document
    .querySelectorAll("[data-mode]")
    .forEach((el) => el.setAttribute("aria-pressed", el.dataset.mode === mode));
  ring.querySelectorAll("button").forEach((el) => el.remove());
  const [file, ...actions] = sets[mode];
  function center(icon, title) {
    ring.querySelector(".core svg").innerHTML =
      '<path d="' + paths[icon] + '"/>';
    ring.querySelector("strong").textContent = title;
  }
  center(mode, file);
  actions.forEach(([icon, en, translation], index) => {
    const title = ru && translation ? translation : en;
    const b = document.createElement("button");
    const a = (index * Math.PI) / 3;
    b.style.left = 50 + 37 * Math.sin(a) + "%";
    b.style.top = 50 - 37 * Math.cos(a) + "%";
    b.innerHTML =
      '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="' +
      paths[icon] +
      '"/></svg>' +
      title;
    b.setAttribute("aria-pressed", "false");
    b.onclick = () => {
      const active = b.getAttribute("aria-pressed") === "true";
      ring
        .querySelectorAll("button")
        .forEach((el) => el.setAttribute("aria-pressed", "false"));
      b.setAttribute("aria-pressed", !active);
      if (active) center(mode, file);
      else
        center(
          icon,
          {
            JPEG: "Lake.jpg",
            PNG: "Lake.png",
            MP4: "Forest.mp4",
            M4A: "Forest.m4a",
            Zip: file + ".zip",
            Архив: file + ".zip",
          }[title] || title,
        );
    };
    ring.appendChild(b);
  });
}
document
  .querySelectorAll("[data-mode]")
  .forEach((b) => (b.onclick = () => select(b.dataset.mode)));
select("image");
for (const waves of document.querySelectorAll(".waves")) {
  for (let i = 0; i < 80; i++) {
    const y = 275 + i * 5;
    const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
    path.setAttribute(
      "d",
      `M-20 ${y} C180 ${y + 300 - i * 4},360 ${y - 360 + i * 6},640 ${y - 130 - i * 1.6}`,
    );
    path.setAttribute("fill", "none");
    path.setAttribute("stroke", "#cffaff");
    path.setAttribute("opacity", 0.26 - i * 0.0025);
    waves.appendChild(path);
  }
}
const byId = (id) => document.getElementById(id);
function showTab(name) {
  document
    .querySelectorAll("[data-tab]")
    .forEach((b) => b.setAttribute("aria-pressed", b.dataset.tab === name));
  document
    .querySelectorAll(".pane")
    .forEach((el) => (el.hidden = el.id !== name));
}
document
  .querySelectorAll("[data-tab]")
  .forEach((b) => (b.onclick = () => showTab(b.dataset.tab)));
function tile(icon, label, action) {
  const button = document.createElement("button");
  button.innerHTML =
    '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="' +
    paths[icon] +
    '"/></svg>';
  button.append(label);
  button.onclick = action;
  return button;
}
function chooseFile(mode) {
  const [file, ...options] = sets[mode];
  const list = document.querySelector("#actions .choices");
  const summary = document.querySelector("#actions .summary");
  summary.textContent = file;
  list.replaceChildren();
  for (const [icon, en, translation] of options) {
    const label = ru && translation ? translation : en;
    const button = tile(icon, label, () => {
      list
        .querySelectorAll("button")
        .forEach((b) => b.setAttribute("aria-pressed", b === button));
      summary.textContent = file + "  →  " + label;
    });
    list.append(button);
  }
}
for (const [mode, [file]] of Object.entries(sets)) {
  document.querySelector("#shelf .choices").append(
    tile(mode, file, () => {
      chooseFile(mode);
      showTab("actions");
    }),
  );
}
chooseFile("image");
const songs = ["Night Drive", "First Light", "After Hours"];
let index = 0,
  playing = true;
const slider = document.querySelector(".timeline input");
function position(value) {
  slider.value = value;
  byId("elapsed").textContent =
    Math.floor(value / 60) + ":" + String(value % 60).padStart(2, "0");
}
function skip(step) {
  index = (index + step + songs.length) % songs.length;
  byId("trackTitle").textContent = songs[index];
  document.querySelector(".art").style.filter =
    "hue-rotate(" + index * 105 + "deg)";
  position(0);
}
function playback() {
  byId("play").setAttribute(
    "aria-label",
    playing ? (ru ? "Пауза" : "Pause") : ru ? "Играть" : "Play",
  );
  byId("play")
    .querySelector("path")
    .setAttribute(
      "d",
      playing ? "M5 3H10V21H5ZM14 3H19V21H14Z" : "M6 3L21 12L6 21Z",
    );
}
byId("prev").onclick = () => skip(-1);
byId("next").onclick = () => skip(1);
byId("play").onclick = () => {
  playing = !playing;
  playback();
};
if (ru) {
  byId("prev").setAttribute("aria-label", "Предыдущий");
  byId("next").setAttribute("aria-label", "Следующий");
  slider.setAttribute("aria-label", "Позиция");
}
playback();
slider.oninput = () => position(Number(slider.value));
setInterval(() => {
  if (!playing || document.hidden || byId("music").hidden) return;
  if (slider.value === slider.max) skip(1);
  else position(Number(slider.value) + 1);
}, 1000);
