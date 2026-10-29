const menuButton = document.querySelector(".menu-btn");
const links = document.querySelector(".links");

menuButton.addEventListener("click", () => {
  const open = links.classList.toggle("open");
  menuButton.setAttribute("aria-expanded", open ? "true" : "false");
});

links.addEventListener("click", (event) => {
  if (event.target.closest("a")) {
    links.classList.remove("open");
    menuButton.setAttribute("aria-expanded", "false");
  }
});

const storageKey = "fairyland_webportal_enquiries";
const form = document.querySelector("#enquiry-form");
const error = document.querySelector("#form-error");
const receipt = document.querySelector("#receipt");
const receiptBody = document.querySelector("#receipt-body");
const savedList = document.querySelector("#saved-list");

function readEnquiries() {
  try {
    const parsed = JSON.parse(localStorage.getItem(storageKey) || "[]");
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function renderEnquiries() {
  const items = readEnquiries();
  if (!items.length) {
    savedList.innerHTML = "<article>No enquiry yet. Submit the form, then read it here.</article>";
    return;
  }
  savedList.innerHTML = items
    .map((item) => {
      return `<article><strong>${escapeHtml(item.name)}</strong> · ${escapeHtml(item.role)}<br>${escapeHtml(item.interest)}<br>${escapeHtml(item.message)}<br><span>${escapeHtml(item.phone)} · ${escapeHtml(item.email)} · ${escapeHtml(item.when)}</span></article>`;
    })
    .join("");
}

function escapeHtml(value) {
  return String(value)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

form.addEventListener("submit", (event) => {
  event.preventDefault();
  const data = Object.fromEntries(new FormData(form).entries());
  const missing = !data.name || !data.role || !data.phone || !data.email || !data.interest || !data.message;
  const emailOk = /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(data.email || "");
  const phoneOk = (data.phone || "").replace(/\D/g, "").length >= 10;
  if (missing || !emailOk || !phoneOk) {
    error.textContent = "Add a name, role, 10-digit mobile, email, need, and a short note about the class or course.";
    return;
  }
  error.textContent = "";
  const entry = {
    ...data,
    when: new Date().toLocaleString(),
  };
  const next = [entry, ...readEnquiries()].slice(0, 8);
  localStorage.setItem(storageKey, JSON.stringify(next));
  receipt.classList.remove("hidden");
  receiptBody.textContent = `${entry.name} (${entry.role}) asked about ${entry.interest}. ${entry.message} Reply on ${entry.phone} or ${entry.email}. Saved ${entry.when}.`;
  form.reset();
  renderEnquiries();
  receipt.focus();
});

renderEnquiries();
