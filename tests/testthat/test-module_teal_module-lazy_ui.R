lazy_test_module <- function(label = "m1", ui = NULL) {
  if (is.null(ui)) {
    ui <- function(id) shiny::tags$p(id = shiny::NS(id, "marker"), "REAL_MODULE_UI")
  }
  module(
    label = label,
    ui = ui,
    server = function(id, data) shiny::moduleServer(id, function(input, output, session) NULL)
  )
}

render_module_ui <- function(mod, active_module_id = mod$path) {
  htmltools::renderTags(.ui_teal_module(id = "x", modules = mod, active_module_id = active_module_id))$html
}

describe("teal.lazy_module_ui = TRUE (default)", {
  it("renders only an empty tab pane output for a non-active module", {
    withr::local_options(teal.lazy_module_ui = TRUE)
    mod <- modules(lazy_test_module())$children[[1]]
    html <- render_module_ui(mod, "another_module")

    expect_no_match(html, "REAL_MODULE_UI", fixed = TRUE)
    expect_match(html, "<div class=\"shiny-html-output tab-pane teal_module\" id=\"x-wrapper\"></div>", fixed = TRUE)
  })

  it("does not build the module shell of a non-active module", {
    withr::local_options(teal.lazy_module_ui = TRUE)
    mod <- modules(lazy_test_module())$children[[1]]
    html <- render_module_ui(mod, "another_module")

    expect_no_match(html, "teal-sidebar", fixed = TRUE)
    expect_no_match(html, "x-filter_panel", fixed = TRUE)
    expect_no_match(html, "x-data_summary", fixed = TRUE)
    expect_no_match(html, "x-add_reporter_wrapper", fixed = TRUE)
  })

  it("builds the module shell of the active module", {
    withr::local_options(teal.lazy_module_ui = TRUE)
    mod <- modules(lazy_test_module())$children[[1]]
    html <- render_module_ui(mod)

    expect_match(html, "teal-sidebar", fixed = TRUE)
    expect_match(html, "x-filter_panel", fixed = TRUE)
    expect_match(html, "x-data_summary", fixed = TRUE)
  })

  it("renders the real UI and the ready handshake for the active module", {
    withr::local_options(teal.lazy_module_ui = TRUE)
    mod <- modules(lazy_test_module())$children[[1]]
    html <- render_module_ui(mod)

    expect_match(html, "REAL_MODULE_UI", fixed = TRUE)
    expect_match(html, "x-lazy_ui_ready", fixed = TRUE)
  })

  it("falls back to a server-side placeholder when the active module ui function fails", {
    withr::local_options(teal.lazy_module_ui = TRUE)
    mod <- modules(lazy_test_module(ui = function(id) stop("ui failed")))$children[[1]]

    html <- expect_no_error(render_module_ui(mod))
    expect_match(html, "id=\"x-lazy_ui_inner\"", fixed = TRUE)
    expect_no_match(html, "lazy_ui_ready", fixed = TRUE)
  })
})

describe("teal.lazy_module_ui = FALSE", {
  it("renders the real UI of a non-active module without the ready handshake", {
    withr::local_options(teal.lazy_module_ui = FALSE)
    mod <- modules(lazy_test_module())$children[[1]]
    html <- render_module_ui(mod, "another_module")

    expect_match(html, "REAL_MODULE_UI", fixed = TRUE)
    expect_no_match(html, "lazy_ui", fixed = TRUE)
  })

  it("falls back to a server-side placeholder when the module ui function fails", {
    withr::local_options(teal.lazy_module_ui = FALSE)
    mod <- modules(lazy_test_module(ui = function(id) stop("ui failed")))$children[[1]]

    html <- expect_no_error(render_module_ui(mod))
    expect_match(html, "id=\"x-lazy_ui_inner\"", fixed = TRUE)
    expect_no_match(html, "lazy_ui_ready", fixed = TRUE)
  })
})

describe("lazy module shell in the server", {
  lazy_shell_args <- function(reporter = teal.reporter::Reporter$new()) {
    list(
      id = "test",
      data = teal_data(iris = iris),
      modules = modules(lazy_test_module("module_1"), lazy_test_module("module_2")),
      reporter = reporter
    )
  }

  it("is not rendered before the module is activated", {
    withr::local_options(teal.lazy_module_ui = TRUE)
    shiny::testServer(srv_teal, args = lazy_shell_args(), expr = {
      session$setInputs(`teal_modules-active_module_id` = "module_1")
      expect_error(output[["teal_modules-nav-module_2-wrapper"]])
    })
  })

  it("is rendered with the module UI when the module is activated", {
    withr::local_options(teal.lazy_module_ui = TRUE)
    shiny::testServer(srv_teal, args = lazy_shell_args(), expr = {
      session$setInputs(`teal_modules-active_module_id` = "module_1")
      session$setInputs(`teal_modules-active_module_id` = "module_2")
      html <- output[["teal_modules-nav-module_2-wrapper"]]$html
      expect_match(html, "teal-sidebar", fixed = TRUE)
      expect_match(html, "teal_modules-nav-module_2-filter_panel", fixed = TRUE)
      expect_match(html, "teal_modules-nav-module_2-data_summary", fixed = TRUE)
      expect_match(html, "teal_modules-nav-module_2-add_reporter_wrapper", fixed = TRUE)
      expect_match(html, "REAL_MODULE_UI", fixed = TRUE)
      expect_match(html, "teal_modules-nav-module_2-lazy_ui_ready", fixed = TRUE)
    })
  })

  it("has no add to report button when the app has no reporter", {
    withr::local_options(teal.lazy_module_ui = TRUE)
    shiny::testServer(srv_teal, args = lazy_shell_args(reporter = NULL), expr = {
      session$setInputs(`teal_modules-active_module_id` = "module_2")
      html <- output[["teal_modules-nav-module_2-wrapper"]]$html
      expect_match(html, "REAL_MODULE_UI", fixed = TRUE)
      # Same as at start-up: srv_teal removes only the `.report_add_wrapper` (the button).
      expect_no_match(html, "report_add_wrapper", fixed = TRUE)
    })
  })

  it("is not rendered by the server with lazy UI off", {
    withr::local_options(teal.lazy_module_ui = FALSE)
    shiny::testServer(srv_teal, args = lazy_shell_args(), expr = {
      session$setInputs(`teal_modules-active_module_id` = "module_2")
      expect_error(output[["teal_modules-nav-module_2-wrapper"]])
    })
  })
})
