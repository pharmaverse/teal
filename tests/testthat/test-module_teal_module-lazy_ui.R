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
  it("renders only a placeholder for a non-active module", {
    withr::local_options(teal.lazy_module_ui = TRUE)
    mod <- modules(lazy_test_module())$children[[1]]
    html <- render_module_ui(mod, "another_module")

    expect_no_match(html, "REAL_MODULE_UI", fixed = TRUE)
    expect_match(html, "id=\"x-lazy_ui\"", fixed = TRUE)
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
