const fl = window.FL || { wa: "919214063177", tel: "+919214063177" };

function waHref(text) {
  return `https://wa.me/${fl.wa}?text=${encodeURIComponent(text || "नमस्ते Fairyland!")}`;
}

document.querySelectorAll("[data-wa]").forEach((el) => {
  el.href = waHref(el.getAttribute("data-wa"));
  if (el.getAttribute("target") == null) el.target = "_blank";
  el.rel = "noopener";
});

const menuButton = document.querySelector(".menu-btn");
const links = document.querySelector(".links");
if (menuButton && links) {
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
}

const sectionLinks = [...document.querySelectorAll(".links a[href^='#']:not(.btn)")];
if (sectionLinks.length) {
  const byId = new Map(sectionLinks.map((link) => [link.getAttribute("href").slice(1), link]));
  const sections = [...byId.keys()].map((id) => document.getElementById(id)).filter(Boolean);
  const mark = (id) => {
    sectionLinks.forEach((link) => link.classList.toggle("on", link.getAttribute("href") === `#${id}`));
  };
  if ("IntersectionObserver" in window && sections.length) {
    const spy = new IntersectionObserver((entries) => {
      const visible = entries.filter((entry) => entry.isIntersecting).sort((a, b) => b.intersectionRatio - a.intersectionRatio)[0];
      if (visible) mark(visible.target.id);
    }, { rootMargin: "-30% 0px -55% 0px", threshold: [0.15, 0.4] });
    sections.forEach((section) => spy.observe(section));
  }
}

const storageKey = "fairyland_group_enquiries";

