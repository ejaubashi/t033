"use strict";

const milanMessage =
  "Let’s go to Milan on Saturday evening. We should book a restaurant for four people.";
const initialItems = [
  {
    id: "milan",
    kind: "text",
    original: milanMessage,
    source: "Sample shared text",
    age: "Just now",
    summary: "Dinner in Milan",
    place: "Milan",
    groupSize: "4",
    when: "Saturday evening",
    intention: "Plan a dinner",
    confirmed: false,
    calendarState: "proposed",
    spaceIds: ["milan-weekend"],
  },
  {
    id: "weekend",
    kind: "url",
    original: "https://www.yesmilano.it/en",
    source: "Sample saved link",
    age: "Yesterday",
    summary: "A weekend in Milan",
    place: "",
    groupSize: "",
    when: "",
    intention: "Explore a destination",
    confirmed: false,
    spaceIds: ["milan-weekend"],
  },
  {
    id: "ideas",
    kind: "text",
    original:
      "A quiet place to read, a long walk, and an afternoon without a schedule.",
    source: "Sample note",
    age: "Yesterday",
    summary: "Ideas for a slower weekend",
    place: "",
    groupSize: "",
    when: "",
    intention: "Review saved ideas",
    confirmed: false,
    spaceIds: ["personal"],
  },
];

const initialSpaces = [
  {
    id: "milan-weekend",
    name: "Milan weekend",
    description: "A dinner, a destination, a plan coming together.",
  },
  {
    id: "personal",
    name: "Personal",
    description: "Ideas and intentions for everyday life.",
  },
];

const state = {
  items: structuredClone(initialItems),
  spaces: structuredClone(initialSpaces),
  tab: "today",
  page: "today",
  itemId: null,
  spaceId: null,
  returnPage: "today",
  search: "",
  permission: "ask",
};
const screen = document.querySelector("#app-screen");
const modal = document.querySelector("#modal");
let toastTimer;

