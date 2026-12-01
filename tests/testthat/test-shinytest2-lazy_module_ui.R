testthat::skip_if_not_installed("shinytest2")
testthat::skip_if_not_installed("rvest")

# A module with an input bound to an output, to check that the input binding works
# after the UI has been injected lazily.
lazy_echo_module <- function(label) {
  module(
    label = label,
    ui = function(id) {
      ns <- NS(id)
      tags$div(
        tags$p(id = ns("marker"), paste("UI of", label)),
        numericInput(ns("n"), "n", value = 1),
        textOutput(ns("echo"))
      )
    },
    server = function(id, data) {
      moduleServer(id, function(input, output, session) {
        output$echo <- renderText(paste0("echo:", input$n))
      })
    }
  )
}

lazy_app <- function(lazy) {
  app <- init(
    data = simple_teal_data(),
    modules = modules(
      lazy_echo_module("Module 1"),
      lazy_echo_module("Module 2")
    )
  )
  # `teal_options` of TealAppDriver are only set inside the server function, but
  # teal.lazy_module_ui is also read when the UI is built, so set it for the UI too.
  orig_ui <- app$ui
  app$ui <- function(request) {
    options(teal.lazy_module_ui = lazy)
    orig_ui(request)
  }
  TealAppDriver$new(app, teal_options = list(teal.lazy_module_ui = lazy))
}

module_marker_exists <- function(app, module_id) {
  app$get_js(sprintf(
    "document.getElementById('teal-teal_modules-nav-%s-module-marker') !== null",
    module_id
  ))
}

testthat::test_that("e2e: with lazy module UI the UI of a non-active module is not rendered at startup", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  testthat::expect_true(module_marker_exists(app, "module_1"))
  testthat::expect_false(module_marker_exists(app, "module_2"))
})

testthat::test_that("e2e: with lazy module UI the module UI is injected on first activation and its inputs work", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  app$navigate_teal_tab("Module 2")
  app$wait_for_idle()

  testthat::expect_true(module_marker_exists(app, "module_2"))
  testthat::expect_identical(app$get_text("#teal-teal_modules-nav-module_2-module-echo"), "echo:1")

  app$set_input("teal-teal_modules-nav-module_2-module-n", 5)
  testthat::expect_identical(app$get_text("#teal-teal_modules-nav-module_2-module-echo"), "echo:5")
})

testthat::test_that("e2e: with lazy module UI the initially active module works", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  testthat::expect_identical(app$get_text("#teal-teal_modules-nav-module_1-module-echo"), "echo:1")
  app$set_input("teal-teal_modules-nav-module_1-module-n", 3)
  testthat::expect_identical(app$get_text("#teal-teal_modules-nav-module_1-module-echo"), "echo:3")
})

testthat::test_that("e2e: with lazy module UI switching back keeps the module state", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  app$navigate_teal_tab("Module 2")
  app$wait_for_idle()
  app$set_input("teal-teal_modules-nav-module_2-module-n", 7)
  app$navigate_teal_tab("Module 1")
  app$wait_for_idle()
  app$navigate_teal_tab("Module 2")
  app$wait_for_idle()

  testthat::expect_identical(app$get_text("#teal-teal_modules-nav-module_2-module-echo"), "echo:7")
})

testthat::test_that("e2e: without lazy module UI all module UIs are rendered at startup", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = FALSE)
  on.exit(app$stop())

  testthat::expect_true(module_marker_exists(app, "module_1"))
  testthat::expect_true(module_marker_exists(app, "module_2"))
})
