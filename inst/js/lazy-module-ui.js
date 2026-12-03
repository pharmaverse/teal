// Lazy module UI (option `teal.lazy_module_ui`).
//
// Tells the server that the UI of a module has been inserted and bound, by setting `inputId` to TRUE.
// `waitForConnection`: wait for the Shiny connection first (UI that is part of the initial page).
window.tealLazyModuleUiReady = function (inputId, waitForConnection) {
  function send() {
    // Send from a frame rendered after the one in which the UI was inserted, so that Shiny.bindAll() is done.
    requestAnimationFrame(function (insertedAt) {
      requestAnimationFrame(function nextFrame(now) {
        if (now <= insertedAt) {
          requestAnimationFrame(nextFrame);
          return;
        }
        if (typeof Shiny !== "undefined" && Shiny.setInputValue) {
          Shiny.setInputValue(inputId, true, { priority: "event" });
        }
      });
    });
  }
  var connected =
    typeof Shiny !== "undefined" &&
    Shiny.shinyapp &&
    Shiny.shinyapp.$socket &&
    Shiny.shinyapp.$socket.readyState === 1;
  if (!waitForConnection || connected) {
    send();
  } else {
    $(document).one("shiny:connected", send);
  }
};
