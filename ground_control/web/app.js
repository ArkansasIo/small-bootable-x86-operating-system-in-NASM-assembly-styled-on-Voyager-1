const systemSelect = document.querySelector("#system-select");
const commandSelect = document.querySelector("#command-select");
const rateField = document.querySelector("#rate-field");
const feedback = document.querySelector("#command-feedback");
let flightCatalog = { systems: { systems: [] }, commands: { systems: {} } };

function setConnection(connected, label = connected ? "API ONLINE" : "API OFFLINE") {
  const status = document.querySelector("#connection-label");
  status.textContent = label;
  status.classList.toggle("offline", !connected);
  status.previousElementSibling.classList.toggle("offline", !connected);
}

function prettyTime(value) {
  if (!value) return "—";
  const raw = String(value);
  const utcValue = /(?:Z|[+-]\d{2}:\d{2})$/i.test(raw) ? raw : `${raw}Z`;
  const date = new Date(utcValue);
  return Number.isNaN(date.getTime()) ? raw : date.toLocaleTimeString([], { hour12: false, timeZone: "UTC" });
}

function updateClock() {
  document.querySelector("#utc-clock").textContent = new Date().toISOString().slice(11, 19);
}

function updateCommands() {
  const previousCommand = commandSelect.value;
  commandSelect.replaceChildren();
  const commands = flightCatalog.commands.systems[systemSelect.value] ?? [];
  for (const command of commands) {
    const option = document.createElement("option");
    option.value = command.name;
    option.textContent = command.label;
    commandSelect.append(option);
  }
  if (commands.some((command) => command.name === previousCommand)) commandSelect.value = previousCommand;
  rateField.hidden = !(systemSelect.value === "FDS" && commandSelect.value === "SET_SAMPLE_RATE");
}

function renderCatalog(catalog) {
  const previousSystem = systemSelect.value;
  flightCatalog = catalog;
  systemSelect.replaceChildren();
  for (const system of catalog.systems.systems) {
    const option = document.createElement("option");
    option.value = system.system_code;
    option.textContent = `${system.system_code} · ${system.ui_name}`;
    systemSelect.append(option);
  }
  if (catalog.systems.systems.some((system) => system.system_code === previousSystem)) {
    systemSelect.value = previousSystem;
  }
  updateCommands();
}

function renderSystems(systems) {
  const container = document.querySelector("#system-grid");
  container.replaceChildren();
  for (const system of systems) {
    const card = document.createElement("article");
    card.className = "system-card";
    const statusClass = String(system.state).toLowerCase();
    const header = document.createElement("div");
    header.className = "system-card-top";
    const code = document.createElement("span");
    code.className = "system-code";
    code.textContent = system.system_code;
    const state = document.createElement("span");
    state.className = `state-pill ${statusClass}`;
    state.textContent = system.state;
    header.append(code, state);
    const name = document.createElement("p");
    name.className = "system-name";
    const systemConfig = flightCatalog.systems.systems.find((item) => item.system_code === system.system_code);
    name.textContent = systemConfig?.ui_name ?? system.display_name;
    const mode = document.createElement("div");
    mode.className = "system-mode";
    mode.innerHTML = "<span>OPERATING MODE</span>";
    const modeValue = document.createElement("strong");
    modeValue.textContent = system.mode;
    mode.append(modeValue);
    const count = document.createElement("div");
    count.className = "system-count";
    count.innerHTML = "<span>COMMANDS RECORDED</span>";
    const countValue = document.createElement("strong");
    countValue.textContent = Number(system.command_count ?? 0).toLocaleString();
    count.append(countValue);
    card.append(header, name, mode, count);
    container.append(card);
  }
}

function renderTelemetry(records) {
  const body = document.querySelector("#telemetry-body");
  body.replaceChildren();
  if (!records.length) {
    const row = body.insertRow();
    const cell = row.insertCell();
    cell.colSpan = 5;
    cell.className = "empty-row";
    cell.textContent = "No telemetry records yet.";
    return;
  }
  for (const record of records) {
    const row = body.insertRow();
    for (const value of [prettyTime(record.recorded_at), record.system_code, record.parameter_name,
      `${record.value_text}${record.units ? ` ${record.units}` : ""}`, record.quality]) {
      row.insertCell().textContent = value;
    }
    row.lastElementChild.className = "quality-cell";
  }
}

function renderEvents(records) {
  const list = document.querySelector("#event-list");
  list.replaceChildren();
  if (!records.length) {
    const empty = document.createElement("p");
    empty.className = "muted";
    empty.textContent = "No events recorded.";
    list.append(empty);
    return;
  }
  for (const record of records) {
    const item = document.createElement("article");
    item.className = "event-item";
    const time = document.createElement("time");
    time.textContent = prettyTime(record.occurred_at);
    const detail = document.createElement("div");
    const title = document.createElement("strong");
    title.textContent = `${record.system_code} / ${record.event_code}`;
    const message = document.createElement("p");
    message.textContent = record.message;
    detail.append(title, message);
    item.append(time, detail);
    list.append(item);
  }
}

