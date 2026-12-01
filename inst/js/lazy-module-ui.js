// Lazy module UI (option `teal.lazy_module_ui`).
//
// Signals the server that the UI of a module has been inserted and its inputs
// bound, by setting `inputId` to TRUE. Two animation frames are awaited so that
// Shiny.bindAll() has completed for UI inserted through renderUI.
//
// `waitForConnection` is used for UI that is part of the initial page: there the
// Shiny connection may not exist yet when the script runs.
window.tealLazyModuleUiReady = function (inputId, waitForConnection) {
  function send() {
    requestAnimationFrame(function () {
      requestAnimationFrame(function () {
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
