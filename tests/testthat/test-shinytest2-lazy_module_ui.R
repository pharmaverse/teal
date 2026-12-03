skip_if_not_installed("shinytest2")
skip_if_not_installed("rvest")

# A module whose output echoes its input, to check the input binding after lazy injection.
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
  # TealAppDriver sets `teal_options` in the server only; this option is also read when building the UI.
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

test_that("e2e: with lazy module UI the UI of a non-active module is not rendered at startup", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  expect_true(module_marker_exists(app, "module_1"))
  expect_false(module_marker_exists(app, "module_2"))
})

test_that("e2e: with lazy module UI the module UI is injected on first activation and its inputs work", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  app$navigate_teal_tab("Module 2")
  app$wait_for_idle()

  expect_true(module_marker_exists(app, "module_2"))
  expect_identical(app$get_text("#teal-teal_modules-nav-module_2-module-echo"), "echo:1")

  app$set_input("teal-teal_modules-nav-module_2-module-n", 5)
  expect_identical(app$get_text("#teal-teal_modules-nav-module_2-module-echo"), "echo:5")
})

test_that("e2e: with lazy module UI updates sent when the module server starts reach the injected inputs", {
  skip_if_too_deep(5)
  update_module <- module(
    label = "Module 2",
    ui = function(id) selectInput(NS(id, "sel"), "sel", choices = "initial"),
    server = function(id, data) {
      moduleServer(id, function(input, output, session) {
        updateSelectInput(session, "sel", choices = c("initial", "updated"), selected = "updated")
      })
    }
  )
  app <- init(data = simple_teal_data(), modules = modules(lazy_echo_module("Module 1"), update_module))
  orig_ui <- app$ui
  app$ui <- function(request) {
    options(teal.lazy_module_ui = TRUE)
    orig_ui(request)
  }
  app <- TealAppDriver$new(app, teal_options = list(teal.lazy_module_ui = TRUE))
  on.exit(app$stop())

  app$navigate_teal_tab("Module 2")
  app$wait_for_idle()

  expect_identical(app$get_value(input = "teal-teal_modules-nav-module_2-module-sel"), "updated")
})

test_that("e2e: with lazy module UI the initially active module works", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  expect_identical(app$get_text("#teal-teal_modules-nav-module_1-module-echo"), "echo:1")
  app$set_input("teal-teal_modules-nav-module_1-module-n", 3)
  expect_identical(app$get_text("#teal-teal_modules-nav-module_1-module-echo"), "echo:3")
})

test_that("e2e: with lazy module UI switching back keeps the module state", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  app$set_input("teal-teal_modules-nav-module_1-module-n", 7)
  app$navigate_teal_tab("Module 2")
  app$wait_for_idle()
  app$navigate_teal_tab("Module 1")
  app$wait_for_idle()

  expect_identical(app$get_text("#teal-teal_modules-nav-module_1-module-echo"), "echo:7")
})

test_that("e2e: without lazy module UI all module UIs are rendered at startup", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = FALSE)
  on.exit(app$stop())

  expect_true(module_marker_exists(app, "module_1"))
  expect_true(module_marker_exists(app, "module_2"))
})