function escapeHTML(value) {
  return String(value ?? "").replace(
    /[&<>"']/g,
    (character) =>
      ({
        "&": "&amp;",
        "<": "&lt;",
        ">": "&gt;",
        '"': "&quot;",
        "'": "&#39;",
      })[character],
  );
}

function itemById(id = state.itemId) {
  return state.items.find((item) => item.id === id);
}

function chevron() {
  return '<span class="chevron" aria-hidden="true"></span>';
}

function pageHeader(title, capture = true) {
  return `<div class="screen-header"><h1 tabindex="-1">${escapeHTML(title)}</h1>
    ${capture ? '<button class="capture-button" data-action="capture" aria-label="Capture text or a link" type="button">＋</button>' : ""}</div>`;
}

function captureRow(item) {
  return `<button type="button" class="capture-row" data-action="open-item" data-id="${escapeHTML(item.id)}">
    <span class="row-icon" aria-hidden="true">${item.kind === "url" ? '<span class="external-arrow"></span>' : "≡"}</span>
    <span class="row-content"><span class="row-title">${escapeHTML(item.summary)}</span>
    <span class="row-caption">${escapeHTML(item.source)} · ${escapeHTML(item.age)}</span></span>${chevron()}</button>`;
}

function capturedContext(item) {
  return {
    title: item.summary.slice(0, 300),
    location: item.place || "",
    groupSize: item.groupSize || "",
    expression: item.when || "",
  };
}

function contextNotes(item) {
  return item.groupSize ? `For ${item.groupSize} people.` : "";
}

function contextFacts(item) {
  return [
    item.place,
    item.groupSize ? `${item.groupSize} people` : "",
    item.when,
  ]
    .filter(Boolean)
    .map(escapeHTML)
    .join(" · ");
}

function applyCaptureReview(item, changes) {
  const previous = capturedContext(item);
  Object.assign(item, changes);
  const current = capturedContext(item);
  if (
    JSON.stringify(previous) === JSON.stringify(current) ||
    item.calendarState !== "proposed"
  )
    return;
  item.revision = (item.revision || 0) + 1;
  item.reviewedRevision = null;
  item.contextChanged = true;
  if (item.draft && previous.expression !== current.expression) {
    item.draft.start = "";
    item.draft.end = "";
  }
}

function spacePlan(item) {
  const status =
    item.calendarState === "completed"
      ? "Calendar action completed · demo"
      : item.draft && item.reviewedRevision === item.revision
        ? "Awaiting your approval"
        : "Review needed";
  const event =
    item.calendarState === "completed" && item.draft
      ? `<div class="event-history"><span class="surface-label">Reviewed event</span>
      <span>${escapeHTML(item.draft.title)}</span><span>${escapeHTML(item.draft.location)}</span>
      <span>${escapeHTML(item.draft.start.replace("T", " · "))} · ${escapeHTML(item.draft.zone)}</span></div>`
      : "";
  return `<button type="button" class="space-plan" data-action="open-item" data-id="${escapeHTML(item.id)}">
    <span class="space-plan-title">${escapeHTML(item.summary)}</span>
    <span class="plan-facts">${contextFacts(item)}</span>
    <span class="source-confirmation">${item.confirmed ? "Intention confirmed by you" : "Inferred intention"}</span>
    <span class="review-state">${status}</span>${event}
    <span class="row-caption">${escapeHTML(item.source)}</span></button>`;
}

function renderToday() {
  const pending = state.items.find((item) => item.calendarState === "proposed");
  let plan;
  if (pending) {
    const description = [
      pending.when,
      pending.groupSize ? `${pending.groupSize} people` : "",
    ]
      .filter(Boolean)
      .join(" · ");
    plan = `<div class="surface"><h2 class="plan-heading">${escapeHTML(pending.summary)}</h2>
      <p class="plan-description">${escapeHTML(description || "A possible next step")}</p>
      <span class="review-state">${pending.when ? "Date needs your review" : "Review needed"}</span>
      <button type="button" class="action-line" data-action="open-item" data-id="${escapeHTML(pending.id)}">
      <span class="glyph calendar-glyph" aria-hidden="true"></span>Review this plan${chevron()}</button></div>`;
  } else {
    plan =
      '<div class="surface"><h2 class="plan-heading">All caught up.</h2><p class="plan-description">Your reviewed captures are ready in Inbox.</p></div>';
  }
  return `${pageHeader("Today")}<p class="screen-subtitle">Your intentions, in view.</p>${plan}
    <h2 class="section-title">Recent captures</h2>${state.items.slice(0, 3).map(captureRow).join("")}
    <p class="screen-footer">Capture something worth coming back to.</p>`;
}

function filteredItems() {
  const query = state.search.toLowerCase();
  return state.items.filter((item) =>
    `${item.original} ${item.summary}`.toLowerCase().includes(query),
  );
}

function renderInbox() {
  return `${pageHeader("Inbox")}<p class="screen-subtitle">A place for your next intention.</p>
    <input id="inbox-search" class="search-input" type="search" value="${escapeHTML(state.search)}" placeholder="Search captures" aria-label="Search captures">
    <div id="inbox-results">${inboxResults()}</div>`;
}

function inboxResults() {
  const items = filteredItems();
  return items.length
    ? items.map(captureRow).join("")
    : '<div class="empty-state"><strong>No matching captures</strong>Try a different search or capture something new.</div>';
}

function renderDetail() {
  const item = itemById();
  if (!item)
    return '<div class="empty-state">This capture is unavailable.</div>';
  const facts = [
    ["Place", item.place],
    ["Group size", item.groupSize ? `${item.groupSize} people` : ""],
    ["When", item.when],
  ]
    .filter(([, value]) => value)
    .map(
      ([label, value]) =>
        `<div class="fact-row"><span class="fact-label">${label}</span><span class="fact-value">${escapeHTML(value)}</span></div>`,
    )
    .join("");
  const calendarAction =
    item.calendarState === "completed"
      ? '<p class="completed-label">✓ Calendar action completed · demo</p>'
      : item.calendarState === "proposed"
        ? `<button type="button" class="action-row" data-action="calendar"><span class="glyph calendar-glyph" aria-hidden="true"></span>Review calendar event${chevron()}</button>`
        : "";
  const backLabel =
    state.returnPage === "space"
      ? state.spaces.find((space) => space.id === state.spaceId)?.name ||
        "Space"
      : { today: "Today", inbox: "Inbox", spaces: "Spaces" }[
          state.returnPage
        ] || "Inbox";
  const spaces = state.spaces.filter((space) =>
    item.spaceIds?.includes(space.id),
  );
  const membership = spaces.length
    ? `<h2 class="section-title">Spaces</h2><div class="surface action-group">${spaces
        .map(
          (space) =>
            `<button class="action-row" data-action="open-space" data-id="${escapeHTML(space.id)}" type="button">${escapeHTML(space.name)}${chevron()}</button>`,
        )
        .join("")}</div>`
    : "";
  const mealActions =
    item.intention === "Plan a dinner" && item.place
      ? `<button class="action-row" type="button" data-action="restaurants"><span class="glyph pin-glyph" aria-hidden="true"></span>Find restaurants${chevron()}</button>
      <button class="action-row" type="button" data-action="reply"><span class="glyph" aria-hidden="true">≋</span>Draft a reply${chevron()}</button>`
      : "";
  return `<button type="button" class="back-button" data-action="back" data-page="${escapeHTML(state.returnPage)}">${escapeHTML(backLabel)}</button>
    <h1 class="detail-title" tabindex="-1">Capture</h1><p class="source-line">${escapeHTML(item.source)} · Source app unknown</p>
    <div class="surface detail-surface"><p class="surface-label">Original</p><p class="original-content">${escapeHTML(item.original)}</p></div>
    <div class="surface detail-surface"><p class="surface-label">Understanding</p>${facts || '<p class="original-content">Your saved information is ready for review.</p>'}
    ${item.calendarState === "proposed" ? '<p class="clarification">Choose an exact date and time before creating an event.</p>' : ""}
    <p class="intent-line">${escapeHTML(item.intention)} · ${item.confirmed ? "Confirmed by you" : "Inferred"}</p>
    <button class="edit-button" type="button" data-action="edit">Edit interpretation</button></div>
    <h2 class="section-title">Suggested actions</h2><div class="surface action-group">${calendarAction}
    ${mealActions}
    ${item.kind === "url" ? `<button class="action-row" type="button" data-action="original-link"><span class="glyph" aria-hidden="true"><span class="external-arrow"></span></span>Open original link${chevron()}</button>` : ""}
    <button class="action-row" type="button" data-action="assign"><span class="glyph" aria-hidden="true">▦</span>Save to a space${chevron()}</button></div>
    ${membership}
    <p class="screen-footer">Original content stays intact when you edit the interpretation.</p>`;
}

function renderSpaces() {
  return `${pageHeader("Spaces", false)}<p class="screen-subtitle">Make room for a plan.</p>${state.spaces
    .map((space) => {
      const count = state.items.filter((item) =>
        item.spaceIds?.includes(space.id),
      ).length;
      const pending = state.items.filter(
        (item) =>
          item.spaceIds?.includes(space.id) &&
          item.calendarState === "proposed",
      ).length;
      return `<button type="button" class="space-card" data-action="open-space" data-id="${escapeHTML(space.id)}"><span class="space-symbol" aria-hidden="true">▦</span>
      <h2>${escapeHTML(space.name)}</h2><p>${escapeHTML(space.description)}</p><span class="row-caption">${count} ${count === 1 ? "capture" : "captures"}</span>
      ${pending ? `<span class="space-pending">${pending} ${pending === 1 ? "plan" : "plans"} to review</span>` : ""}</button>`;
    })
    .join(
      "",
    )}<button class="text-button" data-action="new-space" type="button">＋ Create a space</button>`;
}

function renderSpaceDetail() {
  const space = state.spaces.find((value) => value.id === state.spaceId);
  const items = state.items.filter((item) =>
    item.spaceIds?.includes(state.spaceId),
  );
  const plans = items.filter((item) => item.calendarState);
  const material = items.filter((item) => !item.calendarState);
  return `<button class="back-button" data-action="back" data-page="spaces" type="button">Spaces</button>${pageHeader(space?.name || "Space", false)}
    <p class="screen-subtitle">Related captures and intentions.</p>
    ${plans.length ? `<h2 class="section-title">Plans</h2>${plans.map(spacePlan).join("")}` : ""}
    ${material.length ? `<h2 class="section-title">${plans.length ? "Other source material" : "Captures"}</h2>${material.map(captureRow).join("")}` : ""}
    ${!items.length ? '<div class="empty-state"><strong>No captures here yet</strong>Open a capture and choose Save to a space.</div>' : ""}`;
}

function renderConnect() {
  const permission = {
    ask: "Not requested",
    granted: "Granted",
    denied: "Denied",
  }[state.permission];
  return `${pageHeader("Connect", false)}<p class="screen-subtitle">Your connections. Your control.</p>
    <div class="surface detail-surface"><div class="integration-header"><span class="glyph calendar-glyph" aria-hidden="true"></span><h2>Calendar</h2></div>
    <p class="integration-state">Demo permission · ${permission}</p><p class="integration-description">On iPhone, LAYER asks for write-only access when you approve an event. Review each event before it is added.</p>
    <button class="edit-button" data-action="reset-permission" type="button">Reset demo permission</button></div>
    <div class="surface detail-surface"><div class="integration-header"><span class="glyph" aria-hidden="true">↑</span><h2>Share to LAYER</h2></div>
    <p class="integration-description">Select text or a web link in an iPhone app, open its Share Sheet and choose LAYER.</p></div>
    <h2 class="section-title">Privacy</h2><div class="surface"><p class="surface-label">Local by design</p>
    <p class="integration-description">The native app keeps your captures on your device. This preview keeps anything you type in memory within this browser tab.</p>
    <button class="edit-button" data-action="reset-preview" type="button">Reset sample data</button></div>
    <p class="screen-footer">Calendar actions and permissions are simulated for this design preview.</p>`;
}

function render(focus = false) {
  const views = {
    today: renderToday,
    inbox: renderInbox,
    spaces: renderSpaces,
    connect: renderConnect,
    detail: renderDetail,
    space: renderSpaceDetail,
  };
  screen.innerHTML = views[state.page]();
  screen.scrollTop = 0;
  document.querySelectorAll("[data-tab]").forEach((button) => {
    if (button.dataset.tab === state.tab)
      button.setAttribute("aria-current", "page");
    else button.removeAttribute("aria-current");
  });
  if (focus) screen.querySelector("h1")?.focus({ preventScroll: true });
}

function openItem(id) {
  state.returnPage = state.page === "space" ? "space" : state.tab;
  state.itemId = id;
  state.page = "detail";
  render(true);
}

function showModal(title, body) {
  document.querySelector("#modal-content").innerHTML =
    `<div class="modal-header"><h2 id="modal-title">${escapeHTML(title)}</h2><button class="close-button" data-action="close-modal" type="button">Close</button></div><div class="modal-body">${body}</div>`;
  if (!modal.open) modal.showModal();
  modal.scrollTop = 0;
}

function closeModal() {
  modal.close();
}

function toast(message) {
  clearTimeout(toastTimer);
  const element = document.querySelector("#toast");
  element.textContent = message;
  element.classList.add("visible");
  toastTimer = setTimeout(() => element.classList.remove("visible"), 3500);
}

function openCapture() {
  showModal(
    "New capture",
    `<form id="capture-form"><label class="field">Content type<select name="kind"><option value="text">Text</option><option value="url">Web link</option></select></label>
    <label class="field">Your content<textarea name="content" maxlength="65536" required placeholder="Paste a message or add something you want to remember."></textarea></label>
    <p class="privacy-note">Anything you type stays in this browser tab. Reloading restores the sample data.</p><p class="form-error" role="alert"></p>
    <button type="submit" class="primary-button">Save to Inbox</button></form>`,
  );
}

function interpretPreview(text, kind) {
  if (kind === "url")
    return {
      summary: `Saved link · ${new URL(text.trim()).hostname}`,
      place: "",
      groupSize: "",
      when: "",
      intention: "Review saved content",
    };
  const place =
    text.match(
      /\b(Milan|Milano|Rome|Roma|Bologna|Paris|London|Florence|Firenze)\b/i,
    )?.[0] || "";
  const when =
    text.match(
      /\b(?:Saturday|Sunday|Friday|tomorrow|sabato|domenica|domani)(?:\s+(?:evening|morning|sera|mattina))?\b/i,
    )?.[0] || "";
  const sizeMatch = text
    .match(
      /\b(?:for|per)\s+(\d{1,2}|four|quattro|two|due|three|tre)\s+(?:people|persone)\b/i,
    )?.[1]
    ?.toLowerCase();
  const numbers = {
    four: "4",
    quattro: "4",
    two: "2",
    due: "2",
    three: "3",
    tre: "3",
  };
  const groupSize = numbers[sizeMatch] || sizeMatch || "";
  const meal = /\b(restaurant|ristorante|dinner|cena|meal)\b/i.test(text);
  return {
    summary: meal
      ? `Dinner${place ? ` in ${place}` : " plan"}`
      : text.trim().split("\n")[0].slice(0, 65),
    place,
    groupSize,
    when,
    intention: meal ? "Plan a dinner" : "Review saved information",
    calendarState: meal || place ? "proposed" : undefined,
  };
}

function openEdit() {
  const item = itemById();
  showModal(
    "Review information",
    `<form id="edit-form">
    <label class="field">Summary<input name="summary" value="${escapeHTML(item.summary)}" maxlength="150" required></label>
    <label class="field">Place<input name="place" value="${escapeHTML(item.place)}" maxlength="100"></label>
    <label class="field">Group size<input name="groupSize" type="number" min="1" max="99" value="${escapeHTML(item.groupSize)}"></label>
    <label class="field">Date expression<input name="when" value="${escapeHTML(item.when)}" maxlength="100"></label>
    <label class="checkbox-field"><input name="confirmed" type="checkbox" ${item.confirmed ? "checked" : ""}><span>Confirm this intention</span></label>
    <p class="privacy-note">Your original message is preserved. Event dates are reviewed separately.</p><button class="primary-button" type="submit">Save review</button></form>`,
  );
}

function openCalendar() {
  const item = itemById();
  if (item.calendarState !== "proposed") return;
  const draft = item.draft || {
    title: item.summary,
    location: item.place,
    notes: contextNotes(item),
    start: "",
    end: "",
    zone: "Europe/Rome",
  };
  const reviewed = item.draft && item.reviewedRevision === item.revision;
  showModal(
    "Review calendar event",
    `<form id="calendar-form" data-revision="${item.revision || 0}" data-approved-revision="${reviewed ? item.revision : ""}">
    <div class="source-context"><p class="surface-label">Captured context</p><p class="context-title">${escapeHTML(item.summary)}</p>
    <p class="plan-facts">${contextFacts(item)}</p>
    <button type="button" class="edit-button" data-action="use-context">Use captured details</button>
    <p class="privacy-note">Your edited event fields are kept until you choose to replace them.</p></div>
    ${item.contextChanged ? '<p class="clarification">The captured context changed. Review the event details again.</p>' : ""}
    <label class="field">Title<input name="title" value="${escapeHTML(draft.title)}" maxlength="300" required></label>
    <label class="field">Location<input name="location" value="${escapeHTML(draft.location)}" maxlength="500"></label>
    <label class="field">Notes to include in Calendar<textarea class="short" name="notes" maxlength="8192">${escapeHTML(draft.notes || "")}</textarea></label>
    <h3 class="modal-section-title">Date and time</h3>
    <label class="field">Starts<input name="start" type="datetime-local" value="${escapeHTML(draft.start)}" required></label>
    <label class="field">Ends<input name="end" type="datetime-local" value="${escapeHTML(draft.end)}" required></label>
    <label class="field">Time zone<select name="zone">${["Europe/Rome", "Europe/London", "America/New_York", "UTC"].map((zone) => `<option ${draft.zone === zone ? "selected" : ""}>${zone}</option>`).join("")}</select></label>
    <button type="button" class="edit-button" data-action="example-dates">Use example dates · 5 December 2026</button>
    <p class="privacy-note">Choose the exact date, time and time zone. Relative expressions stay unresolved until you choose dates.</p>
    <label class="checkbox-field"><input name="reviewed" type="checkbox" required ${reviewed ? "checked" : ""}><span>I confirm the date, time and time zone.</span></label>
    <p class="form-error" role="alert"></p><p id="review-status" class="form-status" role="status"></p>
    <button type="button" class="secondary-button" data-action="save-calendar">Save reviewed details</button>
    <button type="button" id="approve-calendar" class="primary-button" data-action="approve-calendar" ${reviewed ? "" : "disabled"}>Approve &amp; add to Calendar</button>
    <p class="privacy-note">Calendar actions are simulated in this preview. On iPhone, only reviewed event details are sent after approval.</p></form>`,
  );
}

function calendarData() {
  const form = document.querySelector("#calendar-form");
  if (Number(form.dataset.revision) !== (itemById().revision || 0)) {
    form.querySelector(".form-error").textContent =
      "The capture changed. Close and reopen the event to review its current context.";
    return null;
  }
  if (!form.reportValidity()) return null;
  const data = Object.fromEntries(new FormData(form));
  const start = Date.parse(`${data.start}Z`);
  const end = Date.parse(`${data.end}Z`);
  if (
    !data.title.trim() ||
    !Number.isFinite(start) ||
    !Number.isFinite(end) ||
    end <= start ||
    end - start > 7 * 86400000
  ) {
    form.querySelector(".form-error").textContent =
      "Review the title and dates. The end must follow the start, within seven days.";
    return null;
  }
  form.querySelector(".form-error").textContent = "";
  return {
    title: data.title,
    location: data.location,
    notes: data.notes,
    start: data.start,
    end: data.end,
    zone: data.zone,
  };
}

function completeCalendarPreview(itemId, revision) {
  const item = itemById(itemId);
  if (
    !item ||
    item.calendarState !== "proposed" ||
    (item.revision || 0) !== revision
  ) {
    closeModal();
    toast("The event changed. Review it again before approving.");
    return;
  }
  item.calendarState = "completed";
  item.contextChanged = false;
  render();
  showModal(
    "Event preview complete",
    `<span class="success-symbol" aria-hidden="true">✓</span>
    <h3 class="receipt-title">${escapeHTML(item.draft.title)}</h3>
    <div class="fact-row"><span class="fact-label">Starts</span><span class="fact-value">${escapeHTML(item.draft.start.replace("T", " · "))}</span></div>
    <div class="fact-row"><span class="fact-label">Time zone</span><span class="fact-value">${escapeHTML(item.draft.zone)}</span></div>
    ${item.draft.notes ? `<p class="privacy-note">${escapeHTML(item.draft.notes)}</p>` : ""}
    <p class="privacy-note">This event is marked complete in the demo. Calendar permission and execution are simulated here.</p>
    <button class="primary-button" data-action="close-modal" type="button">Done</button>`,
  );
}

function approveCalendarPreview() {
  const data = calendarData();
  const item = itemById();
  const form = document.querySelector("#calendar-form");
  if (
    !data ||
    JSON.stringify(data) !== JSON.stringify(item.draft) ||
    Number(form.dataset.approvedRevision) !== (item.revision || 0) ||
    item.calendarState !== "proposed"
  )
    return;
  if (state.permission === "granted") {
    completeCalendarPreview(item.id, item.revision || 0);
    return;
  }
  showModal(
    "Preview Calendar permission",
    `<p>On iPhone, LAYER asks permission to add events you explicitly approve. Try the permission flow here.</p>
    <p class="privacy-note">This is a simulated permission dialog for the interface preview.</p>
    <button class="primary-button" data-action="grant-calendar" data-id="${escapeHTML(item.id)}" data-revision="${item.revision || 0}" type="button">Allow in preview</button>
    <button class="secondary-button" data-action="deny-calendar" type="button">Deny in preview</button>`,
  );
}

function openAssign() {
  showModal(
    "Save to a space",
    state.spaces
      .map(
        (space) =>
          `<button class="secondary-button" data-action="assign-space" data-id="${escapeHTML(space.id)}" type="button">${escapeHTML(space.name)}</button>`,
      )
      .join(""),
  );
}

function openReply() {
  const item = itemById();
  const text = `Shall we confirm the date and time${item.place ? `, then choose a restaurant in ${item.place}` : ""}?`;
  showModal(
    "Draft a reply",
    `<form id="reply-form"><label class="field">Edit your reply<textarea name="reply" maxlength="8192" required>${escapeHTML(text)}</textarea></label>
    <button class="primary-button" type="submit">Copy draft</button><p class="privacy-note">Choose where to send the draft after copying it.</p><p class="form-error" role="alert"></p></form>`,
  );
}

document.addEventListener("click", async (event) => {
  const tab = event.target.closest("[data-tab]");
  if (tab) {
    state.tab = tab.dataset.tab;
    state.page = state.tab;
    render(true);
    return;
  }
  const button = event.target.closest("[data-action]");
  if (!button || button.disabled) return;
  switch (button.dataset.action) {
    case "example":
      state.tab = "today";
      state.page = "today";
      openItem("milan");
      break;
    case "capture":
      openCapture();
      break;
    case "open-item":
      openItem(button.dataset.id);
      break;
    case "back":
      state.page = button.dataset.page || state.tab;
      render(true);
      break;
    case "edit":
      openEdit();
      break;
    case "calendar":
      openCalendar();
      break;
    case "close-modal":
      closeModal();
      break;
    case "save-calendar": {
      const data = calendarData();
      if (!data) break;
      const item = itemById();
      item.draft = data;
      item.revision = (item.revision || 0) + 1;
      item.reviewedRevision = item.revision;
      const form = document.querySelector("#calendar-form");
      form.dataset.revision = String(item.revision);
      form.dataset.approvedRevision = String(item.revision);
      document.querySelector("#approve-calendar").disabled = false;
      document.querySelector("#review-status").textContent =
        "Details saved. Ready for your approval.";
      break;
    }
    case "approve-calendar":
      approveCalendarPreview();
      break;
    case "grant-calendar":
      state.permission = "granted";
      completeCalendarPreview(
        button.dataset.id,
        Number(button.dataset.revision),
      );
      break;
    case "deny-calendar":
      state.permission = "denied";
      closeModal();
      toast("Demo permission denied. Your capture stays in Inbox.");
      break;
    case "restaurants":
      toast(
        `On iPhone, this opens a restaurant search in ${itemById().place}.`,
      );
      break;
    case "original-link":
      toast("On iPhone, this opens the web link you reviewed.");
      break;
    case "reply":
      openReply();
      break;
    case "assign":
      openAssign();
      break;
    case "assign-space": {
      itemById().spaceIds = [
        ...new Set([...(itemById().spaceIds || []), button.dataset.id]),
      ];
      const space = state.spaces.find(
        (value) => value.id === button.dataset.id,
      );
      closeModal();
      toast(`Saved to ${space.name}.`);
      break;
    }
    case "open-space":
      state.tab = "spaces";
      state.spaceId = button.dataset.id;
      state.page = "space";
      render(true);
      break;
    case "use-context": {
      const form = document.querySelector("#calendar-form");
      const item = itemById();
      form.elements.title.value = item.summary.slice(0, 300);
      form.elements.location.value = item.place || "";
      form.elements.notes.value = contextNotes(item);
      form.elements.reviewed.checked = false;
      document.querySelector("#approve-calendar").disabled = true;
      document.querySelector("#review-status").textContent =
        "Captured details copied. Review and save the event again.";
      break;
    }
    case "example-dates": {
      const form = document.querySelector("#calendar-form");
      form.elements.start.value = "2026-12-05T19:30";
      form.elements.end.value = "2026-12-05T21:30";
      form.elements.reviewed.checked = false;
      document.querySelector("#approve-calendar").disabled = true;
      document.querySelector("#review-status").textContent =
        "Example dates selected. Confirm the date, time and time zone.";
      break;
    }
    case "new-space":
      showModal(
        "New space",
        '<form id="space-form"><label class="field">Name<input name="name" maxlength="100" required placeholder="A trip, project or plan"></label><button class="primary-button" type="submit">Create space</button></form>',
      );
      break;
    case "reset-permission":
      state.permission = "ask";
      render();
      toast("Demo Calendar permission reset.");
      break;
    case "reset-preview":
      state.items = structuredClone(initialItems);
      state.spaces = structuredClone(initialSpaces);
      state.permission = "ask";
      state.search = "";
      render();
      toast("Sample data restored.");
      break;
  }
});

document.addEventListener("input", (event) => {
  if (event.target.id === "inbox-search") {
    state.search = event.target.value;
    document.querySelector("#inbox-results").innerHTML = inboxResults();
  }
  if (event.target.closest("#calendar-form")) {
    document.querySelector("#approve-calendar").disabled = true;
    document.querySelector("#review-status").textContent = "";
  }
});

document.addEventListener("submit", async (event) => {
  event.preventDefault();
  const form = event.target;
  const data = Object.fromEntries(new FormData(form));
  if (form.id === "capture-form") {
    if (!data.content.trim()) return;
    if (new TextEncoder().encode(data.content).length > 65536) {
      form.querySelector(".form-error").textContent =
        "Use a text selection under 64 KB.";
      return;
    }
    if (data.kind === "url") {
      try {
        const url = new URL(data.content.trim());
        if (
          !["https:", "http:"].includes(url.protocol) ||
          url.username ||
          url.password ||
          !url.hostname.includes(".")
        )
          throw new Error("Invalid web link");
      } catch {
        form.querySelector(".form-error").textContent =
          "Enter a complete HTTP or HTTPS web link without embedded credentials.";
        return;
      }
    }
    const item = {
      id: crypto.randomUUID(),
      kind: data.kind,
      original: data.content,
      source: "Preview capture",
      age: "Just now",
      confirmed: false,
      ...interpretPreview(data.content, data.kind),
    };
    state.items.unshift(item);
    state.tab = "inbox";
    state.page = "inbox";
    closeModal();
    openItem(item.id);
    toast("Capture saved in this preview.");
  } else if (form.id === "edit-form") {
    if (!data.summary.trim()) return;
    applyCaptureReview(itemById(), {
      summary: data.summary.trim(),
      place: data.place,
      groupSize: data.groupSize,
      when: data.when,
      confirmed: data.confirmed === "on",
    });
    closeModal();
    render();
    toast("Interpretation updated. Original preserved.");
  } else if (form.id === "space-form") {
    if (!data.name.trim()) return;
    state.spaces.push({
      id: crypto.randomUUID(),
      name: data.name.trim(),
      description: "A space for related captures and intentions.",
    });
    closeModal();
    render();
    toast("Space created.");
  } else if (form.id === "reply-form") {
    try {
      await navigator.clipboard.writeText(data.reply);
      toast("Draft copied.");
    } catch {
      form.querySelector(".form-error").textContent =
        "Select and copy the draft text using your browser.";
    }
  }
});

document.querySelector("#theme-toggle").addEventListener("click", () => {
  const light = document.documentElement.dataset.theme !== "light";
  document.documentElement.dataset.theme = light ? "light" : "dark";
  document.querySelector("#theme-toggle").textContent = light
    ? "Dark appearance"
    : "Light appearance";
});

render();
