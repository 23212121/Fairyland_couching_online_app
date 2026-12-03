(function () {
  var menuBtn = document.querySelector(".menu-btn");
  var nav = document.getElementById("nav");
  var topBtn = document.querySelector(".to-top");

  menuBtn.addEventListener("click", function () {
    var open = nav.classList.toggle("open");
    menuBtn.setAttribute("aria-expanded", open ? "true" : "false");
  });

  nav.addEventListener("click", function (event) {
    if (event.target.closest("a")) {
      nav.classList.remove("open");
      menuBtn.setAttribute("aria-expanded", "false");
    }
  });

  document.querySelectorAll(".tile .more").forEach(function (button) {
    button.addEventListener("click", function () {
      var tile = button.closest(".tile");
      var open = tile.classList.toggle("open");
      button.setAttribute("aria-expanded", open ? "true" : "false");
      button.textContent = open ? "Hide information" : "More information";
    });
  });

  function markNav() {
    var links = nav.querySelectorAll('a[href^="#"]');
    var current = links[0];
    links.forEach(function (link) {
      var id = link.getAttribute("href").slice(1);
      var section = document.getElementById(id);
      if (!section) return;
      if (section.getBoundingClientRect().top <= 120) current = link;
    });
    links.forEach(function (link) { link.classList.toggle("on", link === current); });
    topBtn.hidden = window.scrollY < 400;
  }

  var slider = document.querySelector(".slider");
  var track = slider.querySelector(".track");
  var dots = slider.querySelectorAll(".dot");
  var index = 0;
  var timer = 0;
  function showSlide(next) {
    index = (next + dots.length) % dots.length;
    track.style.transform = "translateX(" + (-index * 100) + "%)";
    dots.forEach(function (dot, i) {
      var on = i === index;
      dot.classList.toggle("on", on);
      if (on) dot.setAttribute("aria-current", "true");
      else dot.removeAttribute("aria-current");
    });
  }
  function startSlides() {
    clearInterval(timer);
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    timer = setInterval(function () { showSlide(index + 1); }, 4000);
  }
  dots.forEach(function (dot, i) {
    dot.addEventListener("click", function () {
      showSlide(i);
      startSlides();
    });
  });
  slider.addEventListener("mouseenter", function () { clearInterval(timer); });
  slider.addEventListener("mouseleave", startSlides);
  showSlide(0);
  startSlides();

  topBtn.addEventListener("click", function () {
    window.scrollTo({ top: 0, behavior: "smooth" });
  });
  var stage = document.querySelector(".stage");
  window.addEventListener("scroll", function () {
    markNav();
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    var shift = Math.min(window.scrollY * 0.08, 90);
    stage.style.transform = "translateY(" + shift + "px)";
  }, { passive: true });
  markNav();

  var form = document.getElementById("enquiry");
  form.addEventListener("submit", function (event) {
    event.preventDefault();
    var data = new FormData(form);
    var error = form.querySelector(".form-error");
    var name = String(data.get("name") || "").trim();
    var phone = String(data.get("phone") || "").replace(/\D/g, "");
    var role = String(data.get("role") || "");
    var interest = String(data.get("interest") || "");
    var message = String(data.get("message") || "").trim();
    if (!name || phone.length < 10 || !role || !interest) {
      error.textContent = "Please add your name, a 10-digit mobile number, who you are, and what you need.";
      return;
    }
    error.textContent = "";
    var text = [
      "Hello Fairyland, I would like information.",
      "Name: " + name,
      "I am: " + role,
      "Mobile: " + phone,
      "Need: " + interest,
      message ? "Note: " + message : ""
    ].filter(Boolean).join("\n");
    window.open("https://wa.me/919214063177?text=" + encodeURIComponent(text), "_blank", "noopener");
  });
})();