function renderCommands(records) {
  const body = document.querySelector("#command-body");
  body.replaceChildren();
  if (!records.length) {
    const row = body.insertRow();
    const cell = row.insertCell();
    cell.colSpan = 6;
    cell.className = "empty-row";
    cell.textContent = "No commands recorded.";
    return;
  }
  for (const record of records) {
    const row = body.insertRow();
    for (const value of [prettyTime(record.issued_at), record.operator_name, record.system_code,
      record.command_name, record.command_state, record.result_text]) {
      row.insertCell().textContent = value;
    }
  }
}

function renderNavigation(solution) {
  const content = document.querySelector("#nav-content");
  content.replaceChildren();
  if (!solution) {
    const empty = document.createElement("p");
    empty.className = "muted";
    empty.textContent = "No navigation solution recorded.";
    content.append(empty);
    return;
  }
  const metrics = [
    ["POSITION X", solution.position_x_km, "km"],
    ["POSITION Y", solution.position_y_km, "km"],
    ["POSITION Z", solution.position_z_km, "km"],
    ["VELOCITY X", solution.velocity_x_km_s, "km/s"],
    ["VELOCITY Y", solution.velocity_y_km_s, "km/s"],
    ["VELOCITY Z", solution.velocity_z_km_s, "km/s"],
  ];
  const grid = document.createElement("div");
  grid.className = "nav-metrics";
  for (const [label, value, units] of metrics) {
    const item = document.createElement("div");
    item.className = "nav-metric";
    const caption = document.createElement("span");
    caption.textContent = label;
    const number = document.createElement("strong");
    number.textContent = `${Number(value).toLocaleString(undefined, { maximumFractionDigits: 3 })} ${units}`;
    item.append(caption, number);
    grid.append(item);
  }
  const footer = document.createElement("div");
  footer.className = "nav-footer";
  footer.textContent = `${solution.reference_frame} · ${solution.quality} · ${prettyTime(solution.solved_at)} UTC`;
  content.append(grid, footer);
}

async function getJson(path) {
  const response = await fetch(path, { headers: { Accept: "application/json" }, cache: "no-store" });
  const payload = await response.json();
  if (!response.ok) throw new Error(payload.error ?? `HTTP ${response.status}`);
  return payload;
}

async function refresh() {
  try {
    const [catalog, systems, telemetry, events, navigation, commands] = await Promise.all([
      getJson("/api/v1/catalog"), getJson("/api/v1/systems"), getJson("/api/v1/telemetry?limit=8"),
      getJson("/api/v1/events?limit=8"), getJson("/api/v1/navigation/latest"),
      getJson("/api/v1/commands?limit=8"),
    ]);
    renderCatalog(catalog);
    renderSystems(systems);
    renderTelemetry(telemetry);
    renderEvents(events);
    renderNavigation(navigation);
    renderCommands(commands);
    setConnection(true);
  } catch (error) {
    setConnection(false, "DATABASE UNAVAILABLE");
    feedback.textContent = error.message;
    feedback.classList.add("error-text");
  }
}

async function submitCommand(systemCode, command, parameters = {}) {
  const response = await fetch("/api/v1/commands", {
    method: "POST",
    headers: { "Content-Type": "application/json", Accept: "application/json" },
    body: JSON.stringify({ system_code: systemCode, command, parameters,
      operator: document.querySelector("#operator-name").value.trim() || "local-operator" }),
  });
  const payload = await response.json();
  if (!response.ok) throw new Error(payload.error ?? `HTTP ${response.status}`);
  return payload;
}

document.querySelector("#command-form").addEventListener("submit", async (event) => {
  event.preventDefault();
  const button = event.currentTarget.querySelector("button[type=submit]");
  button.disabled = true;
  feedback.classList.remove("error-text");
  feedback.textContent = "Transmitting to local simulator…";
  try {
    const parameters = commandSelect.value === "SET_SAMPLE_RATE"
      ? { hertz: Number(document.querySelector("#sample-rate").value) } : {};
    const result = await submitCommand(systemSelect.value, commandSelect.value, parameters);
    feedback.textContent = result.result;
    await refresh();
  } catch (error) {
    feedback.textContent = error.message;
    feedback.classList.add("error-text");
  } finally {
    button.disabled = false;
  }
});

document.querySelector("#solve-button").addEventListener("click", async (event) => {
  const button = event.currentTarget;
  button.disabled = true;
  try {
    const result = await submitCommand("NAV", "SOLVE");
    feedback.classList.remove("error-text");
    feedback.textContent = result.result;
    await refresh();
  } catch (error) {
    feedback.textContent = error.message;
    feedback.classList.add("error-text");
  } finally {
    button.disabled = false;
  }
});

systemSelect.addEventListener("change", updateCommands);
commandSelect.addEventListener("change", updateCommands);
updateClock();
setInterval(updateClock, 1000);
refresh();
setInterval(refresh, 5000);