function readEnquiries() {
  try {
    const parsed = JSON.parse(localStorage.getItem(storageKey) || "[]");
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function escapeHtml(value) {
  return String(value ?? "")
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function renderEnquiries() {
  const savedList = document.querySelector("#saved-list");
  if (!savedList) return;
  const items = readEnquiries();
  if (!items.length) {
    savedList.innerHTML = "<article>अभी कोई enquiry सेव नहीं है। फ़ॉर्म भेजने के बाद वह यहाँ दिखेगी।</article>";
    return;
  }
  savedList.innerHTML = items
    .map((item) => {
      return `<article><strong>${escapeHtml(item.name)}</strong> · ${escapeHtml(item.role)}<br>${escapeHtml(item.interest)}<br>${escapeHtml(item.message)}<br><span>${escapeHtml(item.phone)}${item.email ? " · " + escapeHtml(item.email) : ""} · ${escapeHtml(item.when)}</span></article>`;
    })
    .join("");
}

function enquiryText(entry) {
  if (document.documentElement.lang === "en") {
    return [
      "Hello Fairyland!",
      `Brand: ${entry.inst || entry.interest || ""}`,
      `Name: ${entry.name}`,
      `I am: ${entry.role}`,
      `WhatsApp: ${entry.phone}`,
      entry.email ? `Email: ${entry.email}` : "",
      `Interest: ${entry.interest}`,
      entry.message ? `Details: ${entry.message}` : ""
    ].filter(Boolean).join("\n");
  }
  return [
    `नमस्ते Fairyland!`,
    `संस्थान: ${entry.inst || ""}`,
    `नाम: ${entry.name}`,
    `मैं हूँ: ${entry.role}`,
    `मोबाइल: ${entry.phone}`,
    entry.email ? `ईमेल: ${entry.email}` : "",
    `चाहिए: ${entry.interest}`,
    entry.message ? `विवरण: ${entry.message}` : ""
  ].filter(Boolean).join("\n");
}

document.querySelectorAll(".enquiry-form").forEach((form) => {
  const box = form.closest(".form-box") || document;
  const error = box.querySelector(".form-error");
  const receipt = box.querySelector(".receipt");
  const receiptBody = box.querySelector(".receipt-body");
  const receiptWa = box.querySelector(".receipt-wa");

  form.addEventListener("submit", (event) => {
    event.preventDefault();
    const data = Object.fromEntries(new FormData(form).entries());
    const phoneDigits = (data.phone || "").replace(/\D/g, "");
    const email = (data.email || "").trim();
    const emailOk = !email || /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);
    if (!data.name || !data.role || !data.interest || phoneDigits.length < 10 || !emailOk) {
      error.textContent = document.documentElement.lang === "hi"
        ? "नाम, भूमिका, 10 अंकों का मोबाइल और विषय चुनें। ईमेल भरा हो तो वह सही प्रारूप में हो।"
        : "Add your name, who you are, a 10-digit WhatsApp number, and a brand.";
      return;
    }
    error.textContent = "";
    const entry = { ...data, phone: phoneDigits, email, when: new Date().toLocaleString() };
    const next = [entry, ...readEnquiries()].slice(0, 8);
    localStorage.setItem(storageKey, JSON.stringify(next));
    const text = enquiryText(entry);
    receipt.classList.remove("hidden");
    receiptBody.textContent = document.documentElement.lang === "en"
      ? `${entry.name} (${entry.role}) — ${entry.interest}. ${entry.message || ""} Reply on ${entry.phone}.`
      : `${entry.name} (${entry.role}) — ${entry.interest}. ${entry.message || ""} जवाब ${entry.phone} पर।`;
    receiptWa.href = waHref(text);
    form.reset();
    renderEnquiries();
    receipt.focus();
  });
});

renderEnquiries();

const reveal = document.querySelectorAll(".rv");
if ("IntersectionObserver" in window) {
  const io = new IntersectionObserver((entries) => {
    entries.forEach((entry) => {
      if (entry.isIntersecting) {
        entry.target.classList.add("in");
        io.unobserve(entry.target);
      }
    });
  }, { threshold: 0.12 });
  reveal.forEach((el) => io.observe(el));
} else {
  reveal.forEach((el) => el.classList.add("in"));
}

const dock = document.createElement("div");
dock.className = "dock";
dock.innerHTML = `
  <button class="dock-bot" type="button" aria-expanded="false" aria-controls="fairy-assistant">🤖</button>
  <a class="dock-wa" href="${waHref("नमस्ते Fairyland! मुझे जानकारी चाहिए।")}" target="_blank" rel="noopener" aria-label="WhatsApp">🟢</a>
  <a class="dock-call" href="tel:${fl.tel}" aria-label="Call ${fl.display || fl.tel}">📞</a>
`;
document.body.appendChild(dock);

const english = document.documentElement.lang === "en";
const assistant = document.createElement("section");
assistant.className = "assistant hidden";
assistant.id = "fairy-assistant";
assistant.innerHTML = english
  ? `<header><b>Fairy Assistant</b><button type="button" aria-label="Close">✕</button></header>
  <div class="log"></div>
  <form>
    <input name="q" autocomplete="off" placeholder="Admission, fees, class…">
    <button class="btn btn-green" type="submit">Send</button>
  </form>`
  : `<header><b>Fairy Assistant</b><button type="button" aria-label="बंद करें">✕</button></header>
  <div class="log"></div>
  <form>
    <input name="q" autocomplete="off" placeholder="एडमिशन, फ़ीस, क्लास…">
    <button class="btn btn-green" type="submit">भेजें</button>
  </form>`;
document.body.appendChild(assistant);

const botButton = dock.querySelector(".dock-bot");
const log = assistant.querySelector(".log");
const botForm = assistant.querySelector("form");

function addBubble(text, who) {
  const p = document.createElement("p");
  p.className = `bubble ${who}`;
  p.textContent = text;
  log.appendChild(p);
  log.scrollTop = log.scrollHeight;
}

function pageFaqs() {
  return [...document.querySelectorAll("#faq details")].map((d) => ({
    q: d.querySelector("summary")?.textContent || "",
    a: d.querySelector("p")?.textContent || ""
  }));
}

function answer(question) {
  const q = question.toLowerCase();
  const faqs = pageFaqs();
  const scored = faqs
    .map((item) => {
      const hay = `${item.q} ${item.a}`.toLowerCase();
      const words = q.split(/\s+/).filter((w) => w.length > 2);
      const score = words.reduce((n, w) => n + (hay.includes(w) ? 1 : 0), 0);
      return { item, score };
    })
    .sort((a, b) => b.score - a.score);
  if (scored[0] && scored[0].score > 0) return scored[0].item.a;
  if (/फीस|फ़ीस|fee|razorpay/.test(q)) {
    return english
      ? "Course fees are paid in rupees through Razorpay. The student is enrolled after the payment is confirmed."
      : "फ़ीस रुपये में Razorpay से जमा होती है। पेमेंट पक्का होते ही enrolment खुलता है।";
  }
  if (/रिकॉर्ड|recording|download|डाउनलोड/.test(q)) {
    return english
      ? "A recording downloaded during the course dates stays on the device and can play offline."
      : "कोर्स अवधि में डाउनलोड की गई रिकॉर्डिंग डिवाइस पर रहती है और बिना नेटवर्क भी चलती है।";
  }
  if (/स्कूल|school|attendance|admission|उपस्थिति|एडमिशन/.test(q)) {
    return english
      ? "The school desk covers admission, attendance, fees, classes, exams, and notices. This website is for enquiries. Office work opens in the app."
      : "स्कूल डेस्क में एडमिशन, उपस्थिति, फ़ीस, कक्षा-सेक्शन, परीक्षा और नोटिस हैं। यह वेबसाइट enquiry के लिए है; दफ़्तर का काम ऐप में खुलता है।";
  }
  if (/career|consult|करियर|consultancy|काउंसल/.test(q)) {
    return english
      ? "Fairyland Consulting helps families choose a stream, a course, or the next admission step. Send the form or use WhatsApp."
      : "Fairyland Education Consultancy कक्षा, कोर्स और करियर चुनने में मदद करती है। फ़ॉर्म भरें या WhatsApp करें।";
  }
  if (/whatsapp|call|phone|व्हाट्स|नंबर|कॉल|फोन|फ़ोन/.test(q)) {
    return english
      ? "Call or WhatsApp: 92140 63177."
      : "कॉल या WhatsApp: 92140 63177। नीचे दिए बटन से सीधा संदेश भी खुलता है।";
  }
  return "";
}

addBubble(
  english
    ? "Hello. Ask about admission, fees, classes, or careers. If I cannot answer, I will open WhatsApp."
    : "नमस्ते। एडमिशन, फ़ीस, क्लास या करियर पूछें। जवाब न बने तो WhatsApp खोल दूँगा।",
  "bot"
);

botButton.addEventListener("click", () => {
  const open = assistant.classList.toggle("hidden") === false;
  botButton.setAttribute("aria-expanded", open ? "true" : "false");
  if (open) botForm.q.focus();
});
assistant.querySelector("header button").addEventListener("click", () => {
  assistant.classList.add("hidden");
  botButton.setAttribute("aria-expanded", "false");
});
botForm.addEventListener("submit", (event) => {
  event.preventDefault();
  const q = botForm.q.value.trim();
  if (!q) return;
  addBubble(q, "me");
  botForm.reset();
  const found = answer(q);
  if (found) {
    addBubble(found, "bot");
    return;
  }
  const wrap = document.createElement("p");
  wrap.className = "bubble bot";
  wrap.textContent = english
    ? "I do not have that answer. Ask the team on WhatsApp: "
    : "इसका जवाब मेरे पास नहीं है। WhatsApp पर टीम से पूछें: ";
  const a = document.createElement("a");
  a.href = waHref(english ? `Hello Fairyland! ${q}` : `नमस्ते Fairyland! ${q}`);
  a.target = "_blank";
  a.rel = "noopener";
  a.textContent = english ? "Send a message" : "संदेश भेजें";
  wrap.appendChild(a);
  log.appendChild(wrap);
  log.scrollTop = log.scrollHeight;
});
