/*
 * Rclone VPS — optional theme toggle.
 * Loaded synchronously in <head> so a stored preference applies before first
 * paint. The preference lives only in this browser's localStorage and is
 * never transmitted. Without JavaScript the site follows the system theme
 * (dark by default) and the toggle button stays hidden.
 */
(function () {
  "use strict";
  var KEY = "rclone-vps-theme";
  var root = document.documentElement;

  function stored() {
    try {
      var v = window.localStorage.getItem(KEY);
      return v === "light" || v === "dark" ? v : null;
    } catch (e) {
      return null;
    }
  }

  function systemTheme() {
    return window.matchMedia && window.matchMedia("(prefers-color-scheme: light)").matches ? "light" : "dark";
  }

  function current() {
    return root.getAttribute("data-theme") || systemTheme();
  }

  var initial = stored();
  if (initial) root.setAttribute("data-theme", initial);

  document.addEventListener("DOMContentLoaded", function () {
    var btn = document.querySelector("[data-theme-toggle]");
    if (!btn) return;

    function sync() {
      var t = current();
      root.setAttribute("data-theme", t);
      var next = t === "dark" ? "light" : "dark";
      btn.setAttribute("aria-label", "Switch to " + next + " theme");
      btn.setAttribute("title", "Switch to " + next + " theme");
    }

    btn.hidden = false;
    sync();
    btn.addEventListener("click", function () {
      var next = current() === "dark" ? "light" : "dark";
      root.setAttribute("data-theme", next);
      try {
        window.localStorage.setItem(KEY, next);
      } catch (e) {
        /* Storage unavailable (private mode): the choice lasts for this page only. */
      }
      sync();
    });
  });
})();
